import 'package:flutter/material.dart';
import '../core/shapes.dart';

class LevelSystem {
  /// Predefined colors for the game (retro pastel palette).
  static const List<Color> gameColors = [
    Color(0xFFFF9EAA), // Retro Pastel Pink
    Color(0xFFFFDAC1), // Retro Peach
    Color.fromARGB(255, 143, 157, 215), // Retro Periwinkle Blue
    Color(0xFFB5EAD7), // Retro Mint Green
    Color(0xFFE8D3FF), // Retro Lavender Purple
    Color(0xFFFFE57F), // Retro Soft Yellow
    Color(0xFFFFC6FF), // Retro Soft Pink
    Color(0xFFD4E09B), // Retro Sage Green
  ];
 
  /// Get the grid size (width/height) for a given level.
  /// - Grid starts at 2x2 and stays for 3 levels.
  /// - At level 4 (after level 3), it becomes 3x3.
  /// - Scales sequentially by +1 up to level 7 (Level 5: 4x4, Level 6: 5x5, Level 7: 6x6).
  /// - Starting at Level 8, grid size increases by +1 on Fibonacci levels (8, 13, 21, 34) up to a 10x10 cap.
  int getGridSize(int level) {
    if (level <= 3) return 2;
    if (level == 4) return 3;
    if (level == 5) return 4;
    if (level == 6) return 5;
    if (level == 7) return 6;

    final fibs = [8, 13, 21, 34];
    int size = 6;
    for (final fib in fibs) {
      if (level >= fib) {
        size += 1;
      }
    }
    return size > 10 ? 10 : size;
  }

  /// Get the number of colored tiles in the pattern.
  int getPatternSize(int level) {
    final gridSize = getGridSize(level);
    final totalCells = gridSize * gridSize;

    // Pattern size scales with level but is capped at half of total cells to remain playable.
    int count = level + 1;
    final maxCount = totalCells ~/ 2;
    if (count > maxCount) {
      count = maxCount;
    }
    return count < 2 ? 2 : count;
  }

  /// Get the active colors for the level's correct pattern.
  List<Color> getActiveColors(int level) {
    // Starts with 3 colors. Adds 1 color every 3 levels, capped at 6.
    int count = 3 + (level - 1) ~/ 3;
    if (count > 6) count = 6;
    if (count > gameColors.length) count = gameColors.length;

    return gameColors.sublist(0, count);
  }

  /// Get the list of active shapes for the level.
  /// - Only Square up to level 10.
  /// - Circle unlocks at level 11.
  /// - Triangle unlocks at level 14.
  List<GameShape> getActiveShapes(int level) {
    final list = <GameShape>[const SquareShape()];
    if (level >= 11) {
      list.add(const CircleShape());
    }
    if (level >= 14) {
      list.add(const TriangleShape());
    }
    return list;
  }

  /// Get number of fake colors (distractors) to include in the inventory.
  /// Starts after Level 5 (at Level 6 or more, fake colors are introduced).
  int getFakeColorCount(int level) {
    if (level < 6) return 0;
    if (level < 10) return 1;
    return 2;
  }

  /// Get colors to be used as fakes/distractors.
  List<Color> getFakeColors(int level, List<Color> activeColors) {
    final count = getFakeColorCount(level);
    if (count == 0) return [];

    final fakes = <Color>[];
    for (final color in gameColors) {
      if (!activeColors.contains(color)) {
        fakes.add(color);
        if (fakes.length == count) break;
      }
    }
    return fakes;
  }

  /// Preview display duration in seconds.
  /// Scales slightly as grids get larger, giving player enough time to memorize.
  double getPreviewDuration(int level) {
    final gridSize = getGridSize(level);
    if (gridSize <= 3) return 3.0;
    if (gridSize <= 5) return 4.0;
    return 5.0;
  }
}
