import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:memory_grid/core/tile_model.dart';
import 'package:memory_grid/screens/game_screen.dart';
import 'package:memory_grid/systems/game_manager.dart';
import 'package:memory_grid/systems/score_manager.dart';
import 'package:memory_grid/widgets/game_grid.dart';
import 'package:memory_grid/widgets/game_over_dialog.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    final bytes = File(
      '$flutterRoot/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
    ).readAsBytesSync();
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ScoreManager.init();
  });

  /// Start [level] in the recall phase.
  GameManager startInRecall(int level) {
    final manager = GameManager()..startGame();
    while (manager.level < level) {
      manager.nextLevel();
    }
    manager.handleFocusLoss();
    return manager;
  }

  /// Place one block correctly, then lose every life on an empty tile.
  ({TileModel found, TileModel fatal}) lose(GameManager manager) {
    final found = manager.gridSystem.tiles
        .firstWhere((tile) => tile.priorElement != null);
    manager.queueInventoryItemAtIndex(
        manager.inventorySystem.items.indexOf(found.priorElement));
    manager.tapGridTile(found.x, found.y);

    final fatal = manager.gridSystem.tiles
        .firstWhere((tile) => tile.priorElement == null);
    manager.queueInventoryItemAtIndex(
        manager.inventorySystem.items.indexWhere((item) => item != null));
    while (manager.phase == GamePhase.recall) {
      manager.tapGridTile(fatal.x, fatal.y);
    }
    return (found: found, fatal: fatal);
  }

  testWidgets('Losing reveals the whole pattern until the player continues',
      (tester) async {
    final manager = startInRecall(5);
    expect(manager.isShowingAnswer, false);
    final (:found, :fatal) = lose(manager);

    expect(manager.phase, GamePhase.gameOver);
    expect(manager.isShowingAnswer, true);
    expect(manager.fatalTile, fatal);
    for (final tile in manager.gridSystem.tiles) {
      expect(tile.isRevealed, tile.priorElement != null);
    }
    expect(found.isCorrect, true);

    // Looking at the answer must not allow playing on
    final score = manager.pointsSystem.score;
    final missed = manager.gridSystem.tiles.firstWhere((tile) => !tile.isCorrect);
    manager.tapGridTile(missed.x, missed.y);
    expect(manager.pointsSystem.score, score);
    expect(manager.lives, 0);

    manager.closeAnswer();
    expect(manager.isShowingAnswer, false);
    expect(manager.fatalTile, isNull);
    expect(manager.phase, GamePhase.gameOver);
    manager.dispose();
  });

  testWidgets('Leaving or restarting from the answer clears it', (tester) async {
    final manager = startInRecall(5);
    lose(manager);
    manager.exitToMainMenu();
    expect(manager.isShowingAnswer, false);

    manager.startGame();
    manager.handleFocusLoss();
    lose(manager);
    manager.startGame();
    expect(manager.isShowingAnswer, false);
    expect(manager.fatalTile, isNull);
    manager.dispose();
  });

  for (final (size, level) in [
    (const Size(360, 800), 7),
    (const Size(360, 640), 34),
  ]) {
    testWidgets('Shows the answer, then the summary (level $level, $size)',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
      addTearDown(tester.view.reset);

      final manager = startInRecall(level);
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Roboto'),
        home: ListenableBuilder(
          listenable: manager,
          builder: (context, _) => GameScreen(gameManager: manager),
        ),
      ));
      final gridView = find.descendant(
          of: find.byType(GameGrid), matching: find.byType(GridView));
      final gridBefore = tester.getRect(gridView);

      final (found: _, :fatal) = lose(manager);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('Doğrusu böyleydi!'), findsOneWidget);
      expect(find.byType(GameOverDialog), findsNothing);
      expect(tester.getRect(gridView), gridBefore);

      // Borders: missed tiles are pink, the last mistake stays red
      final borders = tester
          .widgetList<AnimatedContainer>(find.descendant(
              of: find.byType(GameGrid),
              matching: find.byType(AnimatedContainer)))
          .map((box) => ((box.decoration! as BoxDecoration).border! as Border).top.color)
          .toList();
      final tiles = manager.gridSystem.tiles;
      for (int i = 0; i < tiles.length; i++) {
        expect(borders[i] == GameGrid.missedColor, !tiles[i].isCorrect);
        expect(borders[i] == const Color(0xFFEF4444), tiles[i] == fatal);
      }

      await tester.tap(find.text('Devam'));
      await tester.pumpAndSettle();
      expect(find.byType(GameOverDialog), findsOneWidget);
      expect(find.text('Devam'), findsNothing);
      expect(tester.takeException(), isNull);
      manager.dispose();
    });
  }
}
