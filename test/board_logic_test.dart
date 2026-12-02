import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:merge_block_puzzle/game/board_logic.dart';
import 'package:merge_block_puzzle/game/level_config.dart';
import 'package:merge_block_puzzle/game/models.dart';

void main() {
  var id = 1;
  Tile t(int exp) => Tile(id: id++, exp: exp);

  Board boardOf(List<List<int>> cols, {int rows = 8}) {
    final b = Board(cols.length, rows);
    for (var c = 0; c < cols.length; c++) {
      b.columns[c].addAll(cols[c].map(t));
    }
    return b;
  }

  test('vertical pair merges into the lower tile', () {
    final b = boardOf([[3, 3], [], []]);
    final lower = b.columns[0][0];
    final res = BoardLogic.mergeOnce(b, {});
    expect(res, hasLength(1));
    expect(b.columns[0], [lower]);
    expect(lower.exp, 4);
    expect(res.first.points, 16);
  });

  test('three connected tiles jump two powers', () {
    final b = boardOf([[2], [2], [2]]);
    BoardLogic.mergeOnce(b, {});
    expect(b.tileCount, 1);
    expect(b.maxExp, 4);
  });

  test('horizontal pair prefers the moved tile', () {
    final b = boardOf([[5], [5]]);
    final moved = b.columns[1][0];
    BoardLogic.mergeOnce(b, {moved.id});
    expect(b.columns[0], isEmpty);
    expect(b.columns[1], [moved]);
  });

  test('chain reaction resolves over several passes', () {
    // Col0: 1,2  Col1: 1 → 1+1 merge to 2 at (0,0); col0 then [2,2] → 3.
    final b = boardOf([[1, 2], [1]]);
    var passes = 0;
    while (BoardLogic.mergeOnce(b, {}).isNotEmpty) {
      passes++;
    }
    expect(passes, 2);
    expect(b.tileCount, 1);
    expect(b.maxExp, 3);
  });

  test('moves respect full columns', () {
    final b = boardOf([[1], [2, 3]], rows: 2);
    expect(BoardLogic.canMove(b, 0, 1), isFalse);
    expect(BoardLogic.canMove(b, 1, 0), isTrue);
    expect(BoardLogic.canMove(b, 0, 0), isFalse);
  });

  test('generated rows never self-match', () {
    final rng = Random(1);
    for (var i = 0; i < 200; i++) {
      final b = boardOf([[1], [2], [3], [4], [5]]);
      final row = BoardLogic.generateRow(b, rng, 1, 5);
      for (var c = 0; c < row.length; c++) {
        expect(row[c], isNot(b.at(c, 0)!.exp));
        if (c > 0) expect(row[c], isNot(row[c - 1]));
      }
    }
  });

  test('rise is blocked when any column is full', () {
    final b = boardOf([[1, 2], [3]], rows: 2);
    expect(BoardLogic.canRise(b), isFalse);
  });

  test('level configs scale endlessly and stay valid', () {
    var prevGoal = 0;
    for (var l = 1; l <= 500; l++) {
      final c = LevelConfig.forLevel(l);
      expect(c.goalExp, greaterThanOrEqualTo(prevGoal));
      expect(c.spawnLo, lessThanOrEqualTo(c.spawnHi));
      expect(c.spawnHi, lessThan(c.goalExp));
      expect(c.riseEvery, greaterThanOrEqualTo(1));
      prevGoal = c.goalExp;
      final b = c.buildBoard(() => id++);
      expect(b.tileCount, c.startRows * LevelConfig.cols);
      expect(BoardLogic.findGroups(b), isEmpty);
    }
  });

  test('board json round trip', () {
    final b = boardOf([[1, 4], [], [7]]);
    final r = Board.fromJson(b.toJson());
    expect(r.columns.map((c) => c.map((t) => t.exp).toList()).toList(), [[1, 4], [], [7]]);
  });
}
