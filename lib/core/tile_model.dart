import 'tile_element.dart';

class TileModel {
  final int x;
  final int y;

  /// The correct/target element shown during the preview phase.
  TileElement? priorElement;

  /// The element placed by the player.
  TileElement? currentElement;

  /// Whether the tile should display its content (e.g. during preview phase or after correct placement).
  bool isRevealed;

  TileModel({
    required this.x,
    required this.y,
    this.priorElement,
    this.currentElement,
    this.isRevealed = false,
  });

  /// Check if the player's placement is correct.
  bool get isCorrect => priorElement == currentElement;

  @override
  String toString() {
    return 'TileModel(x: $x, y: $y, prior: $priorElement, current: $currentElement, revealed: $isRevealed)';
  }
}
