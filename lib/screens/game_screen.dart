import 'package:flutter/material.dart';
import '../systems/game_manager.dart';
import '../widgets/status_header.dart';
import '../widgets/hearts_indicator.dart';
import '../widgets/hint_button.dart';
import '../widgets/queue_panel.dart';
import '../widgets/game_grid.dart';
import '../widgets/inventory_panel.dart';
import '../widgets/game_over_dialog.dart';

class GameScreen extends StatelessWidget {
  final GameManager gameManager;

  const GameScreen({
    super.key,
    required this.gameManager,
  });

  @override
  Widget build(BuildContext context) {
    final phase = gameManager.phase;
    final isMemorizing = phase == GamePhase.memorize;
    final isLevelComplete = phase == GamePhase.levelComplete;
    final isShowingAnswer = gameManager.isShowingAnswer;
    final hintMessage = gameManager.hintMessage;
    final isGameOver = phase == GamePhase.gameOver && !isShowingAnswer;

    return Scaffold(
      backgroundColor: const Color(0xFF221E2E),
      body: Stack(
        children: [
          // Background glows
          Positioned(
            top: -150,
            right: -150,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: isMemorizing
                        ? const Color(0xFFFFDAC1).withValues(alpha: 0.06)
                        : const Color(0xFFC7CEEA).withValues(alpha: 0.06),
                    blurRadius: 120,
                    spreadRadius: 10,
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Column(
                children: [
                  // Top navigation & actions bar
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: () => gameManager.exitToMainMenu(),
                            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
                            tooltip: 'Ana Menüye Dön',
                          ),
                          HintButton(gameManager: gameManager),
                        ],
                      ),
                      // Centered on the screen, whatever the buttons' sizes
                      HeartsIndicator(lives: gameManager.lives, maxLives: GameManager.maxLives),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Header metrics and progress bar
                  StatusHeader(gameManager: gameManager),
                  const SizedBox(height: 16),

                  // Phase Instruction Title
                  if (isLevelComplete)
                    const SizedBox(height: 16) // Keep vertical spacing but hide text
                  else
                    Text(
                      hintMessage ??
                          (isShowingAnswer
                          ? 'Doğrusu böyleydi!'
                          : isMemorizing
                              ? 'Desenleri aklında tut!'
                              : 'Blokları seç ve hücrelere yerleştir!'),
                      style: TextStyle(
                        color: hintMessage != null
                            ? GameGrid.hintColor
                            : isMemorizing
                                ? const Color(0xFFFFDAC1)
                                : Colors.white70,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        shadows: isMemorizing
                            ? [
                                Shadow(
                                  color: const Color(0xFFFFDAC1).withValues(alpha: 0.5),
                                  blurRadius: 8,
                                )
                              ]
                            : null,
                      ),
                    ),
                  const SizedBox(height: 16),

                  // Middle Area: Left Queue + Center Grid
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Left Queue panel
                        SizedBox(
                          width: 80,
                          child: Align(
                            alignment: Alignment.center,
                            child: QueuePanel(gameManager: gameManager),
                          ),
                        ),
                        const SizedBox(width: 16),

                        // Center Grid panel
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: GameGrid(gameManager: gameManager),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Help instruction text
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0, bottom: 4.0),
                    child: Text(
                      isShowingAnswer
                          ? 'Pembe çerçeveliler bulamadıkların'
                          : 'Blokları seç → sıraya ekle → hücreye tıkla',
                      style: TextStyle(
                        color: isShowingAnswer ? Colors.white70 : Colors.white30,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),

                  // Bottom Inventory panel
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      // Keeps its space, so the grid doesn't move or resize
                      Visibility.maintain(
                        visible: !isShowingAnswer,
                        child: InventoryPanel(gameManager: gameManager),
                      ),
                      if (isShowingAnswer)
                        ElevatedButton(
                          onPressed: gameManager.closeAnswer,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF9EAA),
                            foregroundColor: const Color(0xFF221E2E),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 48.0, vertical: 14.0),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.0),
                            ),
                          ),
                          child: const Text(
                            'Devam',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Level Complete Overlay Screen (Positioned above the grid layout)
          if (isLevelComplete)
            Positioned(
              top: 160,
              left: 0,
              right: 0,
              child: Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.elasticOut,
                  builder: (context, value, child) {
                    final (:message, color: themeColor) =
                        _getComboConfig(gameManager.comboSystem.comboStage);

                    return Transform.scale(
                      scale: value,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            message,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: themeColor,
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 4.0,
                              shadows: [
                                Shadow(
                                  color: Colors.black.withValues(alpha: 0.8),
                                  offset: const Offset(2, 2),
                                  blurRadius: 4,
                                ),
                                Shadow(
                                  color: themeColor.withValues(alpha: 0.6),
                                  blurRadius: 20,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Seviye ${gameManager.level} Tamamlandı • Kombo: x${gameManager.comboSystem.multiplier.toStringAsFixed(2)}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                              shadows: [
                                Shadow(
                                  color: Colors.black.withValues(alpha: 0.8),
                                  offset: const Offset(1.5, 1.5),
                                  blurRadius: 3,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),

          // Game Over Overlay Screen
          if (isGameOver)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.8),
                child: GameOverDialog(gameManager: gameManager),
              ),
            ),
        ],
      ),
    );
  }

  ({String message, Color color}) _getComboConfig(int combo) {
    if (combo <= 0) {
      return (message: 'TEBRİKLER!', color: const Color(0xFFB5EAD7));
    } else if (combo <= 3) {
      return (message: 'HARİKA!', color: const Color(0xFFC7CEEA));
    } else if (combo <= 6) {
      return (message: 'MUHTEŞEM!', color: const Color(0xFFE8D3FF));
    } else {
      return (message: 'KUSURSUZ!', color: const Color(0xFFFFDAC1));
    }
  }
}
