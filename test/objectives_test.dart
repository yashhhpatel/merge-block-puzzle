import 'package:flutter_test/flutter_test.dart';
import 'package:merge_block_puzzle/game/board_logic.dart';
import 'package:merge_block_puzzle/game/game_controller.dart';
import 'package:merge_block_puzzle/game/level_config.dart';
import 'package:merge_block_puzzle/game/models.dart';
import 'package:merge_block_puzzle/game/objectives.dart';
import 'package:merge_block_puzzle/l10n/strings_e.dart';
import 'package:merge_block_puzzle/services/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Storage.init();
  });

  test('every puzzle level is solvable within its move limit', () {
    var checked = 0;
    for (var l = 1; l <= 300; l++) {
      if (!PuzzleGenerator.isPuzzleLevel(l)) continue;
      final cfg = LevelConfig.forLevel(l);
      expect(cfg.isPuzzle, isTrue);
      var id = 1;
      final p = PuzzleGenerator.forLevel(cfg, () => id++);
      expect(p.goalExp, greaterThanOrEqualTo(p.board.maxExp + 2), reason: 'level $l too easy');
      final r = Solver.bestReachable(p.board, maxDepth: p.moves, beam: 24);
      expect(r.exp, greaterThanOrEqualTo(p.goalExp), reason: 'level $l unsolvable in ${p.moves}');
      checked++;
    }
    expect(checked, greaterThan(30));
  });

  test('objectives rotate and stay sensible', () {
    final types = <ObjectiveType>{};
    for (var l = 1; l <= 300; l++) {
      final o = Objective.forLevel(LevelConfig.forLevel(l));
      types.add(o.type);
      if (o.type == ObjectiveType.score) expect(o.target, greaterThan(0));
      if (l < 6) expect(o.type, ObjectiveType.reachTile);
      if (LevelConfig.isBossLevel(l)) expect(o.type, ObjectiveType.defeatBoss);
      expect(o.moveLimit, greaterThanOrEqualTo(0));
    }
    expect(types, containsAll(ObjectiveType.values));
  });

  test('freeze stops rows; move limit ends the game; undo restores moves', () async {
    // Level 10 is a score level with rows every 2 moves.
    final g = GameController.start(10);
    final before = g.board.tileCount;
    expect(g.useFreeze(), isTrue);
    expect(g.freezeMoves, 3);
    for (var i = 0; i < 2; i++) {
      final m = _anyMove(g);
      await g.move(m.$1, m.$2);
    }
    expect(g.freezeMoves, 1);
    // No row entered while frozen (merges may only remove tiles).
    expect(g.board.tileCount, lessThanOrEqualTo(before));

    g.addLevelCharge(Booster.undo, 5);
    final movesBefore = g.moves;
    final m = _anyMove(g);
    await g.move(m.$1, m.$2);
    g.undo();
    expect(g.moves, movesBefore);
  });

  test('puzzle level ends when moves run out', () async {
    final level = List.generate(60, (i) => i + 1).firstWhere(PuzzleGenerator.isPuzzleLevel);
    final g = GameController.start(level);
    expect(g.moveLimit, greaterThan(0));
    expect(g.rowsActive, isFalse);
    var guard = 0;
    while (g.phase == GamePhase.playing && guard++ < 100) {
      // Deliberately poor play: shuffle tiles back and forth.
      final m = _anyMove(g);
      await g.move(m.$1, m.$2);
    }
    expect(g.phase, isNot(GamePhase.playing));
    if (g.phase == GamePhase.gameOver) {
      expect(g.outOfMoves, isTrue);
      Storage.instance.coins = 1000;
      expect(g.revive(), isTrue);
      expect(g.movesLeft, 5);
    }
  });

  test('swap exchanges two blocks without using a move', () async {
    final g = GameController.start(3);
    final a = g.board.columns[0].first;
    final b = g.board.columns[4].first;
    expect(g.toggleSwap(), isTrue);
    await g.swapTap(0, 0);
    expect(g.swapFirstId, a.id);
    await g.swapTap(4, 0);
    expect(g.moves, 0);
    expect(g.board.find(a.id)?.c ?? 4, 4, reason: 'a moved (or merged away)');
    expect(g.board.find(b.id)?.c ?? 0, 0);
    expect(g.boosterCount(Booster.swap), 0, reason: 'used the free Swap of this level');
  });

  test('frozen tiles cannot be swapped', () async {
    final g = GameController.start(3);
    g.board.columns[0].first.ice = 2;
    g.toggleSwap();
    await g.swapTap(0, 0);
    expect(g.swapFirstId, isNull);
  });

  test('objective strings exist in every language', () {
    final keys = objectiveStrings['en']!.keys;
    expect(objectiveStrings, hasLength(15));
    for (final e in objectiveStrings.entries) {
      final missing = keys.where((k) => !e.value.containsKey(k)).toList();
      expect(missing, isEmpty, reason: '${e.key} missing $missing');
    }
  });

  test('json round trip keeps objective progress', () async {
    final g = GameController.start(23);
    g.objIce = 2;
    g.freezeMoves = 2;
    g.saveNow();
    final r = GameController.fromSave(Storage.instance.savedGame)!;
    expect(r.objective.type, g.objective.type);
    expect(r.objIce, 2);
    expect(r.freezeMoves, 2);
    expect(r.board.tileCount, g.board.tileCount);
    expect(Tile, isNotNull);
  });
}

(int, int) _anyMove(GameController g) {
  final b = g.board;
  for (var f = 0; f < b.cols; f++) {
    for (var t = 0; t < b.cols; t++) {
      if (BoardLogic.canMove(b, f, t)) return (f, t);
    }
  }
  throw StateError('no moves');
}
