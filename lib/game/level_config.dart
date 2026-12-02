import 'dart:math';

import 'board_logic.dart';
import 'models.dart';

/// Procedurally derived parameters for any level number (1..∞).
///
/// Difficulty grows along several axes so levels stay fresh forever:
/// higher goal tiles, more starting rows, a faster rising floor and a wider
/// spread of spawned values.
class LevelConfig {
  LevelConfig._({
    required this.level,
    required this.goalExp,
    required this.startRows,
    required this.riseEvery,
    required this.spawnLo,
    required this.spawnHi,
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
    );
  }

  int get goalValue => 1 << goalExp;

  /// Builds the deterministic starting board for this level.
  Board buildBoard(int Function() nextId) {
    final rng = Random(level * 7919 + 17);
    final b = Board(cols, rows);
    for (var i = 0; i < startRows; i++) {
      BoardLogic.rise(b, BoardLogic.generateRow(b, rng, spawnLo, spawnHi), nextId);
    }
    for (final cell in b.cells) {
      cell.tile.risen = false;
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

  int coinsFor(int stars) => 10 + stars * 10 + level * 2;
}
