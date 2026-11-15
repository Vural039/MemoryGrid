import 'package:flutter/material.dart';
import 'shapes.dart';

class TileElement {
  final GameShape shape;
  final Color color;

  const TileElement({
    required this.shape,
    required this.color,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TileElement &&
          shape == other.shape &&
          color.toARGB32() == other.color.toARGB32();

  @override
  int get hashCode => shape.hashCode ^ color.toARGB32().hashCode;

  @override
  String toString() => 'TileElement(shape: ${shape.name}, color: $color)';
}
