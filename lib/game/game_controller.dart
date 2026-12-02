import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../l10n/l10n.dart';
import '../services/audio_service.dart';
import '../services/storage.dart';
import 'board_logic.dart';
import 'level_config.dart';
import 'models.dart';

enum GamePhase { playing, levelComplete, gameOver }

enum Booster { undo, smash }

class _Snapshot {
  _Snapshot(this.board, this.score, this.movesUntilRise, this.nextRow);
  final Board board;
  final int score;
  final int movesUntilRise;
  final List<int> nextRow;
}

/// Owns all game state and sequences the animated steps of each turn.
class GameController extends ChangeNotifier {
  GameController._(this.config, this.board, this.score, this.movesUntilRise, this._nextId,
      {this.dailyDate}) {
    nextRow = BoardLogic.generateRow(board, _rng, config.spawnLo, config.spawnHi);
  }

  factory GameController.start(int level, {int score = 0}) {
    var id = 1;
    final cfg = LevelConfig.forLevel(level);
    final board = cfg.buildBoard(() => id++);
    return GameController._(cfg, board, score, cfg.riseEvery, id);
  }

  factory GameController.daily(DateTime date) {
    var id = 1;
    final cfg = LevelConfig.daily(date);
    final board = cfg.buildBoard(() => id++);
    return GameController._(cfg, board, 0, cfg.riseEvery, id,
        dailyDate: DateTime(date.year, date.month, date.day));
  }

  static GameController? fromSave(Map<String, dynamic>? s) {
    if (s == null) return null;
    try {
      final board = Board.fromJson(Map<String, dynamic>.from(s['board'] as Map));
      for (final c in board.cells) {
        c.tile.risen = true;
      }
      final c = GameController._(
        LevelConfig.forLevel(s['level'] as int),
        board,
        s['score'] as int,
        s['rise'] as int,
        s['nextId'] as int,
      );
      c.moves = s['moves'] as int? ?? 0;
      return c;
    } catch (_) {
      return null;
    }
  }

  static const int reviveCost = 150;

  final Random _rng = Random();
  final LevelConfig config;
  final DateTime? dailyDate;
  Board board;
  int score;
  int movesUntilRise;
  int moves = 0;
  int _nextId;
  late List<int> nextRow;

  GamePhase phase = GamePhase.playing;
  bool busy = false;
  bool hammerMode = false;
  bool revived = false;
  int lastStars = 0;
  int lastCoins = 0;

  /// Bonus booster granted by a Daily Challenge win.
  Booster? lastBoosterReward;

  /// Incremented on big combos so the UI can shake the board.
  int shakeTick = 0;

  final List<MergeGhost> ghosts = [];
  final List<FloatingText> texts = [];
  int _fxKey = 0;
  _Snapshot? _undo;
  bool _disposed = false;

  Storage get _store => Storage.instance;
  AudioService get _audio => AudioService.instance;

  bool get isDaily => dailyDate != null;
  int get level => config.level;
  int get coins => _store.coins;
  int get best => max(_store.bestScore, score);
  bool get hasUndoStep => _undo != null && !busy && phase == GamePhase.playing;
  double get goalProgress => (board.maxExp / config.goalExp).clamp(0.0, 1.0);

  int boosterCount(Booster b) => b == Booster.undo ? _store.undoCount : _store.smashCount;

  void addBoosters(Booster b, int n) {
    if (b == Booster.undo) {
      _store.undoCount = _store.undoCount + n;
    } else {
      _store.smashCount = _store.smashCount + n;
    }
    _notify();
  }

  int _id() => _nextId++;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _wait(int ms) => Future.delayed(Duration(milliseconds: ms));

  void _clearRisen() {
    for (final cell in board.cells) {
      cell.tile.risen = false;
    }
  }

  // ------------------------------------------------------------- actions --

  bool canMove(int from, int to) =>
      !busy && phase == GamePhase.playing && BoardLogic.canMove(board, from, to);

  Future<void> move(int from, int to) async {
    if (!canMove(from, to)) return;
    busy = true;
    hammerMode = false;
    _undo = _Snapshot(board.copy(), score, movesUntilRise, List.of(nextRow));
    _clearRisen();
    final tile = BoardLogic.move(board, from, to);
    moves++;
    _audio.play(Sfx.drop);
    _notify();
    await _wait(170);

    await _resolve({tile.id});
    if (_checkGoal()) return;

    movesUntilRise--;
    if (movesUntilRise <= 0) {
      await _rise();
      if (phase != GamePhase.playing) return;
    }
    busy = false;
    _save();
    _notify();
  }

  Future<void> _rise() async {
    if (!BoardLogic.canRise(board)) {
      _gameOver();
      return;
    }
    _clearRisen();
    BoardLogic.rise(board, nextRow, _id);
    movesUntilRise = config.riseEvery;
    nextRow = BoardLogic.generateRow(board, _rng, config.spawnLo, config.spawnHi);
    _audio.play(Sfx.rise, volume: 0.6);
    _notify();
    await _wait(280);
    await _resolve(const {});
    _checkGoal();
  }

  /// Repeatedly merges groups until the board is stable, scoring each chain.
  Future<void> _resolve(Set<int> focus) async {
    var chain = 0;
    var f = focus;
    while (true) {
      final before = {for (final c in board.cells) c.tile.id: (c: c.c, r: c.r)};
      final results = BoardLogic.mergeOnce(board, f, chain: chain + 1);
      if (results.isEmpty) break;
      chain++;
      var gained = 0;
      for (final m in results) {
        final tPos = before[m.target.id]!;
        for (final a in m.absorbed) {
          ghosts.add(MergeGhost(
            key: _fxKey++,
            exp: a.tile.exp,
            fromC: a.c,
            fromR: a.r,
            toC: tPos.c,
            toR: tPos.r,
          ));
        }
        gained += m.points;
        texts.add(FloatingText(
          key: _fxKey++,
          text: '+${m.points}',
          c: tPos.c.toDouble(),
          r: tPos.r.toDouble(),
        ));
        _store.totalMerges = _store.totalMerges + 1;
        if (m.target.exp > _store.highestTileExp) _store.highestTileExp = m.target.exp;
      }
      score += gained;
      if (!isDaily && score > _store.bestScore) _store.bestScore = score;
      f = {for (final m in results) m.target.id};
      _audio.playMerge(chain);
      _audio.haptic(chain > 1);
      if (chain >= 2) {
        const words = ['', '', 'nice', 'great', 'amazing', 'unstoppable'];
        texts.add(FloatingText(
          key: _fxKey++,
          text: tr(words[min(chain, words.length - 1)]),
          c: (board.cols - 1) / 2,
          r: board.rows * 0.62,
          big: true,
        ));
        if (chain >= 3) {
          shakeTick++;
          _audio.play(Sfx.combo, volume: 0.6);
        }
      }
      _notify();
      _scheduleFxCleanup();
      await _wait(chain == 1 ? 240 : 280);
    }
  }

  void _scheduleFxCleanup() {
    final ghostKeys = ghosts.map((g) => g.key).toSet();
    final textKeys = texts.map((t) => t.key).toSet();
    Timer(const Duration(milliseconds: 520), () {
      ghosts.removeWhere((g) => ghostKeys.contains(g.key));
      _notify();
    });
    Timer(const Duration(milliseconds: 1000), () {
      texts.removeWhere((t) => textKeys.contains(t.key));
      _notify();
    });
  }

  bool _checkGoal() {
    if (board.maxExp < config.goalExp || phase != GamePhase.playing) return false;
    phase = GamePhase.levelComplete;
    busy = false;
    lastStars = config.starsFor(board);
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
    } else {
      _store.setStars(level, lastStars);
      if (level + 1 > _store.unlockedLevel) _store.unlockedLevel = level + 1;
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
    _store.gamesPlayed = _store.gamesPlayed + 1;
    _audio.play(Sfx.over);
    _audio.haptic(true);
    if (!isDaily) _store.savedGame = null;
    _notify();
  }

  // ------------------------------------------------------------ boosters --

  /// Returns false when the player has no Undo boosters left.
  bool undo() {
    if (_store.undoCount <= 0) return false;
    final u = _undo;
    if (u == null || busy || phase != GamePhase.playing) return true;
    _store.undoCount = _store.undoCount - 1;
    board = u.board;
    score = u.score;
    movesUntilRise = u.movesUntilRise;
    nextRow = u.nextRow;
    _undo = null;
    _audio.play(Sfx.whoosh);
    _save();
    _notify();
    return true;
  }

  /// Returns false when the player has no Smash boosters left.
  bool toggleHammer() {
    if (busy || phase != GamePhase.playing) return true;
    if (!hammerMode && _store.smashCount <= 0) return false;
    hammerMode = !hammerMode;
    _audio.play(Sfx.tap);
    _notify();
    return true;
  }

  Future<bool> smash(int c, int r) async {
    if (!hammerMode || busy) return false;
    final t = board.at(c, r);
    if (t == null || _store.smashCount <= 0) return false;
    _store.smashCount = _store.smashCount - 1;
    busy = true;
    hammerMode = false;
    _undo = null;
    board.columns[c].removeAt(r);
    ghosts.add(MergeGhost(key: _fxKey++, exp: t.exp, fromC: c, fromR: r, toC: c, toR: r));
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

  /// Clears the top three rows once per game for coins.
  bool revive() {
    if (phase != GamePhase.gameOver || revived || _store.coins < reviveCost) return false;
    _store.coins = _store.coins - reviveCost;
    for (final col in board.columns) {
      if (col.length > board.rows - 3) col.removeRange(board.rows - 3, col.length);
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
    if (phase != GamePhase.playing || isDaily) return;
    _store.savedGame = {
      'level': level,
      'board': board.toJson(),
      'score': score,
      'rise': movesUntilRise,
      'nextId': _nextId,
      'moves': moves,
    };
  }

  void saveNow() => _save();
}
