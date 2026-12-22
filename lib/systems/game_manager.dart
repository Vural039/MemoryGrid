import 'dart:async';
import 'package:flutter/material.dart';

import '../core/game_record.dart';
import '../core/tile_element.dart';
import '../core/tile_model.dart';
import 'level_system.dart';
import 'grid_system.dart';
import 'inventory_system.dart';
import 'queue_system.dart';
import 'points_system.dart';
import 'security_system.dart';
import 'score_manager.dart';
import 'game_recorder.dart';

enum GamePhase {
  mainMenu,
  memorize,
  recall,
  levelComplete,
  gameOver,
}

class GameManager extends ChangeNotifier {
  /// Lives the player starts each level with.
  static const int maxLives = 5;

  /// Hints the player gets for a whole game.
  static const int maxHints = 2;

  static const Duration hintDuration = Duration(seconds: 2);

  final LevelSystem levelSystem = LevelSystem();
  final GridSystem gridSystem = GridSystem();
  final InventorySystem inventorySystem = InventorySystem();
  final QueueSystem queueSystem = QueueSystem();
  final PointsSystem pointsSystem = PointsSystem();
  final ComboSystem comboSystem = ComboSystem();
  final GameRecorder recorder;

  GamePhase _phase = GamePhase.mainMenu;
  int _level = 1;
  int _lives = maxLives;
  double _previewProgress = 1.0;
  Timer? _previewTimer;
  Timer? _nextLevelTimer;
  final Set<Timer> _errorTimers = {};

  GameManager({GameRecorder? recorder}) : recorder = recorder ?? GameRecorder() {
    ScoreManager.highScoreNotifier.addListener(_onHighScoreChanged);
  }

  void _onHighScoreChanged() {
    pointsSystem.syncBestScore(ScoreManager.highScoreNotifier.value);
    notifyListeners();
  }

  // Track coordinates of tiles currently flashing red/shaking due to errors
  final Set<TileModel> _errorTiles = {};

  int _hintsLeft = maxHints;
  Timer? _hintTimer;
  bool _isHintActive = false;
  TileModel? _hintTile;
  String? _hintMessage;

  /// Tiles given away by a hint in this level. They never earn points or combo,
  /// whichever block was in the queue when they are filled.
  final Set<TileModel> _hintedTiles = {};

  bool _isShowingAnswer = false;
  TileModel? _fatalTile;

  GamePhase get phase => _phase;

  int get hintsLeft => _hintsLeft;

  /// Whether the hint button reacts. With an empty queue it only explains
  /// itself, see [useHint].
  bool get canUseHint =>
      _phase == GamePhase.recall && _hintsLeft > 0 && !_isHintActive;

  /// The tile glowing as a hint right now.
  TileModel? get hintTile => _hintTile;

  /// Short text shown instead of a tile, for example for a fake block.
  String? get hintMessage => _hintMessage;

  /// Whether the lost level's correct pattern is on screen. The game is already
  /// over and recorded; [closeAnswer] moves on to the summary.
  bool get isShowingAnswer => _isShowingAnswer;

  /// The tile that cost the last life, while the answer is shown.
  TileModel? get fatalTile => _fatalTile;

  int get level => _level;
  int get lives => _lives;
  double get previewProgress => _previewProgress;

  /// Number of tray slots this level needs, known before the tray is filled.
  int get inventorySlotCount =>
      levelSystem.getPatternSize(_level) + levelSystem.getFakeColorCount(_level);

  Set<TileModel> get errorTiles => _errorTiles;

  /// Start a brand new game from Level 1
  void startGame() {
    pointsSystem.resetScore();
    comboSystem.reset();
    _level = 1;
    _hintsLeft = maxHints;
    recorder.start();
    _startLevel();
  }

  /// Start the next level
  void nextLevel() {
    _level++;
    recorder.update(score: pointsSystem.score, level: _level);
    _startLevel();
  }

  /// Initialize and start the current level
  void _startLevel() {
    _cancelPendingTimers();
    _lives = maxLives;
    _phase = GamePhase.memorize;
    _previewProgress = 1.0;
    _errorTiles.clear();
    _clearAnswer();
    _clearHint();
    _hintedTiles.clear();
    queueSystem.clear();
    inventorySystem.clear();

    // Enable screenshot blocking during memorize phase
    SecuritySystem.setSecure(true);

    // 1. Get level configurations
    final gridSize = levelSystem.getGridSize(_level);
    final patternSize = levelSystem.getPatternSize(_level);
    final activeColors = levelSystem.getActiveColors(_level);
    final activeShapes = levelSystem.getActiveShapes(_level);

    // 2. Generate grid pattern
    gridSystem.generate(gridSize, patternSize, activeColors, activeShapes);
    gridSystem.revealPattern(); // Reveal all correct tiles

    notifyListeners();

    // 3. Start preview timer
    _startPreviewCountdown();
  }

  /// Preview timer countdown (60 FPS refresh rate for smooth progress bar)
  void _startPreviewCountdown() {
    _previewTimer?.cancel();
    final duration = levelSystem.getPreviewDuration(_level);
    final startTime = DateTime.now();

    _previewTimer = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      final elapsed = DateTime.now().difference(startTime).inMilliseconds / 1000.0;
      _previewProgress = (1.0 - elapsed / duration).clamp(0.0, 1.0);

      if (_previewProgress <= 0.0) {
        timer.cancel();
        _startRecallPhase();
      }
      notifyListeners();
    });
  }

  /// Switch from memorize phase to active recalling/placing phase
  void _startRecallPhase() {
    _phase = GamePhase.recall;
    gridSystem.hidePattern(); // Hide the answers

    // Disable screenshot blocking during placement phase
    SecuritySystem.setSecure(false);

    // 1. Gather correct elements
    final correctElements = gridSystem.getCorrectPatternElements();

    // 2. Generate fake/distractor elements if appropriate for this level
    final activeColors = levelSystem.getActiveColors(_level);
    final fakeColors = levelSystem.getFakeColors(_level, activeColors);
    final activeShapes = levelSystem.getActiveShapes(_level);

    final fakeElements = <TileElement>[];
    if (fakeColors.isNotEmpty) {
      // Generate some distractor blocks
      final count = levelSystem.getFakeColorCount(_level);
      for (int i = 0; i < count; i++) {
        final color = fakeColors[i % fakeColors.length];
        final shape = activeShapes[i % activeShapes.length];
        fakeElements.add(TileElement(shape: shape, color: color));
      }
    }

    // 3. Populate inventory tray with correct + fake blocks
    inventorySystem.generate(correctElements, fakeElements);

    notifyListeners();
  }

  /// Put an inventory item into the placements queue by its tray index
  void queueInventoryItemAtIndex(int index) {
    if (_phase != GamePhase.recall) return;

    final element = inventorySystem.getItemAt(index);
    if (element != null && inventorySystem.takeItemAtIndex(index)) {
      queueSystem.enqueue(element);
      notifyListeners();
    }
  }

  /// Remove an item from the queue and return it to the inventory tray
  void dequeueItem(TileElement element) {
    if (_phase != GamePhase.recall) return;

    // Find if the item exists in the queue
    final items = queueSystem.items;
    final index = items.indexOf(element);
    if (index != -1) {
      // Re-create queue without that element
      queueSystem.clear();
      for (int i = 0; i < items.length; i++) {
        if (i != index) {
          queueSystem.enqueue(items[i]);
        }
      }
      inventorySystem.returnItem(element);
      notifyListeners();
    }
  }

  /// Handle tapping on a grid tile to place the front-of-queue item
  void tapGridTile(int x, int y) {
    if (_phase != GamePhase.recall) return;
    if (queueSystem.isEmpty) return; // No items in queue to place

    final tile = gridSystem.getTile(x, y);
    if (tile == null) return;

    // If tile is already correctly placed, do nothing
    if (tile.isRevealed && tile.isCorrect) return;

    // Peek the first item in the queue
    final placedElement = queueSystem.items.first;

    // Check correctness against the cell's prior element
    if (tile.priorElement == placedElement) {
      // Dequeue the item as it was placed correctly
      queueSystem.dequeue();

      // CORRECT PLACEMENT
      tile.currentElement = placedElement;
      tile.isRevealed = true;

      if (tile == _hintTile) _clearHint();

      // Update points and combo
      if (!_hintedTiles.contains(tile)) {
        comboSystem.increment();
        pointsSystem.addCorrectPlacement(comboSystem.multiplier);
        recorder.update(score: pointsSystem.score, level: _level);
      }

      // Check if all tiles are placed correctly
      if (gridSystem.checkCompletion()) {
        _phase = GamePhase.levelComplete;
        _clearHint();
        _previewTimer?.cancel();

        // Delay starting the next level to allow level completion animations
        _nextLevelTimer?.cancel();
        _nextLevelTimer = Timer(const Duration(milliseconds: 1500), nextLevel);
      }
    } else {
      // INCORRECT PLACEMENT
      _lives--;
      comboSystem.breakCombo();

      // Trigger shake and red-flash visual feedback on this tile
      _errorTiles.add(tile);
      late final Timer errorTimer;
      errorTimer = Timer(const Duration(milliseconds: 600), () {
        _errorTimers.remove(errorTimer);
        _errorTiles.remove(tile);
        notifyListeners();
      });
      _errorTimers.add(errorTimer);

      // Check for Game Over
      if (_lives <= 0) {
        _phase = GamePhase.gameOver;
        recorder.finish(GameEndReason.died);
        _clearHint();
        _fatalTile = tile;
        _isShowingAnswer = true;
        gridSystem.revealPattern();
      }
    }

    notifyListeners();
  }

  /// Show where the first block of the queue belongs, or that it is a fake.
  /// Costs one hint, unless the queue is empty.
  void useHint() {
    if (!canUseHint) return;

    if (queueSystem.isEmpty) {
      _hintMessage = 'Önce sıraya bir blok ekle!';
    } else {
      final element = queueSystem.items.first;
      final matches = gridSystem.tiles
          .where((tile) => tile.priorElement == element && !tile.isRevealed)
          .toList();

      _hintsLeft--;
      _isHintActive = true;
      _hintMessage = null;
      if (matches.isEmpty) {
        _hintMessage = 'Bu blok desende yok!';
      } else {
        // Prefer a tile that an earlier hint has not given away yet
        final tile = matches.firstWhere(
          (tile) => !_hintedTiles.contains(tile),
          orElse: () => matches.first,
        );
        _hintTile = tile;
        _hintedTiles.add(tile);
      }
    }

    _hintTimer?.cancel();
    _hintTimer = Timer(hintDuration, () {
      _clearHint();
      notifyListeners();
    });
    notifyListeners();
  }

  void _clearHint() {
    _hintTimer?.cancel();
    _isHintActive = false;
    _hintTile = null;
    _hintMessage = null;
  }

  /// Leave the answer and show the game over summary
  void closeAnswer() {
    if (!_isShowingAnswer) return;
    _clearAnswer();
    notifyListeners();
  }

  void _clearAnswer() {
    _isShowingAnswer = false;
    _fatalTile = null;
  }

  /// Cancel every delayed action so none fires after leaving the level
  void _cancelPendingTimers() {
    _previewTimer?.cancel();
    _nextLevelTimer?.cancel();
    _hintTimer?.cancel();
    for (final timer in _errorTimers) {
      timer.cancel();
    }
    _errorTimers.clear();
  }

  /// Restart the level or return to main menu
  void exitToMainMenu() {
    _cancelPendingTimers();
    _errorTiles.clear();
    _clearAnswer();
    _clearHint();
    _phase = GamePhase.mainMenu;
    recorder.finish(GameEndReason.quit);
    SecuritySystem.setSecure(false);
    notifyListeners();
  }

  /// Automatically advance to placement phase if app loses focus/goes inactive (cheat prevention)
  void handleFocusLoss() {
    recorder.pause();
    if (_phase == GamePhase.memorize) {
      _previewTimer?.cancel();
      _startRecallPhase();
    }
  }

  /// Continue timing the game when the app is in the foreground again
  void handleFocusGain() {
    recorder.resume();
  }

  @override
  void dispose() {
    ScoreManager.highScoreNotifier.removeListener(_onHighScoreChanged);
    _cancelPendingTimers();
    super.dispose();
  }
}
