import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import '../services/audio_service.dart';
import '../services/storage.dart';
import 'board_logic.dart';
import 'level_config.dart';
import 'models.dart';
import 'objectives.dart';
import 'progression.dart';

enum GamePhase { playing, levelComplete, gameOver }

enum Booster { undo, smash, swap, freeze }

class _Snapshot {
  _Snapshot(this.board, this.score, this.movesUntilRise, this.nextRow, this.moves, this.freezeMoves, this.counters);
  final Board board;
  final int score;
  final int movesUntilRise;
  final List<Tile> nextRow;
  final int moves;
  final int freezeMoves;
  final (int, int, int) counters;
}

/// Owns all game state and sequences the animated steps of each turn.
class GameController extends ChangeNotifier {
  GameController._(this.config, this.board, this.score, this.movesUntilRise, this._nextId,
      {this.dailyDate, required this.objective})
      : levelStartScore = score {
    nextRow = _makeNextRow(first: true);
    if (config.mode == GameMode.timeAttack) {
      timeLeft = config.timeLimit.toDouble();
      _clock = Timer.periodic(const Duration(milliseconds: 100), _tick);
    }
  }

  factory GameController.start(int level, {int score = 0}) => _build(LevelConfig.forLevel(level), score: score);

  factory GameController.daily(DateTime date) =>
      _build(LevelConfig.daily(date), dailyDate: DateTime(date.year, date.month, date.day));

  factory GameController.endless() => _build(LevelConfig.endless());
  factory GameController.timeAttack() => _build(LevelConfig.timeAttack());

  static GameController _build(LevelConfig cfg, {int score = 0, DateTime? dailyDate}) {
    var id = 1;
    if (cfg.isPuzzle) {
      final p = PuzzleGenerator.forLevel(cfg, () => id++);
      return GameController._(cfg, p.board, score, cfg.riseEvery, id,
          objective: Objective(ObjectiveType.reachTile, p.goalExp, moveLimit: p.moves));
    }
    final board = cfg.buildBoard(() => id++);
    return GameController._(cfg, board, score, cfg.riseEvery, id,
        dailyDate: dailyDate, objective: Objective.forLevel(cfg));
  }

  static GameController? fromSave(Map<String, dynamic>? s) {
    if (s == null) return null;
    try {
      final board = Board.fromJson(Map<String, dynamic>.from(s['board'] as Map));
      for (final c in board.cells) {
        c.tile.enter = Enter.fromBelow;
      }
      final cfg = LevelConfig.forLevel(s['level'] as int);
      final c = GameController._(
        cfg,
        board,
        s['score'] as int,
        s['rise'] as int,
        s['nextId'] as int,
        objective: s['obj'] != null
            ? Objective.fromJson(Map<String, dynamic>.from(s['obj'] as Map))
            : Objective.forLevel(cfg),
      );
      c.moves = s['moves'] as int? ?? 0;
      c.levelStartScore = s['startScore'] as int? ?? 0;
      c.objIce = s['oi'] as int? ?? 0;
      c.objBombs = s['ob'] as int? ?? 0;
      c.objLocks = s['ol'] as int? ?? 0;
      c.freezeMoves = s['fz'] as int? ?? 0;
      c.extraMoves = s['xm'] as int? ?? 0;
      final free = s['free'];
      if (free is Map) {
        for (final b in Booster.values) {
          c.freeCharges[b] = (free[b.name] as int?) ?? 1;
        }
      }
      c.hints = s['hints'] as int? ?? 1;
      return c;
    } catch (_) {
      return null;
    }
  }

  static const int reviveCost = 150;

  final Random _rng = Random();
  final LevelConfig config;
  final DateTime? dailyDate;
  final Objective objective;
  Board board;

  /// Score when this level began (score carries between levels).
  int levelStartScore;

  // Objective counters for this level.
  int objIce = 0;
  int objBombs = 0;
  int objLocks = 0;

  /// Moves granted by a revive on move-limited levels.
  int extraMoves = 0;

  /// Freeze Rise booster: rows don't enter for this many moves.
  int freezeMoves = 0;

  bool swapMode = false;
  int? swapFirstId;
  bool outOfMoves = false;
  int score;
  int movesUntilRise;
  int moves = 0;
  int _nextId;
  late List<Tile> nextRow;

  GamePhase phase = GamePhase.playing;
  bool busy = false;
  bool hammerMode = false;
  bool revived = false;
  int lastStars = 0;
  int lastCoins = 0;
  int bestCombo = 0;

  /// Bonus booster granted by a Daily Challenge win.
  Booster? lastBoosterReward;

  /// Set when today's challenge extended the daily streak.
  int? lastStreak;
  int lastStreakCoins = 0;

  /// Features unlocked by finishing this level (l10n keys).
  List<String> lastUnlocks = const [];

  /// True when a score mode ended with a new personal best.
  bool newBest = false;

  // Time Attack.
  double timeLeft = 0;
  bool timeUp = false;
  bool paused = false;
  Timer? _clock;

  /// Incremented on big combos / blasts so the UI can shake the board.
  int shakeTick = 0;

  final List<MergeGhost> ghosts = [];
  final List<FloatingText> texts = [];
  int _fxKey = 0;
  _Snapshot? _undo;
  bool _disposed = false;

  Storage get _store => Storage.instance;
  AudioService get _audio => AudioService.instance;

  GameMode get mode => config.mode;
  bool get isDaily => mode == GameMode.daily;
  bool get isScoreMode => mode == GameMode.endless || mode == GameMode.timeAttack;
  int get level => config.level;
  int get coins => _store.coins;

  int get best => switch (mode) {
        GameMode.endless => max(_store.stat('bestEndless'), score),
        GameMode.timeAttack => max(_store.stat('bestTimeAttack'), score),
        _ => max(_store.bestScore, score),
      };

  bool get hasUndoStep => _undo != null && !busy && phase == GamePhase.playing;

  int get levelScore => score - levelStartScore;
  int get moveLimit => objective.limited ? objective.moveLimit + extraMoves : 0;
  int get movesLeft => moveLimit == 0 ? 0 : max(0, moveLimit - moves);

  /// Current value / target for the objective (bosses use health).
  (int, int) get objectiveCount => switch (objective.type) {
        ObjectiveType.reachTile => (board.maxExp, objective.target),
        ObjectiveType.score => (levelScore, objective.target),
        ObjectiveType.breakIce => (objIce, objective.target),
        ObjectiveType.explodeBombs => (objBombs, objective.target),
        ObjectiveType.openLocks => (objLocks, objective.target),
        ObjectiveType.defeatBoss => (
            (board.boss?.bossMaxHp ?? 1) - (board.boss?.bossHp ?? 0),
            board.boss?.bossMaxHp ?? 1,
          ),
      };

  double get goalProgress {
    final (v, target) = objectiveCount;
    if (objective.type == ObjectiveType.defeatBoss && board.boss == null) return 1;
    return target == 0 ? 0 : (v / target).clamp(0.0, 1.0);
  }

  /// Rows enter on this level (not puzzles, not while frozen).
  bool get rowsActive => !config.isPuzzle;

  /// Free uses granted at the start of every level (1 of each booster),
  /// topped up by +1 per completed rewarded video.
  final Map<Booster, int> freeCharges = {for (final b in Booster.values) b: 1};

  /// Free hints for this level (1 per level, +1 per rewarded video).
  int hints = 1;

  /// Currently suggested move, shown on the board until the next action.
  ({int from, int to})? hint;

  int _bank(Booster b) => switch (b) {
        Booster.undo => _store.undoCount,
        Booster.smash => _store.smashCount,
        Booster.swap => _store.swapCount,
        Booster.freeze => _store.freezeCount,
      };

  /// Uses left: this level's free charges plus banked reward boosters.
  int boosterCount(Booster b) => (freeCharges[b] ?? 0) + _bank(b);

  /// +1 use for this level (rewarded video).
  void addLevelCharge(Booster b, [int n = 1]) {
    freeCharges[b] = (freeCharges[b] ?? 0) + n;
    _save();
    _notify();
  }

  void addHints([int n = 1]) {
    hints += n;
    _save();
    _notify();
  }

  /// Adds to the persistent bank (daily / streak rewards).
  void addBoosters(Booster b, int n) {
    switch (b) {
      case Booster.undo:
        _store.undoCount = _store.undoCount + n;
      case Booster.smash:
        _store.smashCount = _store.smashCount + n;
      case Booster.swap:
        _store.swapCount = _store.swapCount + n;
      case Booster.freeze:
        _store.freezeCount = _store.freezeCount + n;
    }
    _notify();
  }

  /// Spends the level's free charge first, then a banked booster.
  void _spend(Booster b) {
    if ((freeCharges[b] ?? 0) > 0) {
      freeCharges[b] = freeCharges[b]! - 1;
      _notify();
    } else {
      addBoosters(b, -1);
    }
  }

  int _id() => _nextId++;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _wait(int ms) => Future.delayed(Duration(milliseconds: ms));

  void _clearEnter() {
    for (final cell in board.cells) {
      cell.tile.enter = Enter.none;
    }
  }

  List<Tile> _makeNextRow({bool first = false}) {
    final range = config.spawnRangeFor(board);
    final exps = BoardLogic.generateRow(board, _rng, range.lo, range.hi, onTop: config.gravityFlip);
    final row = BoardLogic.decorateRow(exps, _rng, config.rules);
    // Make sure the very first row of a level shows off its newest special.
    if (first && config.mode == GameMode.level && row.every((t) => !t.wild && !t.bomb)) {
      final slot = _rng.nextInt(row.length);
      if (config.rules.wildChance > 0) {
        row[slot]
          ..wild = true
          ..exp = 0;
      } else if (config.rules.bombChance > 0 && config.level < Milestones.wild) {
        row[slot].bomb = true;
      }
    }
    return row;
  }

  // ----------------------------------------------------------- timer --

  void _tick(Timer t) {
    if (phase != GamePhase.playing || paused) return;
    timeLeft = max(0, timeLeft - 0.1);
    if (timeLeft <= 0 && !busy) {
      timeUp = true;
      _gameOver();
      return;
    }
    // Repaint the clock ~4x/s to keep it smooth but cheap.
    if ((timeLeft * 10).round() % 2 == 0) _notify();
  }

  // ------------------------------------------------------------- actions --

  bool canMove(int from, int to) => !busy && phase == GamePhase.playing && BoardLogic.canMove(board, from, to);

  Future<void> move(int from, int to) async {
    if (!canMove(from, to)) return;
    busy = true;
    hammerMode = false;
    swapMode = false;
    hint = null;
    _takeSnapshot();
    _clearEnter();
    final tile = BoardLogic.move(board, from, to);
    moves++;
    _audio.play(Sfx.drop);
    _notify();
    await _wait(170);

    await _resolve({tile.id});
    await _afterTurn();
  }

  void _takeSnapshot() {
    _undo = _Snapshot(board.copy(), score, movesUntilRise, [for (final t in nextRow) t.copy()], moves,
        freezeMoves, (objIce, objBombs, objLocks));
  }

  /// Goal check, row entry (unless frozen / puzzle) and move-limit check.
  Future<void> _afterTurn() async {
    if (_checkGoal()) return;

    if (rowsActive) {
      if (freezeMoves > 0) {
        freezeMoves--;
      } else {
        movesUntilRise--;
        if (movesUntilRise <= 0) {
          await _rise();
          if (phase != GamePhase.playing) return;
        }
      }
    }
    busy = false;
    if (moveLimit > 0 && moves >= moveLimit && phase == GamePhase.playing) {
      outOfMoves = true;
      _gameOver();
      return;
    }
    if (mode == GameMode.timeAttack && timeLeft <= 0) {
      timeUp = true;
      _gameOver();
      return;
    }
    _save();
    _notify();
  }

  Future<void> _rise() async {
    if (!BoardLogic.canRise(board)) {
      _gameOver();
      return;
    }
    _clearEnter();
    BoardLogic.rise(board, nextRow, _id, fromTop: config.gravityFlip);
    movesUntilRise = config.riseEvery;
    nextRow = _makeNextRow();
    _audio.play(config.gravityFlip ? Sfx.drop : Sfx.rise, volume: 0.6);
    _notify();
    await _wait(config.gravityFlip ? 340 : 280);
    await _resolve(const {});
    _checkGoal();
  }

  /// Repeatedly merges groups until the board is stable, scoring each chain.
  Future<void> _resolve(Set<int> focus) async {
    var chain = 0;
    var f = focus;
    while (true) {
      final pass = BoardLogic.mergeOnce(board, f, chain: chain + 1);
      if (pass.isEmpty) break;
      chain++;
      for (final m in pass.merges) {
        for (final a in m.absorbed) {
          ghosts.add(MergeGhost(
            key: _fxKey++,
            exp: a.tile.exp,
            fromC: a.c,
            fromR: a.r,
            toC: m.targetC,
            toR: m.targetR,
          ));
        }
        texts.add(FloatingText(
          key: _fxKey++,
          text: '+${m.points}',
          c: m.targetC.toDouble(),
          r: m.targetR.toDouble(),
        ));
        if (m.target.exp > _store.highestTileExp) _store.highestTileExp = m.target.exp;
      }
      for (final e in pass.exploded) {
        ghosts.add(MergeGhost(
          key: _fxKey++,
          exp: e.tile.exp,
          fromC: e.c,
          fromR: e.r,
          toC: e.c,
          toR: e.r,
          blast: true,
        ));
      }
      if (pass.blasts.isNotEmpty) {
        shakeTick++;
        _audio.play(Sfx.hammer);
        _store.addStat('bombs', pass.blasts.length);
      }
      if (pass.cracked.isNotEmpty) _audio.play(Sfx.crack, volume: 0.7);
      if (pass.iceBroken > 0) _store.addStat('ice', pass.iceBroken);
      objIce += pass.iceBroken;
      objBombs += pass.blasts.length;
      objLocks += pass.unlocked.length;
      if (pass.wildsResolved.isNotEmpty) _store.addStat('wilds', pass.wildsResolved.length);
      if (pass.unlocked.isNotEmpty) _audio.play(Sfx.star, volume: 0.7);
      if (pass.bossDamage > 0 && pass.bossPos != null) {
        texts.add(FloatingText(
          key: _fxKey++,
          text: '-${pass.bossDamage}',
          c: pass.bossPos!.c.toDouble(),
          r: pass.bossPos!.r.toDouble(),
          danger: true,
        ));
        _audio.play(Sfx.hit);
        if (pass.bossKilled) {
          shakeTick++;
          _store.addStat('bosses', 1);
          ghosts.add(MergeGhost(
            key: _fxKey++,
            exp: 14,
            fromC: pass.bossPos!.c,
            fromR: pass.bossPos!.r,
            toC: pass.bossPos!.c,
            toR: pass.bossPos!.r,
            blast: true,
          ));
        }
      }

      score += pass.points;
      _store.totalMerges = _store.totalMerges + pass.merges.length;
      if (mode == GameMode.level && score > _store.bestScore) _store.bestScore = score;
      f = {for (final m in pass.merges) m.target.id};
      _audio.playMerge(chain);
      _audio.haptic(chain > 1 || pass.blasts.isNotEmpty);
      if (chain >= 2) {
        const words = ['', '', 'nice', 'great', 'amazing', 'unstoppable'];
        texts.add(FloatingText(
          key: _fxKey++,
          text: tr(words[min(chain, words.length - 1)]),
          c: (board.cols - 1) / 2,
          r: board.rows * 0.62,
          big: true,
        ));
        if (mode == GameMode.timeAttack) {
          timeLeft += 2;
          texts.add(FloatingText(key: _fxKey++, text: '+2s', c: (board.cols - 1) / 2, r: board.rows * 0.45));
        }
        if (chain >= 3) {
          shakeTick++;
          _audio.play(Sfx.combo, volume: 0.6);
        }
      }
      _notify();
      _scheduleFxCleanup();
      await _wait(chain == 1 ? 240 : 280);
    }
    if (chain > bestCombo) bestCombo = chain;
    _store.maxStat('combo', chain);
  }

  void _scheduleFxCleanup() {
    final ghostKeys = ghosts.map((g) => g.key).toSet();
    final textKeys = texts.map((t) => t.key).toSet();
    Timer(const Duration(milliseconds: 560), () {
      ghosts.removeWhere((g) => ghostKeys.contains(g.key));
      _notify();
    });
    Timer(const Duration(milliseconds: 1000), () {
      texts.removeWhere((t) => textKeys.contains(t.key));
      _notify();
    });
  }

  bool _goalReached() {
    if (!config.hasGoal) return false;
    return switch (objective.type) {
      ObjectiveType.defeatBoss => board.boss == null,
      ObjectiveType.reachTile => board.maxExp >= objective.target,
      _ => objectiveCount.$1 >= objective.target,
    };
  }

  bool _checkGoal() {
    if (phase != GamePhase.playing || !_goalReached()) return false;
    phase = GamePhase.levelComplete;
    busy = false;
    lastStars = moveLimit > 0 ? config.starsForMoves(moves, moveLimit) : config.starsFor(board);
    lastCoins = config.coinsFor(lastStars);
    _store.coins = _store.coins + lastCoins;
    if (isDaily) {
      final first = !_store.isDailyDone(dailyDate!);
      _store.markDailyDone(dailyDate!);
      if (first) {
        lastBoosterReward = Booster.values[_rng.nextInt(Booster.values.length)];
        addBoosters(lastBoosterReward!, 1);
      } else {
        // Replays still feel good but pay less.
        _store.coins = _store.coins - lastCoins + lastCoins ~/ 4;
        lastCoins ~/= 4;
      }
      final today = DateTime.now();
      if (dailyDate == DateTime(today.year, today.month, today.day)) {
        lastStreak = _store.registerStreakDay();
        if (lastStreak != null && _store.unlockedLevel >= Milestones.streak) {
          final reward = StreakRewards.forDay(lastStreak!);
          lastStreakCoins = reward.coins;
          _store.coins = _store.coins + reward.coins;
          if (reward.boosters > 0) {
            addBoosters(Booster.undo, reward.boosters);
            addBoosters(Booster.smash, reward.boosters);
          }
        }
      }
    } else {
      _store.setStars(level, lastStars);
      final before = _store.unlockedLevel;
      if (level + 1 <= before) {
        // Replaying an already-cleared level pays a quarter.
        _store.coins = _store.coins - lastCoins + lastCoins ~/ 4;
        lastCoins ~/= 4;
      }
      if (level + 1 > before) {
        _store.unlockedLevel = level + 1;
        lastUnlocks = Unlocks.between(before, level + 1);
        Unlocks.grant(before, level + 1);
      }
      _store.savedGame = null;
    }
    _undo = null;
    _audio.haptic(true);
    _notify();
    return true;
  }

  void _gameOver() {
    phase = GamePhase.gameOver;
    busy = false;
    hammerMode = false;
    _store.gamesPlayed = _store.gamesPlayed + 1;
    if (isScoreMode) {
      final key = mode == GameMode.endless ? 'bestEndless' : 'bestTimeAttack';
      newBest = score > _store.stat(key);
      _store.maxStat(key, score);
      // Score modes pay a little so they are worth playing.
      lastCoins = min(200, score ~/ 400);
      _store.coins = _store.coins + lastCoins;
    }
    _audio.play(timeUp ? Sfx.level : Sfx.over);
    _audio.haptic(true);
    if (mode == GameMode.level) _store.savedGame = null;
    _notify();
  }

  // ------------------------------------------------------------ boosters --

  /// Returns false when the player has no Undo boosters left.
  bool undo() {
    if (boosterCount(Booster.undo) <= 0) return false;
    final u = _undo;
    if (u == null || busy || phase != GamePhase.playing) return true;
    _spend(Booster.undo);
    hint = null;
    board = u.board;
    score = u.score;
    movesUntilRise = u.movesUntilRise;
    nextRow = u.nextRow;
    moves = u.moves;
    freezeMoves = u.freezeMoves;
    objIce = u.counters.$1;
    objBombs = u.counters.$2;
    objLocks = u.counters.$3;
    _undo = null;
    _audio.play(Sfx.whoosh);
    _save();
    _notify();
    return true;
  }

  /// Returns false when the player has no Smash boosters left.
  bool toggleHammer() {
    if (busy || phase != GamePhase.playing) return true;
    if (!hammerMode && boosterCount(Booster.smash) <= 0) return false;
    hammerMode = !hammerMode;
    swapMode = false;
    swapFirstId = null;
    _audio.play(Sfx.tap);
    _notify();
    return true;
  }

  /// Smash removes any block; on a boss it deals 3 damage instead.
  Future<bool> smash(int c, int r) async {
    if (!hammerMode || busy) return false;
    final t = board.at(c, r);
    if (t == null || boosterCount(Booster.smash) <= 0) return false;
    _spend(Booster.smash);
    busy = true;
    hint = null;
    hammerMode = false;
    _undo = null;
    if (t.isBoss) {
      t.bossHp = max(0, t.bossHp - 3);
      t.pulse++;
      texts.add(FloatingText(key: _fxKey++, text: '-3', c: c.toDouble(), r: r.toDouble(), danger: true));
      if (t.bossHp == 0) {
        board.columns[c].removeAt(r);
        _store.addStat('bosses', 1);
        ghosts.add(MergeGhost(key: _fxKey++, exp: 14, fromC: c, fromR: r, toC: c, toR: r, blast: true));
      }
    } else {
      board.columns[c].removeAt(r);
      ghosts.add(MergeGhost(key: _fxKey++, exp: t.exp, fromC: c, fromR: r, toC: c, toR: r, blast: true));
    }
    shakeTick++;
    _audio.play(Sfx.hammer);
    _audio.haptic(true);
    _notify();
    _scheduleFxCleanup();
    await _wait(250);
    await _resolve(const {});
    busy = false;
    _checkGoal();
    _save();
    _notify();
    return true;
  }

  /// Returns false when the player has no Swap boosters left.
  bool toggleSwap() {
    if (busy || phase != GamePhase.playing) return true;
    if (!swapMode && boosterCount(Booster.swap) <= 0) return false;
    swapMode = !swapMode;
    swapFirstId = null;
    hammerMode = false;
    _audio.play(Sfx.tap);
    _notify();
    return true;
  }

  /// In swap mode: first tap picks a block, second tap swaps the two.
  Future<void> swapTap(int c, int r) async {
    if (!swapMode || busy) return;
    final t = board.at(c, r);
    if (t == null || !t.movable) {
      _audio.play(Sfx.tap, volume: 0.4);
      return;
    }
    final firstId = swapFirstId;
    if (firstId == null || firstId == t.id) {
      swapFirstId = firstId == t.id ? null : t.id;
      _audio.play(Sfx.pick, volume: 0.6);
      _notify();
      return;
    }
    final a = board.find(firstId);
    if (a == null) return;
    busy = true;
    hint = null;
    _takeSnapshot();
    _clearEnter();
    final first = board.columns[a.c][a.r];
    board.columns[a.c][a.r] = t;
    board.columns[c][r] = first;
    _spend(Booster.swap);
    swapMode = false;
    swapFirstId = null;
    _audio.play(Sfx.whoosh);
    _notify();
    await _wait(220);
    await _resolve({first.id, t.id});
    // A swap is a free action: it doesn't use a move or bring in a row.
    busy = false;
    _checkGoal();
    _save();
    _notify();
  }

  /// Freeze Rise: no new rows for the next 3 moves. False when out of stock.
  bool useFreeze() {
    if (busy || phase != GamePhase.playing || !rowsActive) return true;
    if (boosterCount(Booster.freeze) <= 0) return false;
    _spend(Booster.freeze);
    freezeMoves += 3;
    _audio.play(Sfx.crack, volume: 0.8);
    _audio.haptic();
    texts.add(FloatingText(key: _fxKey++, text: '❄ +3', c: (board.cols - 1) / 2, r: board.rows * 0.5, big: true));
    _scheduleFxCleanup();
    _save();
    _notify();
    return true;
  }

  /// Uses a hint: finds the best move and shows it on the board.
  /// Returns false when out of hints (offer a video instead).
  bool useHint() {
    if (busy || phase != GamePhase.playing) return true;
    if (hints <= 0) return false;
    final best = bestMove();
    if (best == null) return true;
    hints--;
    hint = best;
    hammerMode = false;
    swapMode = false;
    swapFirstId = null;
    _audio.play(Sfx.star, volume: 0.6);
    _save();
    _notify();
    final shown = best;
    Timer(const Duration(seconds: 6), () {
      if (hint == shown) {
        hint = null;
        _notify();
      }
    });
    return true;
  }

  /// One-move lookahead with full merge resolution. Scores merges, value
  /// growth, objective progress and free space; avoids stacking tall.
  ({int from, int to})? bestMove() {
    ({int from, int to})? best;
    var bestScore = -1 << 30;
    final startMax = board.maxExp;
    for (var f = 0; f < board.cols; f++) {
      for (var t = 0; t < board.cols; t++) {
        if (!BoardLogic.canMove(board, f, t)) continue;
        final b = board.copy();
        final moved = BoardLogic.move(b, f, t);
        var merges = 0, ice = 0, blasts = 0, bossDmg = 0, unlocked = 0, chain = 0;
        var focus = {moved.id};
        while (true) {
          final pass = BoardLogic.mergeOnce(b, focus, chain: chain + 1);
          if (pass.isEmpty) break;
          chain++;
          merges += pass.merges.length;
          ice += pass.iceBroken + pass.cracked.length;
          blasts += pass.blasts.length;
          bossDmg += pass.bossDamage;
          unlocked += pass.unlocked.length;
          focus = {for (final m in pass.merges) m.target.id};
        }
        var tallest = 0;
        for (final col in b.columns) {
          if (col.length > tallest) tallest = col.length;
        }
        var score = merges * 100 + chain * 60 + (b.maxExp - startMax) * 250 + b.emptyCells * 6;
        score += switch (objective.type) {
          ObjectiveType.breakIce => ice * 200,
          ObjectiveType.explodeBombs => blasts * 300,
          ObjectiveType.defeatBoss => bossDmg * 250,
          ObjectiveType.openLocks => unlocked * 300,
          _ => ice * 40 + blasts * 60 + bossDmg * 60,
        };
        if (tallest >= board.rows - 1) score -= 400;
        if (merges == 0) {
          // No merge: prefer resting next to (diagonally below) an equal block.
          final r = b.height(t) - 1;
          for (final dc in const [-1, 1]) {
            if (b.at(t + dc, r - 1)?.exp == moved.exp || b.at(t + dc, r + 1)?.exp == moved.exp) score += 30;
          }
          score -= b.height(t) * 8;
        }
        if (score > bestScore) {
          bestScore = score;
          best = (from: f, to: t);
        }
      }
    }
    return best;
  }

  /// Once per game: clear the top three rows, or +5 moves when the
  /// level ran out of moves.
  bool get canRevive => !revived && mode != GameMode.timeAttack && _store.coins >= reviveCost;

  bool revive() {
    if (phase != GamePhase.gameOver || !canRevive) return false;
    _store.coins = _store.coins - reviveCost;
    if (outOfMoves) {
      extraMoves += 5;
      outOfMoves = false;
      revived = true;
      phase = GamePhase.playing;
      _audio.play(Sfx.combo);
      _save();
      _notify();
      return true;
    }
    for (final col in board.columns) {
      if (col.length > board.rows - 3) {
        // Never delete the boss; keep it at its spot.
        final keep = col.sublist(board.rows - 3).where((t) => t.isBoss).toList();
        col.removeRange(board.rows - 3, col.length);
        col.addAll(keep);
      }
    }
    revived = true;
    phase = GamePhase.playing;
    movesUntilRise = config.riseEvery;
    _audio.play(Sfx.combo);
    _save();
    _notify();
    return true;
  }

  // -------------------------------------------------------------- saving --

  void _save() {
    if (phase != GamePhase.playing || mode != GameMode.level) return;
    _store.savedGame = {
      'level': level,
      'board': board.toJson(),
      'score': score,
      'rise': movesUntilRise,
      'nextId': _nextId,
      'moves': moves,
      'obj': objective.toJson(),
      'startScore': levelStartScore,
      'oi': objIce,
      'ob': objBombs,
      'ol': objLocks,
      'fz': freezeMoves,
      'xm': extraMoves,
      'free': {for (final e in freeCharges.entries) e.key.name: e.value},
      'hints': hints,
    };
  }

  void saveNow() => _save();
}
