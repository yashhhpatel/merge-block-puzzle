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
    final pass = BoardLogic.mergeOnce(b, {});
    expect(pass.merges, hasLength(1));
    expect(b.columns[0], [lower]);
    expect(lower.exp, 4);
    expect(pass.merges.first.points, 16);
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
    final b = boardOf([[1, 2], [1]]);
    var passes = 0;
    while (!BoardLogic.mergeOnce(b, {}).isEmpty) {
      passes++;
    }
    expect(passes, 2);
    expect(b.tileCount, 1);
    expect(b.maxExp, 3);
  });

  test('moves respect full columns and immovable tops', () {
    final b = boardOf([[1], [2, 3]], rows: 2);
    expect(BoardLogic.canMove(b, 0, 1), isFalse);
    expect(BoardLogic.canMove(b, 1, 0), isTrue);
    expect(BoardLogic.canMove(b, 0, 0), isFalse);
    b.columns[1].last.ice = 2;
    expect(BoardLogic.canMove(b, 1, 0), isFalse, reason: 'frozen tiles cannot move');
  });

  group('ice', () {
    test('frozen tiles do not merge and crack from adjacent merges', () {
      // Col0: 3 (frozen) ; col1: 2,2 merge next to it.
      final b = boardOf([[3], [2, 2]]);
      final ice = b.columns[0][0]..ice = 2;
      var pass = BoardLogic.mergeOnce(b, {});
      expect(pass.cracked, [ice]);
      expect(ice.ice, 1);
      // Another merge beside it breaks the ice; then 3+3 can merge.
      b.columns[1].add(t(3)); // col1: 3,3 → merges into 4 beside ice
      pass = BoardLogic.mergeOnce(b, {});
      expect(ice.ice, 0);
      expect(pass.iceBroken, 1);
    });

    test('ice tile is excluded from groups', () {
      final b = boardOf([[4], [4]]);
      b.columns[0][0].ice = 2;
      expect(BoardLogic.findGroups(b), isEmpty);
    });
  });

  test('bomb clears its 3x3 area when it merges', () {
    // 3 columns, bomb pair in the middle bottom, neighbours around it.
    final b = boardOf([[7, 8], [2, 2, 9], [6, 5]]);
    b.columns[1][0].bomb = true;
    final pass = BoardLogic.mergeOnce(b, {});
    expect(pass.blasts, hasLength(1));
    // Survivor is the merged 8 at (1,0); the 9 two rows up is out of range.
    expect(b.tileCount, 2);
    expect(b.columns[1].map((t) => t.exp), [3, 9]);
    expect(b.columns[1].first.bomb, isFalse);
  });

  test('wild copies its neighbour and merges', () {
    final b = boardOf([[6], [0]]);
    b.columns[1][0].wild = true;
    final pass = BoardLogic.mergeOnce(b, {});
    expect(pass.wildsResolved, hasLength(1));
    expect(b.tileCount, 1);
    expect(b.maxExp, 7);
  });

  test('locked tile opens once the target value exists', () {
    final b = boardOf([[2], [5, 5]]);
    final locked = b.columns[0][0]..lockExp = 6;
    expect(locked.movable, isFalse);
    final pass = BoardLogic.mergeOnce(b, {});
    expect(pass.unlocked, [locked]);
    expect(locked.isLocked, isFalse);
  });

  test('boss takes damage from adjacent merges and dies', () {
    final b = boardOf([[0], [3, 3]]);
    final boss = b.columns[0][0]
      ..bossHp = 2
      ..bossMaxHp = 2;
    var pass = BoardLogic.mergeOnce(b, {});
    expect(pass.bossDamage, 1);
    expect(boss.bossHp, 1);
    b.columns[1].add(t(4)); // 4 on 4 → merge beside boss again
    pass = BoardLogic.mergeOnce(b, {});
    expect(pass.bossKilled, isTrue);
    expect(b.boss, isNull);
  });

  test('gravity-flip rows land on top of each column', () {
    final b = boardOf([[1], [2]]);
    final row = [Tile(id: -1, exp: 5), Tile(id: -1, exp: 6)];
    BoardLogic.rise(b, row, () => id++, fromTop: true);
    expect(b.columns[0].last.exp, 5);
    expect(b.columns[1].last.exp, 6);
    expect(b.columns[0].last.enter, Enter.fromAbove);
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
      final top = BoardLogic.generateRow(b, rng, 1, 5, onTop: true);
      for (var c = 0; c < top.length; c++) {
        expect(top[c], isNot(b.columns[c].last.exp));
      }
    }
  });

  test('rise is blocked when any column is full', () {
    final b = boardOf([[1, 2], [3]], rows: 2);
    expect(BoardLogic.canRise(b), isFalse);
  });

  test('level configs scale endlessly and introduce mechanics on schedule', () {
    var prevGoal = 0;
    for (var l = 1; l <= 400; l++) {
      final c = LevelConfig.forLevel(l);
      expect(c.goalExp, greaterThanOrEqualTo(prevGoal));
      expect(c.spawnLo, lessThanOrEqualTo(c.spawnHi));
      expect(c.spawnHi, lessThan(c.goalExp));
      expect(c.riseEvery, greaterThanOrEqualTo(1));
      prevGoal = c.goalExp;
      final b = c.buildBoard(() => id++);
      expect(b.tileCount, c.startRows * LevelConfig.cols + (c.isBoss ? 1 : 0));
      expect(BoardLogic.findGroups(b), isEmpty, reason: 'level $l starts with a free merge');
      if (l < Milestones.ice) expect(c.mechanics, isEmpty, reason: 'level $l');
    }
    expect(LevelConfig.forLevel(Milestones.ice).mechanics, contains(Mechanic.ice));
    expect(LevelConfig.forLevel(Milestones.bomb).mechanics, contains(Mechanic.bomb));
    expect(LevelConfig.forLevel(Milestones.locked).mechanics, contains(Mechanic.locked));
    expect(LevelConfig.forLevel(Milestones.wild).mechanics, contains(Mechanic.wild));
    expect(LevelConfig.forLevel(Milestones.boss).mechanics, contains(Mechanic.boss));
    expect(LevelConfig.forLevel(Milestones.gravity).mechanics, contains(Mechanic.gravity));
    expect(LevelConfig.forLevel(Milestones.boss).buildBoard(() => id++).boss, isNotNull);
  });

  test('board json round trip keeps specials', () {
    final b = boardOf([[1, 4], [], [7]]);
    b.columns[0][0].ice = 1;
    b.columns[0][1].bomb = true;
    b.columns[2][0].lockExp = 9;
    final r = Board.fromJson(b.toJson());
    expect(r.columns.map((c) => c.map((t) => t.exp).toList()).toList(), [[1, 4], [], [7]]);
    expect(r.columns[0][0].ice, 1);
    expect(r.columns[0][1].bomb, isTrue);
    expect(r.columns[2][0].lockExp, 9);
  });
}
