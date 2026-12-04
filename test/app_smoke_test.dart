import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:merge_block_puzzle/game/game_controller.dart';
import 'package:merge_block_puzzle/game/level_config.dart';
import 'package:merge_block_puzzle/game/models.dart';
import 'package:merge_block_puzzle/l10n/l10n.dart';
import 'package:merge_block_puzzle/l10n/strings_a.dart' as a;
import 'package:merge_block_puzzle/l10n/strings_b.dart' as b;
import 'package:merge_block_puzzle/l10n/strings_en.dart';
import 'package:merge_block_puzzle/l10n/strings_en2.dart';
import 'package:merge_block_puzzle/main.dart';
import 'package:merge_block_puzzle/services/storage.dart';
import 'package:merge_block_puzzle/ui/screens/achievements_screen.dart';
import 'package:merge_block_puzzle/ui/screens/daily_screen.dart';
import 'package:merge_block_puzzle/ui/screens/game_screen.dart';
import 'package:merge_block_puzzle/ui/screens/modes_screen.dart';
import 'package:merge_block_puzzle/ui/screens/onboarding_screen.dart';
import 'package:merge_block_puzzle/ui/screens/shop_screen.dart';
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
    SharedPreferences.setMockInitialValues({'onboarding': true, 'lang': 'en', 'mech_ice': true, 'mech_bomb': true, 'mech_locked': true, 'mech_wild': true, 'mech_boss': true, 'mech_gravity': true});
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
      final extra = L10n.extraTable(e.key);
      final missing2 = en2.keys.where((k) => !extra.containsKey(k)).toList();
      expect(missing2, isEmpty, reason: '${e.key} is missing v1.2 keys $missing2');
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
    expect(find.text('Language'), findsOneWidget);

    for (final page in ['Contact Us', 'Privacy Policy', 'Remove Ads']) {
      await tester.scrollUntilVisible(find.text(page), 150, scrollable: find.byType(Scrollable).first);
      await settle(tester, 3);
      await tester.tap(find.text(page));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: page);
      await tester.tap(find.byType(BackButtonIcon).last);
      await settle(tester);
    }

    await tester.scrollUntilVisible(find.text('Language'), -150, scrollable: find.byType(Scrollable).first);
    await settle(tester, 3);
    await tester.tap(find.text('Language'));
    await settle(tester);
    await tester.tap(find.text('Español'));
    await settle(tester);
    await tester.tap(find.byType(BackButtonIcon).last);
    await settle(tester);
    expect(find.text('Ajustes'), findsOneWidget);
    expect(find.text('Idioma'), findsOneWidget);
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

  test('every level grants 1 free use of each booster and 1 hint', () async {
    final g = GameController.start(1);
    for (final b in Booster.values) {
      expect(g.boosterCount(b), 1, reason: '$b');
    }
    expect(g.hints, 1);
    // Spend the free Smash; then it asks for a video.
    expect(g.toggleHammer(), isTrue);
    final top = g.board.columns[0].length - 1;
    await g.smash(0, top);
    expect(g.boosterCount(Booster.smash), 0);
    expect(g.toggleHammer(), isFalse, reason: 'out of Smash should offer a video');
    // Each completed video gives exactly +1, repeatedly.
    g.addLevelCharge(Booster.smash);
    expect(g.boosterCount(Booster.smash), 1);
    g.addLevelCharge(Booster.smash);
    expect(g.boosterCount(Booster.smash), 2);
    // Next level starts fresh with 1 free again.
    expect(GameController.start(2).boosterCount(Booster.smash), 1);
  });

  test('hint suggests a merging move and costs one hint', () async {
    final g = GameController.start(1);
    // Hand-made board: col0 top is 3, col1 top is 3 -> moving one onto the other merges.
    g.board.columns
      ..[0].clear()
      ..[1].clear()
      ..[2].clear()
      ..[3].clear()
      ..[4].clear();
    var id = 9000;
    g.board.columns[0].addAll([Tile(id: id++, exp: 1), Tile(id: id++, exp: 3)]);
    g.board.columns[1].addAll([Tile(id: id++, exp: 2), Tile(id: id++, exp: 3)]);
    g.board.columns[2].add(Tile(id: id++, exp: 5));
    expect(g.useHint(), isTrue);
    expect(g.hint, isNotNull);
    expect(g.hints, 0);
    final h = g.hint!;
    expect({h.from, h.to}, {0, 1}, reason: 'should pair the two 8s');
    expect(g.useHint(), isFalse, reason: 'no hints left -> offer a video');
    g.addHints();
    expect(g.hints, 1);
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

  testWidgets('onboarding pages swipe through to home', (tester) async {
    phone(tester);
    await tester.pumpWidget(const MergeBlockApp(home: OnboardingScreen()));
    await settle(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('NEXT'));
      await settle(tester, 8);
    }
    expect(find.text('LET\'S PLAY!'), findsOneWidget);
    await tester.tap(find.text('LET\'S PLAY!'));
    await settle(tester, 10);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(Storage.instance.seenOnboarding, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shop, achievements and modes render', (tester) async {
    phone(tester);
    Storage.instance.coins = 5000;
    Storage.instance.unlockedLevel = 60;
    for (final page in const [ShopScreen(), AchievementsScreen(), ModesScreen()]) {
      await tester.pumpWidget(MergeBlockApp(home: page));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: '$page');
    }
    // Buy and equip a skin.
    await tester.pumpWidget(const MergeBlockApp(home: ShopScreen()));
    await settle(tester);
    await tester.tap(find.text('Neon'));
    await settle(tester, 6);
    await tester.tap(find.text('Buy'));
    await settle(tester, 6);
    expect(Storage.instance.skin, 'neon');
    expect(Storage.instance.coins, 5000 - 600);
    // Themes tab.
    await tester.tap(find.text('Themes'));
    await settle(tester);
    await tester.scrollUntilVisible(find.text('Deep Space'), 150, scrollable: find.byType(Scrollable).last);
    expect(find.text('Deep Space'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final level in const [20, 35, 50, 75, 100, 150]) {
    testWidgets('level $level with its mechanic plays without errors', (tester) async {
      phone(tester);
      await tester.pumpWidget(MergeBlockApp(home: GameScreen(controller: GameController.start(level))));
      await settle(tester, 10);
      final board = tester.getRect(find.byType(BoardView));
      final cell = board.width / 5;
      for (var i = 0; i < 6; i++) {
        await tester.tapAt(Offset(board.left + cell * (i % 5) + cell / 2, board.bottom - 10));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(Offset(board.left + cell * ((i + 1) % 5) + cell / 2, board.bottom - 10));
        await settle(tester, 20);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('time attack and endless run', (tester) async {
    phone(tester);
    final ta = GameController.timeAttack();
    await tester.pumpWidget(MergeBlockApp(home: GameScreen(controller: ta)));
    await settle(tester, 20);
    expect(ta.timeLeft, lessThan(120));
    expect(find.text('TIME ATTACK'), findsOneWidget);
    await tester.pumpWidget(MergeBlockApp(home: GameScreen(key: UniqueKey(), controller: GameController.endless())));
    await settle(tester, 10);
    expect(find.text('ENDLESS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });}
