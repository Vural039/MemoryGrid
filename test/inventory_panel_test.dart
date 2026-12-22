import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:memory_grid/screens/game_screen.dart';
import 'package:memory_grid/systems/game_manager.dart';
import 'package:memory_grid/systems/score_manager.dart';
import 'package:memory_grid/widgets/game_grid.dart';
import 'package:memory_grid/widgets/inventory_panel.dart';

void main() {
  const tallPhone = Size(360, 800);
  const shortPhone = Size(360, 640);

  // The default test font is about twice as wide as Roboto, which wraps labels
  // that fit on one line on a real phone.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    final bytes = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    ).readAsBytesSync();
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'high_score_v2': 0});
    await ScoreManager.init();
  });

  /// Show the game screen in the memorize phase of [level].
  Future<GameManager> pumpLevel(WidgetTester tester, Size size, int level) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.reset);

    final gameManager = GameManager()..startGame();
    while (gameManager.level < level) {
      gameManager.nextLevel();
    }
    await tester.pumpWidget(MaterialApp(
      home: ListenableBuilder(
        listenable: gameManager,
        builder: (context, _) => GameScreen(gameManager: gameManager),
      ),
    ));
    return gameManager;
  }

  final scrollView = find.descendant(
    of: find.byType(InventoryPanel),
    matching: find.byType(SingleChildScrollView),
  );
  Finder slot(int index) => find.byKey(ValueKey('inventory_slot_$index'));

  ScrollPosition trayPosition(WidgetTester tester) =>
      tester.widget<SingleChildScrollView>(scrollView).controller!.position;

  test('Slot count known in advance matches the generated inventory', () {
    final gameManager = GameManager()..startGame();
    for (int level = 1; level <= 40; level++) {
      final expected = gameManager.inventorySlotCount;
      gameManager.handleFocusLoss();
      expect(gameManager.inventorySystem.length, expected, reason: 'level $level');
      gameManager.nextLevel();
    }
    gameManager.dispose();
  });

  for (final size in [tallPhone, shortPhone]) {
    final name = '${size.width.toInt()}x${size.height.toInt()}';

    for (final level in [1, 5, 10, 20, 30]) {
      testWidgets('Grid stays put when placing starts ($name, level $level)',
          (tester) async {
        final gameManager = await pumpLevel(tester, size, level);
        final gridView = find.descendant(
          of: find.byType(GameGrid),
          matching: find.byType(GridView),
        );
        final before = tester.getRect(gridView);

        gameManager.handleFocusLoss();
        await tester.pump();

        expect(tester.getRect(gridView), before);
        expect(tester.takeException(), isNull);
        gameManager.dispose();
      });
    }

    testWidgets('All blocks are visible without scrolling up to level 10 ($name)',
        (tester) async {
      for (int level = 1; level <= 10; level++) {
        final gameManager = await pumpLevel(tester, size, level);
        gameManager.handleFocusLoss();
        await tester.pump();

        expect(trayPosition(tester).maxScrollExtent, 0, reason: 'level $level');
        final panel = tester.getRect(find.byType(InventoryPanel));
        for (int i = 0; i < gameManager.inventorySlotCount; i++) {
          final rect = tester.getRect(slot(i));
          expect(panel.expandToInclude(rect), panel, reason: 'level $level, slot $i');
          expect(rect.width, greaterThanOrEqualTo(36));
        }
        await tester.pumpWidget(const SizedBox());
        gameManager.dispose();
      }
    });

    testWidgets('Overflowing rows scroll vertically with a visible scrollbar ($name)',
        (tester) async {
      final gameManager = await pumpLevel(tester, size, 40);
      gameManager.handleFocusLoss();
      await tester.pumpAndSettle();

      final position = trayPosition(tester);
      expect(position.axis, Axis.vertical);
      expect(position.maxScrollExtent, greaterThan(0));
      expect(
        tester.widget<RawScrollbar>(find.byType(RawScrollbar)).thumbVisibility,
        true,
      );

      // The last block can be reached and picked.
      final last = gameManager.inventorySlotCount - 1;
      await tester.drag(scrollView, const Offset(0, -1000));
      await tester.pumpAndSettle();
      await tester.tap(slot(last));
      await tester.pump();
      expect(gameManager.inventorySystem.getItemAt(last), isNull);
      expect(gameManager.queueSystem.length, 1);
      gameManager.dispose();
    });
  }

  for (final size in [tallPhone, shortPhone]) {
    testWidgets('A long queue fits next to a tall inventory ($size)', (tester) async {
      final gameManager = await pumpLevel(tester, size, 20);
      gameManager.handleFocusLoss();
      for (int i = 0; i < 10; i++) {
        gameManager.queueInventoryItemAtIndex(i);
      }
      await tester.pump();

      expect(tester.takeException(), isNull);
      gameManager.dispose();
    });
  }

  testWidgets('Picking a block leaves the other blocks in place', (tester) async {
    final gameManager = await pumpLevel(tester, tallPhone, 10);
    gameManager.handleFocusLoss();
    await tester.pump();
    final count = gameManager.inventorySlotCount;
    final before = [for (int i = 0; i < count; i++) tester.getRect(slot(i))];

    await tester.tap(slot(3));
    await tester.pump();

    expect(gameManager.inventorySystem.getItemAt(3), isNull);
    expect([for (int i = 0; i < count; i++) tester.getRect(slot(i))], before);
    gameManager.dispose();
  });
}
