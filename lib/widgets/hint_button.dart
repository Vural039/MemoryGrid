import 'package:flutter/material.dart';

import '../systems/game_manager.dart';
import 'game_grid.dart';

/// Light bulb with the number of hints left in its bottom right corner.
class HintButton extends StatelessWidget {
  final GameManager gameManager;

  const HintButton({super.key, required this.gameManager});

  @override
  Widget build(BuildContext context) {
    final isEnabled = gameManager.canUseHint;

    return AnimatedOpacity(
      opacity: isEnabled ? 1.0 : 0.35,
      duration: const Duration(milliseconds: 200),
      child: IconButton(
        onPressed: isEnabled ? gameManager.useHint : null,
        tooltip: 'İpucu',
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(
              Icons.lightbulb_rounded,
              color: GameGrid.hintColor,
              size: 28,
            ),
            Positioned(
              right: -6,
              bottom: -4,
              child: Container(
                width: 17,
                height: 17,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${gameManager.hintsLeft}',
                  textScaler: TextScaler.noScaling,
                  style: const TextStyle(
                    color: Color(0xFF221E2E),
                    fontSize: 11,
                    height: 1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
