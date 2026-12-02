import 'dart:math';

import 'board_logic.dart';
import 'models.dart';

enum Difficulty { easy, medium, hard, expert }

/// Procedurally derived parameters for any level number (1..∞) or any
/// calendar day's Daily Challenge.
///
/// Difficulty grows along several axes so levels stay fresh forever:
/// higher goal tiles, more starting rows, a faster rising floor and a
/// higher spread of spawned values.
class LevelConfig {
  LevelConfig._({
    required this.level,
    required this.goalExp,
    required this.startRows,
    required this.riseEvery,
    required this.spawnLo,
    required this.spawnHi,
    required this.seed,
    this.difficulty,
  });

  static const int cols = 5;
  static const int rows = 8;

  final int level;

  /// Create a tile of `2^goalExp` to clear the level.
  final int goalExp;
  final int startRows;

  /// A new row rises after this many moves.
  final int riseEvery;
  final int spawnLo;
  final int spawnHi;
  final int seed;

  /// Set for daily challenges only.
  final Difficulty? difficulty;

  factory LevelConfig.forLevel(int level) {
    final l = max(1, level);
    final goalExp = min(6 + (l * 0.7).ceil(), 20);
    final startRows = min(2 + (l - 1) ~/ 4, 4);
    final riseEvery = l <= 3 ? 3 : (l <= 12 ? 2 : (l % 3 == 0 ? 1 : 2));
    // Keep at most 5 distinct spawn values so merges stay reachable.
    final spawnHi = min(3 + (l + 1) ~/ 3, goalExp - 4);
    final spawnLo = max(1, spawnHi - 4);
    return LevelConfig._(
      level: l,
      goalExp: goalExp,
      startRows: startRows,
      riseEvery: riseEvery,
      spawnLo: spawnLo,
      spawnHi: spawnHi,
      seed: l * 7919 + 17,
    );
  }

  /// Weekly rhythm: Mon/Tue easy, Wed/Thu medium, Fri/Sat hard, Sun expert,
  /// with a seeded twist so no two days play the same.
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
      level: 0,
      goalExp: goal,
      startRows: start,
      riseEvery: rise,
      spawnLo: max(1, hi - 4),
      spawnHi: hi,
      seed: seed,
      difficulty: diff,
    );
  }

  int get goalValue => 1 << goalExp;
  bool get isDaily => difficulty != null;

  /// Builds the deterministic starting board. Tiles are flagged as risen so
  /// they slide in when the level opens.
  Board buildBoard(int Function() nextId) {
    final rng = Random(seed);
    final b = Board(cols, rows);
    for (var i = 0; i < startRows; i++) {
      BoardLogic.rise(b, BoardLogic.generateRow(b, rng, spawnLo, spawnHi), nextId);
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

  int coinsFor(int stars) {
    if (isDaily) return 40 + difficulty!.index * 30;
    return 10 + stars * 10 + level * 2;
  }
}
