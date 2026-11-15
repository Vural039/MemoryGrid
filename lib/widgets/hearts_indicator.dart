import 'package:flutter/material.dart';

class HeartsIndicator extends StatelessWidget {
  final int lives;
  final int maxLives;

  const HeartsIndicator({
    super.key,
    required this.lives,
    required this.maxLives,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(maxLives, (index) {
        final isActive = index < lives;
        
        return AnimatedScale(
          scale: isActive ? 1.0 : 0.85,
          duration: const Duration(milliseconds: 300),
          curve: Curves.elasticOut,
          child: AnimatedOpacity(
            opacity: isActive ? 1.0 : 0.25,
            duration: const Duration(milliseconds: 300),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: Icon(
                Icons.favorite,
                color: isActive ? const Color(0xFFFF9EAA) : Colors.grey,
                size: 26,
                shadows: isActive
                    ? [
                        Shadow(
                          color: const Color(0xFFFF9EAA).withValues(alpha: 0.8),
                          blurRadius: 10,
                        )
                      ]
                    : null,
              ),
            ),
          ),
        );
      }),
    );
  }
}
