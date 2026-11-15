import 'package:flutter/material.dart';

abstract class GameShape {
  const GameShape();

  String get name;

  /// Renders the shape visually.
  Widget buildWidget(BuildContext context, Color color);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GameShape && runtimeType == other.runtimeType;

  @override
  int get hashCode => runtimeType.hashCode;
}

class SquareShape extends GameShape {
  const SquareShape();

  @override
  String get name => 'Square';

  @override
  Widget buildWidget(BuildContext context, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.4),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

class CircleShape extends GameShape {
  const CircleShape();

  @override
  String get name => 'Circle';

  @override
  Widget buildWidget(BuildContext context, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.4),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}

class TriangleShape extends GameShape {
  const TriangleShape();

  @override
  String get name => 'Triangle';

  @override
  Widget buildWidget(BuildContext context, Color color) {
    return CustomPaint(
      painter: _TrianglePainter(color: color),
      child: const SizedBox.expand(),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  final Color color;

  const _TrianglePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Draw shadow first
    final shadowPaint = Paint()
      ..color = color.withValues(alpha: 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);

    final path = Path()
      ..moveTo(size.width / 2, size.height * 0.1)
      ..lineTo(size.width * 0.9, size.height * 0.9)
      ..lineTo(size.width * 0.1, size.height * 0.9)
      ..close();

    // Offset shadow slightly down
    canvas.save();
    canvas.translate(0, 3);
    canvas.drawPath(path, shadowPaint);
    canvas.restore();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
