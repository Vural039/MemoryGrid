import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:memory_grid/core/shapes.dart';
import 'package:memory_grid/core/tile_element.dart';
import 'package:memory_grid/systems/level_system.dart';
import 'package:memory_grid/systems/points_system.dart';
import 'package:memory_grid/systems/queue_system.dart';
import 'package:memory_grid/systems/inventory_system.dart';
import 'package:memory_grid/systems/score_manager.dart';
import 'package:memory_grid/systems/game_manager.dart';


void main() {
  group('LevelSystem Tests', () {
    final levelSystem = LevelSystem();

    test('Grid size follows the feedback-tuned progression', () {
      // Levels 1-3: 2x2
      expect(levelSystem.getGridSize(1), 2);
      expect(levelSystem.getGridSize(3), 2);

      // Levels 4-6: 3x3
      expect(levelSystem.getGridSize(4), 3);
      expect(levelSystem.getGridSize(6), 3);

      // Levels 7-8: 4x4
      expect(levelSystem.getGridSize(7), 4);
      expect(levelSystem.getGridSize(8), 4);

      // Levels 9-12: 5x5
      expect(levelSystem.getGridSize(9), 5);
      expect(levelSystem.getGridSize(12), 5);

      // Levels 13-20: 6x6
      expect(levelSystem.getGridSize(13), 6);
      expect(levelSystem.getGridSize(20), 6);

      // Levels 21-33: 7x7
      expect(levelSystem.getGridSize(21), 7);
      expect(levelSystem.getGridSize(33), 7);

      // Level 34 and up: 8x8 (largest)
      expect(levelSystem.getGridSize(34), 8);
      expect(levelSystem.getGridSize(100), 8);
    });

    test('Pattern size does not exceed half of total cell count', () {
      // Grid 2x2 = 4 cells. Pattern size capped at 2.
      expect(levelSystem.getPatternSize(1), 2);
      // Grid 3x3 = 9 cells. For level 4, pattern size is level + 1 = 5, but capped at 9 ~/ 2 = 4.
      expect(levelSystem.getPatternSize(4), 4);
    });

    test('Active colors count increases with levels, capped at 6', () {
      expect(levelSystem.getActiveColors(1).length, 3);
      expect(levelSystem.getActiveColors(4).length, 4);
      expect(levelSystem.getActiveColors(7).length, 5);
      expect(levelSystem.getActiveColors(10).length, 6);
      expect(levelSystem.getActiveColors(20).length, 6);
    });

    test('Active shapes unlock sequentially based on level', () {
      // Level 10: Only square
      final shapesL10 = levelSystem.getActiveShapes(10);
      expect(shapesL10.length, 1);
      expect(shapesL10.first, isA<SquareShape>());

      // Level 11: Square & Circle
      final shapesL11 = levelSystem.getActiveShapes(11);
      expect(shapesL11.length, 2);
      expect(shapesL11.contains(const SquareShape()), true);
      expect(shapesL11.contains(const CircleShape()), true);

      // Level 14: Square, Circle & Triangle
      final shapesL14 = levelSystem.getActiveShapes(14);
      expect(shapesL14.length, 3);
      expect(shapesL14.contains(const SquareShape()), true);
      expect(shapesL14.contains(const CircleShape()), true);
      expect(shapesL14.contains(const TriangleShape()), true);
    });

    test('Fake colors count is zero for level < 6, increases up to 2', () {
      expect(levelSystem.getFakeColorCount(1), 0);
      expect(levelSystem.getFakeColorCount(5), 0);
      expect(levelSystem.getFakeColorCount(6), 1);
      expect(levelSystem.getFakeColorCount(10), 2);
    });
  });

  group('PointsSystem & ComboSystem Tests', () {
    late PointsSystem pointsSystem;
    late ComboSystem comboSystem;

    setUp(() {
      pointsSystem = PointsSystem();
      comboSystem = ComboSystem();
    });

    test('Combo multiplier calculates power of 1.2 correctly', () {
      expect(comboSystem.multiplier, 1.0);

      comboSystem.increment();
      expect(comboSystem.multiplier, closeTo(1.2, 0.001));

      comboSystem.increment();
      expect(comboSystem.multiplier, closeTo(1.44, 0.001));

      comboSystem.increment();
      expect(comboSystem.multiplier, closeTo(1.728, 0.001));
    });

    test('Combo multiplier is capped at 5x', () {
      for (int i = 0; i < 8; i++) {
        comboSystem.increment();
      }
      expect(comboSystem.multiplier, closeTo(4.3, 0.001));

      comboSystem.increment();
      expect(comboSystem.multiplier, 5.0);

      // Stays at the cap even where 1.2^stage overflows to infinity
      for (int i = 0; i < 5000; i++) {
        comboSystem.increment();
      }
      expect(comboSystem.multiplier, 5.0);
      expect(pointsSystem.addCorrectPlacement(comboSystem.multiplier), 50);

      comboSystem.breakCombo();
      expect(comboSystem.multiplier, 1.0);
    });

    test('Combo breaks reset multiplier back to 1.0', () {
      comboSystem.increment();
      comboSystem.increment();
      expect(comboSystem.multiplier, closeTo(1.44, 0.001));

      comboSystem.breakCombo();
      expect(comboSystem.multiplier, 1.0);
    });

    test('Points increase correctly and update best score', () {
      expect(pointsSystem.score, 0);

      // Add points for correct action under combo 1.2
      final addedPoints = pointsSystem.addCorrectPlacement(1.2);
      expect(addedPoints, 12); // 10 * 1.2 rounded = 12
      expect(pointsSystem.score, 12);
      expect(pointsSystem.bestScore, 12);

      // Add points for correct action under combo 1.44
      final addedPoints2 = pointsSystem.addCorrectPlacement(1.44);
      expect(addedPoints2, 14); // 10 * 1.44 rounded = 14
      expect(pointsSystem.score, 26);
      expect(pointsSystem.bestScore, 26);
    });
  });

  group('ScoreManager & High Score Integration Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({'high_score_v2': 0});
      await ScoreManager.init();
    });

    test('ScoreManager retrieves initial mock value', () {
      expect(ScoreManager.getHighScore(), 0);
    });

    test('ScoreManager saves high score correctly if it exceeds current', () async {
      SharedPreferences.setMockInitialValues({'high_score_v2': 50});
      await ScoreManager.init();

      // Save lower score - should not update
      bool success1 = await ScoreManager.saveHighScore(30);
      expect(success1, false);
      expect(ScoreManager.getHighScore(), 50);

      // Save higher score - should update
      bool success2 = await ScoreManager.saveHighScore(70);
      expect(success2, true);
      expect(ScoreManager.getHighScore(), 70);
    });

    test('High scores of older rules versions are kept but not shown', () async {
      SharedPreferences.setMockInitialValues(
          {'high_score': 5000, 'high_score_player': 7000});
      await ScoreManager.init();
      addTearDown(() => ScoreManager.selectPlayer(null));

      expect(ScoreManager.getHighScore(), 0);
      expect(await ScoreManager.saveHighScore(30), true);
      ScoreManager.selectPlayer('player');
      expect(ScoreManager.getHighScore(), 0);
      expect(await ScoreManager.saveHighScore(40), true);
      expect(ScoreManager.getHighScore(), 40);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('high_score'), 5000);
      expect(prefs.getInt('high_score_player'), 7000);
    });

    test('PointsSystem initializes with ScoreManager high score', () async {
      SharedPreferences.setMockInitialValues({'high_score_v2': 250});
      await ScoreManager.init();

      final pointsSystem = PointsSystem();
      expect(pointsSystem.bestScore, 250);
    });

    test('PointsSystem saves new high score on correct placement', () async {
      SharedPreferences.setMockInitialValues({'high_score_v2': 10});
      await ScoreManager.init();

      final pointsSystem = PointsSystem();
      expect(pointsSystem.bestScore, 10);

      // Earn some points to exceed 10. basePointsPerTile is 10.
      // Combo multiplier is 1.2, points added = 12. Total score = 12.
      pointsSystem.addCorrectPlacement(1.2);
      expect(pointsSystem.score, 12);
      expect(pointsSystem.bestScore, 12);
      expect(ScoreManager.getHighScore(), 12);
    });

    test('PointsSystem saves new high score on setBestScore', () async {
      SharedPreferences.setMockInitialValues({'high_score_v2': 100});
      await ScoreManager.init();

      final pointsSystem = PointsSystem();
      expect(pointsSystem.bestScore, 100);

      pointsSystem.setBestScore(150);
      expect(pointsSystem.bestScore, 150);
      expect(ScoreManager.getHighScore(), 150);
    });

    test('ScoreManager.highScoreNotifier notifies listeners and GameManager updates PointsSystem', () async {
      SharedPreferences.setMockInitialValues({'high_score_v2': 50});
      await ScoreManager.init();

      final gameManager = GameManager();
      expect(gameManager.pointsSystem.bestScore, 50);

      // Now we mock a high score save/update
      await ScoreManager.saveHighScore(80);

      // It should notify listeners and update bestScore
      expect(gameManager.pointsSystem.bestScore, 80);

      gameManager.dispose();
    });
  });

  group('GameManager delayed action tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({'high_score_v2': 0});
      await ScoreManager.init();
    });

    /// Start a game and skip straight to the recall phase.
    GameManager startInRecall() {
      final gameManager = GameManager();
      gameManager.startGame();
      gameManager.handleFocusLoss();
      expect(gameManager.phase, GamePhase.recall);
      return gameManager;
    }

    /// Place every pattern tile correctly.
    void solveLevel(GameManager gameManager) {
      final patternTiles = gameManager.gridSystem.tiles
          .where((tile) => tile.priorElement != null)
          .toList();
      for (final tile in patternTiles) {
        final index =
            gameManager.inventorySystem.items.indexOf(tile.priorElement);
        gameManager.queueInventoryItemAtIndex(index);
        gameManager.tapGridTile(tile.x, tile.y);
      }
    }

    testWidgets('Exiting to menu after level completion does not start the next level',
        (tester) async {
      final gameManager = startInRecall();
      solveLevel(gameManager);
      expect(gameManager.phase, GamePhase.levelComplete);

      gameManager.exitToMainMenu();
      await tester.pump(const Duration(seconds: 2));

      expect(gameManager.phase, GamePhase.mainMenu);
      expect(gameManager.level, 1);
      gameManager.dispose();
    });

    testWidgets('Next level still starts when the player stays in the game',
        (tester) async {
      final gameManager = startInRecall();
      solveLevel(gameManager);

      await tester.pump(const Duration(seconds: 2));

      expect(gameManager.phase, GamePhase.memorize);
      expect(gameManager.level, 2);
      gameManager.dispose();
    });

    testWidgets('Disposing with pending timers does not throw', (tester) async {
      final gameManager = startInRecall();
      final emptyTile = gameManager.gridSystem.tiles
          .firstWhere((tile) => tile.priorElement == null);
      gameManager.queueInventoryItemAtIndex(0);
      gameManager.tapGridTile(emptyTile.x, emptyTile.y);
      expect(gameManager.errorTiles, isNotEmpty);

      gameManager.dispose();
      await tester.pump(const Duration(seconds: 2));
    });
  });

  group('QueueSystem Tests', () {
    late QueueSystem queueSystem;
    final elementA = TileElement(shape: const SquareShape(), color: Colors.blue);
    final elementB = TileElement(shape: const CircleShape(), color: Colors.red);

    setUp(() {
      queueSystem = QueueSystem();
    });

    test('Enqueues and dequeues items in FIFO order', () {
      expect(queueSystem.isEmpty, true);

      queueSystem.enqueue(elementA);
      queueSystem.enqueue(elementB);

      expect(queueSystem.length, 2);
      expect(queueSystem.items[0], elementA);
      expect(queueSystem.items[1], elementB);

      final popped1 = queueSystem.dequeue();
      expect(popped1, elementA);
      expect(queueSystem.length, 1);

      final popped2 = queueSystem.dequeue();
      expect(popped2, elementB);
      expect(queueSystem.isEmpty, true);
    });
  });

  group('InventorySystem Tests', () {
    late InventorySystem inventorySystem;
    final elementA = TileElement(shape: const SquareShape(), color: Colors.blue);
    final elementB = TileElement(shape: const CircleShape(), color: Colors.red);

    setUp(() {
      inventorySystem = InventorySystem();
    });

    test('Populates and removes items from inventory tray', () {
      inventorySystem.generate([elementA], [elementB]);
      expect(inventorySystem.length, 2);

      final success = inventorySystem.takeItem(elementA);
      expect(success, true);
      expect(inventorySystem.length, 2); // Length remains 2 to avoid layout shifts
      expect(inventorySystem.items.contains(elementA), false);

      final successFailed = inventorySystem.takeItem(elementA);
      expect(successFailed, false); // Already removed

      inventorySystem.returnItem(elementA);
      expect(inventorySystem.length, 2);
      expect(inventorySystem.items.contains(elementA), true);
    });
  });
}
