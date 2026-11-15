import 'dart:math';
import 'package:flutter/material.dart';
import '../core/shapes.dart';
import '../core/tile_element.dart';
import '../core/tile_model.dart';

class GridSystem {
  final List<TileModel> _tiles = [];
  int _size = 0;

  List<TileModel> get tiles => _tiles;
  int get size => _size;

  /// Generate the grid of tiles.
  /// [size] is the width and height of the grid.
  /// [patternCount] is the number of tiles to populate with correct items.
  /// [activeColors] and [activeShapes] are lists of colors/shapes to choose from randomly.
  void generate(
    int size,
    int patternCount,
    List<Color> activeColors,
    List<GameShape> activeShapes,
  ) {
    _size = size;
    _tiles.clear();

    // 1. Initialize all tiles as empty
    for (int y = 0; y < size; y++) {
      for (int x = 0; x < size; x++) {
        _tiles.add(TileModel(x: x, y: y));
      }
    }

    // 2. Randomly select unique tiles for the pattern
    final random = Random();
    final totalCells = size * size;
    final selectedIndices = <int>{};

    // Prevent infinite loop if patternCount exceeds cell count
    final targetCount = patternCount.clamp(0, totalCells);

    while (selectedIndices.length < targetCount) {
      selectedIndices.add(random.nextInt(totalCells));
    }

    // 3. Populate selected tiles with random shape + color
    for (final index in selectedIndices) {
      final randomShape = activeShapes[random.nextInt(activeShapes.length)];
      final randomColor = activeColors[random.nextInt(activeColors.length)];

      _tiles[index].priorElement = TileElement(
        shape: randomShape,
        color: randomColor,
      );
    }
  }

  /// Returns the tile at the given coordinates.
  TileModel? getTile(int x, int y) {
    if (x < 0 || x >= _size || y < 0 || y >= _size) return null;
    return _tiles[y * _size + x];
  }

  /// Gather all correct elements that must be placed to complete the grid.
  List<TileElement> getCorrectPatternElements() {
    return _tiles
        .where((tile) => tile.priorElement != null)
        .map((tile) => tile.priorElement!)
        .toList();
  }

  /// Check if the level is successfully completed.
  /// The level is completed when all tiles with a non-null priorElement
  /// have been matched by a correct currentElement.
  bool checkCompletion() {
    for (final tile in _tiles) {
      if (tile.priorElement != null) {
        if (tile.currentElement != tile.priorElement) {
          return false;
        }
      }
    }
    return true;
  }

  /// Reveal all pattern tiles (used for the initial memorize phase).
  void revealPattern() {
    for (final tile in _tiles) {
      if (tile.priorElement != null) {
        tile.isRevealed = true;
      }
    }
  }

  /// Hide all pattern tiles (transition from memorize phase to placement phase).
  void hidePattern() {
    for (final tile in _tiles) {
      tile.isRevealed = false;
    }
  }
}
