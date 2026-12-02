import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:merge_block_puzzle/game/game_controller.dart';
import 'package:merge_block_puzzle/game/level_config.dart';
import 'package:merge_block_puzzle/l10n/l10n.dart';
import 'package:merge_block_puzzle/l10n/strings_a.dart' as a;
import 'package:merge_block_puzzle/l10n/strings_b.dart' as b;
import 'package:merge_block_puzzle/l10n/strings_en.dart';
import 'package:merge_block_puzzle/main.dart';
import 'package:merge_block_puzzle/services/storage.dart';
import 'package:merge_block_puzzle/ui/screens/daily_screen.dart';
import 'package:merge_block_puzzle/ui/screens/home_screen.dart';
import 'package:merge_block_puzzle/ui/screens/settings_screen.dart';
import 'package:merge_block_puzzle/ui/widgets/board_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester t, [int frames = 15]) async {
  for (var i = 0; i < frames; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void phone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2340);
  t.view.devicePixelRatio = 2.75;
  addTearDown(t.view.reset);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'tutorial': true, 'lang': 'en'});
    await Storage.init();
    L10n.instance.load();
  });

  test('every language defines every English key', () {
    final tables = {
      'hi': a.hi, 'es': a.es, 'fr': a.fr, 'de': a.de, 'pt': a.pt, 'ru': a.ru, 'it': a.it,
      'ja': b.ja, 'ko': b.ko, 'zh': b.zh, 'ar': b.ar, 'tr': b.tr, 'id': b.id, 'vi': b.vi,
    };
    expect(L10n.languages, hasLength(15));
    for (final e in tables.entries) {
      final missing = en.keys.where((k) => !e.value.containsKey(k)).toList();
      expect(missing, isEmpty, reason: '${e.key} is missing $missing');
    }
  });

  testWidgets('home to game, play several moves without errors', (tester) async {
    phone(tester);
    await tester.pumpWidget(const MergeBlockApp(home: HomeScreen()));
    await settle(tester, 10);
    expect(find.textContaining('PLAY'), findsOneWidget);

    await tester.tap(find.textContaining('PLAY'));
    await settle(tester, 6);
    expect(find.byType(BoardView), findsOneWidget);
    expect(find.text('LEVEL 1'), findsOneWidget);

    final board = tester.getRect(find.byType(BoardView));
    final cell = board.width / 5;
    for (var i = 0; i < 6; i++) {
      await tester.tapAt(Offset(board.left + cell * (i % 5) + 4, board.bottom - 10));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(Offset(board.left + cell * ((i + 2) % 5) + cell / 2, board.bottom - 10));
      await settle(tester, 20);
    }
    await tester.dragFrom(Offset(board.left + cell / 2, board.bottom - cell * 1.5), Offset(cell * 3, 0));
    await settle(tester, 20);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings pages render and language switches live', (tester) async {
    phone(tester);
    await tester.pumpWidget(const MergeBlockApp(home: SettingsScreen()));
    await settle(tester);
    expect(find.text('Remove Ads'), findsOneWidget);
    expect(find.text('Contact Us'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);

    for (final page in ['Contact Us', 'Privacy Policy', 'Remove Ads']) {
      await tester.tap(find.text(page));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: page);
      await tester.tap(find.byType(BackButtonIcon).last);
      await settle(tester);
    }

    await tester.tap(find.text('Language'));
    await settle(tester);
    await tester.tap(find.text('Español'));
    await settle(tester);
    await tester.tap(find.byType(BackButtonIcon).last);
    await settle(tester);
    expect(find.text('Ajustes'), findsOneWidget);
    expect(find.text('Quitar anuncios'), findsOneWidget);
    expect(tester.takeException(), isNull);
    L10n.instance.select('en');
  });

  testWidgets('daily calendar renders and opens a challenge', (tester) async {
    phone(tester);
    await tester.pumpWidget(const MergeBlockApp(home: DailyScreen()));
    await settle(tester);
    expect(find.text('Daily Challenge'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await settle(tester);
    await tester.tap(find.text('15'));
    await settle(tester);
    await tester.tap(find.text('PLAY CHALLENGE'));
    await settle(tester, 8);
    expect(find.byType(BoardView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('daily configs cover a year and are deterministic', () {
    final start = DateTime(2026, 1, 1);
    for (var i = 0; i < 366; i++) {
      final d = start.add(Duration(days: i));
      final c1 = LevelConfig.daily(d), c2 = LevelConfig.daily(d);
      expect(c1.goalExp, c2.goalExp);
      expect(c1.seed, c2.seed);
      expect(c1.spawnHi, lessThan(c1.goalExp));
      expect(c1.difficulty, isNotNull);
    }
  });

  test('boosters: undo needs stock, ad top-up adds stock', () async {
    Storage.instance.undoCount = 0;
    final g = GameController.start(1);
    expect(g.undo(), isFalse, reason: 'out of stock should ask for an ad');
    g.addBoosters(Booster.undo, 2);
    expect(g.boosterCount(Booster.undo), 2);
    Storage.instance.smashCount = 0;
    expect(g.toggleHammer(), isFalse);
  });

  test('controller plays sanely under random play', () async {
    final g = GameController.start(1);
    var steps = 0;
    while (g.phase == GamePhase.playing && steps < 400) {
      var moved = false;
      final b = g.board;
      for (var f = 0; f < b.cols && !moved; f++) {
        for (var t = 0; t < b.cols && !moved; t++) {
          if ((f + steps) % 2 == 0 && g.canMove(f, t)) {
            await g.move(f, t);
            moved = true;
          }
        }
      }
      if (!moved) {
        for (var f = 0; f < b.cols && !moved; f++) {
          for (var t = 0; t < b.cols && !moved; t++) {
            if (g.canMove(f, t)) {
              await g.move(f, t);
              moved = true;
            }
          }
        }
      }
      if (!moved) break;
      steps++;
      for (final col in g.board.columns) {
        expect(col.length, lessThanOrEqualTo(g.board.rows));
      }
    }
    expect(steps, greaterThan(0));
  });
}
