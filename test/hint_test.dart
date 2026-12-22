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
import 'package:memory_grid/widgets/hint_button.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    for (final (family, file) in [
      ('Roboto', 'Roboto-Regular.ttf'),
      ('MaterialIcons', 'MaterialIcons-Regular.otf'),
    ]) {
      final bytes = File(
        '$flutterRoot/bin/cache/artifacts/material_fonts/$file',
      ).readAsBytesSync();
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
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

  /// Pattern tiles that are still to be filled.
  List<TileModel> openTiles(GameManager manager) => manager.gridSystem.tiles
      .where((tile) => tile.priorElement != null && !tile.isRevealed)
      .toList();

  /// Queue the block that belongs on [tile].
  void queueFor(GameManager manager, TileModel tile) => manager.queueInventoryItemAtIndex(
      manager.inventorySystem.items.indexOf(tile.priorElement));

  void place(GameManager manager, TileModel tile) {
    queueFor(manager, tile);
    manager.tapGridTile(tile.x, tile.y);
  }

  /// Queue a block that is not part of the pattern.
  void queueFake(GameManager manager) {
    final pattern = manager.gridSystem.getCorrectPatternElements();
    manager.queueInventoryItemAtIndex(manager.inventorySystem.items
        .indexWhere((item) => item != null && !pattern.contains(item)));
  }

  testWidgets('A hint shows the place of the first block for a short time',
      (tester) async {
    final manager = startInRecall(5);
    expect(manager.hintsLeft, 2);
    queueFor(manager, openTiles(manager).last);
    final element = manager.queueSystem.items.first;

    manager.useHint();
    expect(manager.hintTile!.priorElement, element);
    expect(manager.hintTile!.isRevealed, false);
    expect(manager.hintsLeft, 1);
    expect(manager.queueSystem.length, 1);

    // A second tap while it glows must not cost anything
    expect(manager.canUseHint, false);
    manager.useHint();
    expect(manager.hintsLeft, 1);

    await tester.pump(GameManager.hintDuration);
    expect(manager.hintTile, isNull);
    expect(manager.canUseHint, true);
    manager.dispose();
  });

  testWidgets('A hinted tile gives no points and leaves the combo alone',
      (tester) async {
    final manager = startInRecall(5);
    place(manager, openTiles(manager).first);
    final score = manager.pointsSystem.score;
    expect(manager.comboSystem.comboStage, 1);

    queueFor(manager, openTiles(manager).first);
    manager.useHint();
    final hinted = manager.hintTile!;
    // Waiting, or queueing the block again, does not bring the points back
    await tester.pump(GameManager.hintDuration);
    manager.dequeueItem(manager.queueSystem.items.first);
    place(manager, hinted);

    expect(hinted.isRevealed, true);
    expect(manager.pointsSystem.score, score);
    expect(manager.comboSystem.comboStage, 1);

    // The next tile counts as usual
    place(manager, openTiles(manager).first);
    expect(manager.pointsSystem.score, score + 14);
    expect(manager.comboSystem.comboStage, 2);
    manager.dispose();
  });

  testWidgets('A wrong tap after a hint still costs a life', (tester) async {
    final manager = startInRecall(5);
    queueFor(manager, openTiles(manager).first);
    manager.useHint();
    final empty = manager.gridSystem.tiles
        .firstWhere((tile) => tile.priorElement == null);
    manager.tapGridTile(empty.x, empty.y);
    expect(manager.lives, GameManager.maxLives - 1);
    manager.dispose();
  });

  testWidgets('A hint exposes a fake block', (tester) async {
    final manager = startInRecall(6);
    queueFake(manager);
    manager.useHint();
    expect(manager.hintTile, isNull);
    expect(manager.hintMessage, 'Bu blok desende yok!');
    expect(manager.hintsLeft, 1);
    expect(manager.canUseHint, false);
    await tester.pump(GameManager.hintDuration);
    expect(manager.hintMessage, isNull);
    manager.dispose();
  });

  testWidgets('With an empty queue the hint is not spent', (tester) async {
    final manager = startInRecall(5);
    manager.useHint();
    expect(manager.hintMessage, 'Önce sıraya bir blok ekle!');
    expect(manager.hintsLeft, 2);

    // Works at once after adding a block, and stays for its full time
    await tester.pump(const Duration(seconds: 1));
    queueFor(manager, openTiles(manager).first);
    manager.useHint();
    expect(manager.hintMessage, isNull);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(manager.hintTile, isNotNull);
    manager.dispose();
  });

  testWidgets('Two hints per game: kept between levels, renewed by a new game',
      (tester) async {
    final manager = startInRecall(1);
    queueFor(manager, openTiles(manager).first);
    manager.useHint();

    // Finishing a level with a hinted tile works
    manager.tapGridTile(manager.hintTile!.x, manager.hintTile!.y);
    while (manager.phase == GamePhase.recall) {
      place(manager, openTiles(manager).first);
    }
    expect(manager.phase, GamePhase.levelComplete);
    expect(manager.canUseHint, false);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(manager.level, 2);
    expect(manager.phase, GamePhase.memorize);
    expect(manager.canUseHint, false);

    manager.handleFocusLoss();
    expect(manager.hintsLeft, 1);
    queueFor(manager, openTiles(manager).first);
    manager.useHint();
    await tester.pump(GameManager.hintDuration);
    expect(manager.hintsLeft, 0);
    manager.useHint();
    expect(manager.hintTile, isNull);
    expect(manager.hintsLeft, 0);

    manager.startGame();
    expect(manager.hintsLeft, 2);
    manager.dispose();
  });

  testWidgets('Losing or leaving during a hint clears it', (tester) async {
    final manager = startInRecall(5);
    queueFor(manager, openTiles(manager).first);
    manager.useHint();
    final empty = manager.gridSystem.tiles
        .firstWhere((tile) => tile.priorElement == null);
    while (manager.phase == GamePhase.recall) {
      manager.tapGridTile(empty.x, empty.y);
    }
    expect(manager.isShowingAnswer, true);
    expect(manager.hintTile, isNull);

    manager.startGame();
    manager.handleFocusLoss();
    queueFor(manager, openTiles(manager).first);
    manager.useHint();
    manager.exitToMainMenu();
    expect(manager.hintTile, isNull);
    manager.dispose();
  });

  for (final width in [320.0, 360.0, 412.0]) {
    testWidgets('Hearts are centered and the hint button works (width $width)',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
      addTearDown(tester.view.reset);

      final manager = startInRecall(7);
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(brightness: Brightness.dark, fontFamily: 'Roboto'),
        home: ListenableBuilder(
          listenable: manager,
          builder: (context, _) => GameScreen(gameManager: manager),
        ),
      ));

      final hearts = find.byIcon(Icons.favorite);
      final button = find.byType(HintButton);
      expect(tester.getCenter(hearts.at(2)).dx, closeTo(width / 2, 0.01));
      expect(tester.getRect(hearts.last).right,
          lessThan(tester.getRect(button).left));
      expect(find.descendant(of: button, matching: find.text('2')), findsOneWidget);

      final gridView = find.descendant(
          of: find.byType(GameGrid), matching: find.byType(GridView));
      queueFor(manager, openTiles(manager).first);
      await tester.pump();
      final gridBefore = tester.getRect(gridView);
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.descendant(of: button, matching: find.text('1')), findsOneWidget);
      final boxes = tester
          .widgetList<AnimatedContainer>(find.descendant(
              of: find.byType(GameGrid), matching: find.byType(AnimatedContainer)))
          .toList();
      for (int i = 0; i < boxes.length; i++) {
        final border = (boxes[i].decoration! as BoxDecoration).border! as Border;
        expect(border.top.color == GameGrid.hintColor,
            manager.gridSystem.tiles[i] == manager.hintTile);
      }

      await tester.pump(GameManager.hintDuration);
      manager.dequeueItem(manager.queueSystem.items.first);
      queueFake(manager);
      await tester.pump();
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Bu blok desende yok!'), findsOneWidget);
      expect(tester.getRect(gridView), gridBefore);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      manager.dispose();
    });
  }
}
