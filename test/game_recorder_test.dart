import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:memory_grid/core/game_record.dart';
import 'package:memory_grid/main.dart';
import 'package:memory_grid/systems/game_manager.dart';
import 'package:memory_grid/systems/game_recorder.dart';
import 'package:memory_grid/systems/score_manager.dart';

/// A stopwatch that only advances when told to.
class FakeStopwatch extends Fake implements Stopwatch {
  int _elapsed = 0;

  @override
  bool isRunning = false;

  @override
  int get elapsedMilliseconds => _elapsed;

  @override
  void start() => isRunning = true;

  @override
  void stop() => isRunning = false;

  @override
  void reset() => _elapsed = 0;

  void advance(int milliseconds) {
    if (isRunning) _elapsed += milliseconds;
  }
}

GameRecord makeRecord(String id, {GameEndReason? endReason}) => GameRecord(
      id: id,
      score: 120,
      level: 3,
      startedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
      utcOffsetMinutes: 180,
      durationMs: 4500,
      rulesVersion: 1,
      endReason: endReason,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GameRecorder> launch({Stopwatch? stopwatch}) async {
    final recorder = GameRecorder(stopwatch: stopwatch);
    await recorder.init();
    return recorder;
  }

  /// Read storage as the next app launch would.
  Future<GameRecorder> relaunch(GameRecorder previous) async {
    await previous.pendingWrites;
    await (await SharedPreferences.getInstance()).reload();
    return launch();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ScoreManager.init();
  });

  group('GameRecord', () {
    test('Survives encoding and decoding', () {
      final source = makeRecord('a', endReason: GameEndReason.died).encode();
      final record = GameRecord.tryDecode(source)!;
      expect(record.encode(), source);
      expect(record.startedAt.isUtc, true);
      expect(record.endReason, GameEndReason.died);
    });

    test('Invalid data decodes to null', () {
      expect(GameRecord.tryDecode('not json'), isNull);
      expect(GameRecord.tryDecode('[]'), isNull);
      expect(GameRecord.tryDecode('{"id": "a"}'), isNull);
    });
  });

  group('GameRecorder storage', () {
    test('A finished game is stored once and not reopened', () async {
      final recorder = await launch();
      recorder.start();
      recorder.update(score: 50, level: 2);
      recorder.finish(GameEndReason.died);
      recorder.finish(GameEndReason.quit);

      final next = await relaunch(recorder);
      expect(next.finishedGames, hasLength(1));
      expect(next.finishedGames.single.score, 50);
      expect(next.finishedGames.single.level, 2);
      expect(next.finishedGames.single.endReason, GameEndReason.died);
    });

    test('A game closed between the two writes is not duplicated', () async {
      SharedPreferences.setMockInitialValues({
        GameRecorder.activeGameKey: makeRecord('a').encode(),
        GameRecorder.finishedGamesKey: [
          makeRecord('a', endReason: GameEndReason.died).encode(),
        ],
      });
      final recorder = await launch();
      expect(recorder.finishedGames.single.endReason, GameEndReason.died);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(GameRecorder.activeGameKey), false);
    });

    test('Corrupt records are skipped', () async {
      SharedPreferences.setMockInitialValues({
        GameRecorder.activeGameKey: 'broken',
        GameRecorder.finishedGamesKey: [
          'broken',
          makeRecord('a', endReason: GameEndReason.quit).encode(),
        ],
      });
      final recorder = await launch();
      expect(recorder.finishedGames.map((game) => game.id), ['a']);
    });

    test('Values of the wrong type are ignored', () async {
      SharedPreferences.setMockInitialValues({
        GameRecorder.activeGameKey: 1,
        GameRecorder.finishedGamesKey: 'broken',
      });
      final recorder = await launch();
      expect(recorder.finishedGames, isEmpty);
    });

    test('The oldest game is dropped at the limit', () async {
      SharedPreferences.setMockInitialValues({
        GameRecorder.finishedGamesKey: [
          for (int i = 0; i < GameRecorder.maxFinishedGames; i++)
            makeRecord('$i', endReason: GameEndReason.quit).encode(),
        ],
      });
      final recorder = await launch();
      recorder.start();
      final id = recorder.activeGame!.id;
      recorder.finish(GameEndReason.died);

      final next = await relaunch(recorder);
      expect(next.finishedGames, hasLength(GameRecorder.maxFinishedGames));
      expect(next.finishedGames.first.id, '1');
      expect(next.finishedGames.last.id, id);
    });

    test('Background time is not counted', () async {
      final stopwatch = FakeStopwatch();
      final recorder = await launch(stopwatch: stopwatch);
      recorder.start();
      stopwatch.advance(1000);
      recorder.pause();
      stopwatch.advance(60000);
      recorder.resume();
      stopwatch.advance(500);
      recorder.finish(GameEndReason.quit);
      expect(recorder.finishedGames.single.durationMs, 1500);

      // Returning to the app on the menu must not start the timer
      recorder.resume();
      expect(stopwatch.isRunning, false);
    });
  });

  group('GameManager recording', () {
    void placeCorrectTile(GameManager manager) {
      final tile = manager.gridSystem.tiles.firstWhere(
          (tile) => tile.priorElement != null && !tile.isRevealed);
      manager.queueInventoryItemAtIndex(
          manager.inventorySystem.items.indexOf(tile.priorElement));
      manager.tapGridTile(tile.x, tile.y);
    }

    void loseAllLives(GameManager manager) {
      final emptyTile = manager.gridSystem.tiles
          .firstWhere((tile) => tile.priorElement == null);
      manager.queueInventoryItemAtIndex(
          manager.inventorySystem.items.indexWhere((item) => item != null));
      while (manager.phase == GamePhase.recall) {
        manager.tapGridTile(emptyTile.x, emptyTile.y);
      }
    }

    /// Start a game and skip straight to the recall phase.
    void startInRecall(GameManager manager) {
      manager.startGame();
      manager.handleFocusLoss();
      manager.handleFocusGain();
    }

    test('Losing all lives, then leaving, records one death', () async {
      final manager = GameManager(recorder: await launch());
      startInRecall(manager);
      placeCorrectTile(manager);
      loseAllLives(manager);
      expect(manager.phase, GamePhase.gameOver);
      manager.exitToMainMenu();

      final game = manager.recorder.finishedGames.single;
      expect(game.endReason, GameEndReason.died);
      expect(game.score, 12);
      manager.dispose();
    });

    test('Leaving mid-game records a quit', () async {
      final manager = GameManager(recorder: await launch());
      startInRecall(manager);
      manager.exitToMainMenu();
      expect(manager.recorder.finishedGames.single.endReason, GameEndReason.quit);
      manager.dispose();
    });

    test('Playing again after a death records separate games', () async {
      final manager = GameManager(recorder: await launch());
      startInRecall(manager);
      loseAllLives(manager);
      startInRecall(manager);
      manager.exitToMainMenu();

      final games = manager.recorder.finishedGames;
      expect(games.map((game) => game.endReason),
          [GameEndReason.died, GameEndReason.quit]);
      expect(games.map((game) => game.id).toSet(), hasLength(2));
      manager.dispose();
    });

    test('Closing the app mid-level keeps the score that set the high score',
        () async {
      final manager = GameManager(recorder: await launch());
      startInRecall(manager);
      manager.nextLevel();
      manager.handleFocusLoss();
      placeCorrectTile(manager);
      expect(manager.phase, GamePhase.recall);
      manager.dispose();

      final next = await relaunch(manager.recorder);
      final game = next.finishedGames.single;
      expect(game.endReason, GameEndReason.abandoned);
      expect(game.level, 2);
      expect(game.score, 12);
      expect(game.score, ScoreManager.getHighScore());
    });

    testWidgets('The app pauses and resumes timing with its lifecycle',
        (tester) async {
      final stopwatch = FakeStopwatch();
      final recorder = GameRecorder(stopwatch: stopwatch);
      await tester.pumpWidget(MemoryGridApp(recorder: recorder));
      recorder.start();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      expect(stopwatch.isRunning, false);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(stopwatch.isRunning, true);
    });
  });
}
