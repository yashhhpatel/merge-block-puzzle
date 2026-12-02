import 'dart:math';

import 'board_logic.dart';
import 'models.dart';
import 'objectives.dart';

enum Difficulty { easy, medium, hard, expert }

enum GameMode { level, daily, endless, timeAttack }

enum Mechanic { ice, bomb, locked, wild, boss, gravity }

/// Level at which each feature first appears ("reach level N").
class Milestones {
  Milestones._();
  static const streak = 10;
  static const firstSkin = 10;
  static const ice = 20;
  static const bomb = 35;
  static const themes = 50;
  static const locked = 50;
  static const wild = 75;
  static const boss = 100;
  static const gravity = 150;
  static const modes = 200;
}

/// Procedurally derived parameters for any level number (1..∞), any
/// calendar day's Daily Challenge, or the Endless / Time Attack modes.
class LevelConfig {
  LevelConfig._({
    required this.mode,
    required this.level,
    required this.goalExp,
    required this.startRows,
    required this.riseEvery,
    required this.spawnLo,
    required this.spawnHi,
    required this.seed,
    this.difficulty,
    this.iceStart = 0,
    this.bombStart = 0,
    this.lockedCount = 0,
    this.lockExp = 0,
    this.bossHp = 0,
    this.gravityFlip = false,
    this.rules = SpawnRules.none,
    this.timeLimit = 0,
  });

  static const int cols = 5;
  static const int rows = 8;

  final GameMode mode;
  final int level;

  /// Create a tile of `2^goalExp` to clear the level (unused for bosses
  /// and the score modes).
  final int goalExp;
  final int startRows;

  /// A new row enters after this many moves.
  final int riseEvery;
  final int spawnLo;
  final int spawnHi;
  final int seed;
  final Difficulty? difficulty;

  final int iceStart;
  final int bombStart;
  final int lockedCount;
  final int lockExp;
  final int bossHp;
  final bool gravityFlip;
  final SpawnRules rules;

  /// Seconds, Time Attack only.
  final int timeLimit;

  /// Puzzle levels: fixed board, no rising rows, strict move limit.
  bool get isPuzzle => mode == GameMode.level && PuzzleGenerator.isPuzzleLevel(level);

  bool get isDaily => mode == GameMode.daily;
  bool get isBoss => bossHp > 0;
  bool get hasGoal => mode == GameMode.level || mode == GameMode.daily;
  int get goalValue => 1 << goalExp;

  List<Mechanic> get mechanics => [
        if (iceStart > 0 || rules.iceChance > 0) Mechanic.ice,
        if (bombStart > 0 || rules.bombChance > 0) Mechanic.bomb,
        if (lockedCount > 0) Mechanic.locked,
        if (rules.wildChance > 0) Mechanic.wild,
        if (isBoss) Mechanic.boss,
        if (gravityFlip) Mechanic.gravity,
      ];

  static bool isGravityLevel(int l) => l >= Milestones.gravity && (l % 10 == 5 || l % 50 == 0);
  static bool isBossLevel(int l) => l >= Milestones.boss && l % 10 == 0 && !isGravityLevel(l);

  factory LevelConfig.forLevel(int level) {
    final l = max(1, level);
    final goalExp = min(6 + (l * 0.7).ceil(), 20);
    final startRows = min(2 + (l - 1) ~/ 4, 4);
    final riseEvery = l <= 3 ? 3 : (l <= 12 ? 2 : (l % 3 == 0 ? 1 : 2));
    // Keep at most 5 distinct spawn values so merges stay reachable.
    final spawnHi = min(3 + (l + 1) ~/ 3, goalExp - 4);
    final spawnLo = max(1, spawnHi - 4);
    final boss = isBossLevel(l);
    final gravity = isGravityLevel(l);
    return LevelConfig._(
      mode: GameMode.level,
      level: l,
      goalExp: goalExp,
      startRows: boss ? min(startRows, 3) : startRows,
      // Rows dropping on top are harsher, so they come a bit slower.
      riseEvery: gravity ? max(riseEvery, 2) : riseEvery,
      spawnLo: spawnLo,
      spawnHi: spawnHi,
      seed: l * 7919 + 17,
      iceStart: l >= Milestones.ice ? min(1 + (l - Milestones.ice) ~/ 15, 4) : 0,
      bombStart: l >= Milestones.bomb && (l == Milestones.bomb || l % 4 == 3) ? 1 : 0,
      lockedCount: l >= Milestones.locked ? min(1 + (l - Milestones.locked) ~/ 30, 3) : 0,
      lockExp: l >= Milestones.locked ? min(spawnHi + 3, goalExp - 1) : 0,
      bossHp: boss ? min(6 + (l - Milestones.boss) ~/ 10 * 2, 30) : 0,
      gravityFlip: gravity,
      rules: SpawnRules(
        iceChance: l >= Milestones.ice + 2 ? 0.10 : 0,
        bombChance: l >= Milestones.bomb ? 0.07 : 0,
        wildChance: l >= Milestones.wild ? 0.06 : 0,
      ),
    );
  }

  /// Weekly rhythm: Mon/Tue easy, Wed/Thu medium, Fri/Sat hard, Sun expert,
  /// with a seeded twist so no two days play the same. Harder days mix in
  /// ice and bombs.
  factory LevelConfig.daily(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    final seed = d.year * 10000 + d.month * 100 + d.day;
    final rng = Random(seed);
    final diff = switch (d.weekday) {
      DateTime.monday || DateTime.tuesday => Difficulty.easy,
      DateTime.wednesday || DateTime.thursday => Difficulty.medium,
      DateTime.friday || DateTime.saturday => Difficulty.hard,
      _ => Difficulty.expert,
    };
    final (goal, start, rise, hi) = switch (diff) {
      Difficulty.easy => (8 + rng.nextInt(2), 2, 3, 4),
      Difficulty.medium => (9 + rng.nextInt(2), 3, 2, 5),
      Difficulty.hard => (10 + rng.nextInt(2), 3, 2, 6),
      Difficulty.expert => (11 + rng.nextInt(2), 4, 1 + rng.nextInt(2), 7),
    };
    return LevelConfig._(
      mode: GameMode.daily,
      level: 0,
      goalExp: goal,
      startRows: start,
      riseEvery: rise,
      spawnLo: max(1, hi - 4),
      spawnHi: hi,
      seed: seed,
      difficulty: diff,
      iceStart: diff.index >= Difficulty.hard.index ? 2 : 0,
      bombStart: diff == Difficulty.expert ? 1 : 0,
      rules: SpawnRules(
        iceChance: diff.index >= Difficulty.hard.index ? 0.08 : 0,
        bombChance: diff == Difficulty.expert ? 0.08 : 0,
      ),
    );
  }

  /// No goal; the spawn range follows the player's best block.
  factory LevelConfig.endless() => LevelConfig._(
        mode: GameMode.endless,
        level: 0,
        goalExp: 30,
        startRows: 3,
        riseEvery: 2,
        spawnLo: 1,
        spawnHi: 5,
        seed: DateTime.now().millisecondsSinceEpoch,
        iceStart: 1,
        rules: const SpawnRules(iceChance: 0.06, bombChance: 0.06, wildChance: 0.05),
      );

  /// Two minutes to score as much as possible; combos add time.
  factory LevelConfig.timeAttack() => LevelConfig._(
        mode: GameMode.timeAttack,
        level: 0,
        goalExp: 30,
        startRows: 3,
        riseEvery: 2,
        spawnLo: 1,
        spawnHi: 5,
        seed: DateTime.now().millisecondsSinceEpoch,
        rules: const SpawnRules(bombChance: 0.08, wildChance: 0.06),
        timeLimit: 120,
      );

  /// Spawn range for score modes grows with the best block on the board.
  ({int lo, int hi}) spawnRangeFor(Board b) {
    if (hasGoal) return (lo: spawnLo, hi: spawnHi);
    final hi = (b.maxExp - 3).clamp(spawnHi, 16);
    return (lo: max(1, hi - 4), hi: hi);
  }

  /// Builds the deterministic starting board. Tiles are flagged to slide in
  /// when the level opens. Special blocks are sprinkled on top.
  Board buildBoard(int Function() nextId) {
    final rng = Random(seed);
    final b = Board(cols, rows);
    for (var i = 0; i < startRows; i++) {
      final exps = BoardLogic.generateRow(b, rng, spawnLo, spawnHi);
      BoardLogic.rise(b, [for (final e in exps) Tile(id: -1, exp: e)], nextId);
    }

    final regular = [for (final c in b.cells) c.tile]..shuffle(rng);
    var i = 0;
    for (var k = 0; k < lockedCount && i < regular.length; k++) {
      regular[i++].lockExp = lockExp;
    }
    for (var k = 0; k < iceStart && i < regular.length; k++) {
      regular[i++].ice = 2;
    }
    for (var k = 0; k < bombStart && i < regular.length; k++) {
      regular[i++].bomb = true;
    }
    if (isBoss) {
      // On top of the middle column so the starting rows don't shift.
      b.columns[cols ~/ 2].add(
        Tile(id: nextId(), exp: 0, bossHp: bossHp, bossMaxHp: bossHp, enter: Enter.fromAbove),
      );
    }
    return b;
  }

  /// Stars earned depend on how much free space was left when the goal hit.
  int starsFor(Board b) {
    final free = b.emptyCells / (cols * rows);
    if (free >= 0.55) return 3;
    if (free >= 0.3) return 2;
    return 1;
  }

  /// Stars for move-limited levels depend on moves to spare.
  int starsForMoves(int used, int limit) {
    final spare = limit - used;
    if (spare >= max(2, limit ~/ 4)) return 3;
    if (spare >= 1) return 2;
    return 1;
  }

  int coinsFor(int stars) {
    if (isDaily) return 40 + difficulty!.index * 30;
    return 10 + stars * 10 + level * 2 + (isBoss ? 60 : 0);
  }
}
