import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:merge_block_puzzle/game/game_controller.dart';
import 'package:merge_block_puzzle/main.dart';
import 'package:merge_block_puzzle/services/storage.dart';
import 'package:merge_block_puzzle/ui/widgets/board_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'tutorial': true});
    await Storage.init();
  });

  testWidgets('home to game, play several moves without errors', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MergeBlockApp());
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('PLAY'), findsOneWidget);

    await tester.tap(find.textContaining('PLAY'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(BoardView), findsOneWidget);
    expect(find.text('LEVEL 1'), findsOneWidget);

    final board = tester.getRect(find.byType(BoardView));
    final cell = board.width / 5;
    // Tap-select column 0 then drop onto columns 1..4, several times.
    for (var i = 0; i < 6; i++) {
      await tester.tapAt(Offset(board.left + cell * (i % 5) + 4, board.bottom - 10));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(Offset(board.left + cell * ((i + 2) % 5) + cell / 2, board.bottom - 10));
      for (var k = 0; k < 20; k++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }
    // Drag gesture as well.
    await tester.dragFrom(Offset(board.left + cell / 2, board.bottom - cell * 1.5), Offset(cell * 3, 0));
    for (var k = 0; k < 20; k++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    // Let pending effect timers finish before teardown.
    await tester.pump(const Duration(seconds: 2));
  });

  test('controller reaches game over or keeps playing sanely under random play', () async {
    final g = GameController.start(1);
    var steps = 0;
    while (g.phase == GamePhase.playing && steps < 400) {
      final b = g.board;
      final from = List.generate(b.cols, (i) => i).firstWhere((c) => b.height(c) > 0, orElse: () => 0);
      final to = (from + 1 + steps % (b.cols - 1)) % b.cols;
      if (g.canMove(from, to)) {
        await g.move(from, to);
      } else {
        // pick any legal move
        var moved = false;
        for (var f = 0; f < b.cols && !moved; f++) {
          for (var t = 0; t < b.cols && !moved; t++) {
            if (g.canMove(f, t)) {
              await g.move(f, t);
              moved = true;
            }
          }
        }
        if (!moved) break;
      }
      steps++;
      for (final col in g.board.columns) {
        expect(col.length, lessThanOrEqualTo(g.board.rows));
      }
    }
    expect(steps, greaterThan(0));
  });
}
