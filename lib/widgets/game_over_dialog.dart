import 'package:flutter/material.dart';
import '../systems/game_manager.dart';
import 'glass_card.dart';

class GameOverDialog extends StatelessWidget {
  final GameManager gameManager;

  const GameOverDialog({
    super.key,
    required this.gameManager,
  });

  @override
  Widget build(BuildContext context) {
    final score = gameManager.pointsSystem.score;
    final best = gameManager.pointsSystem.bestScore;
    final level = gameManager.level;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 32.0, horizontal: 24.0),
          borderRadius: BorderRadius.circular(24.0),
          border: Border.all(
            color: const Color(0xFFFF9EAA).withValues(alpha: 0.3),
            width: 2.0,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon with glowing shadow
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF9EAA).withValues(alpha: 0.3),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.gpp_bad_rounded,
                  color: Color(0xFFFF9EAA),
                  size: 64,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'OYUN BİTTİ',
                style: TextStyle(
                  color: Color(0xFFFF9EAA),
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.0,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tüm canların tükendi. Desenleri daha iyi hatırlamaya çalış!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              // Score breakdown
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatSummary('Skor', '$score', isHighlight: true),
                  _buildStatSummary('En İyi', '$best'),
                  _buildStatSummary('Seviye', '$level'),
                ],
              ),
              const SizedBox(height: 32),
              // Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => gameManager.exitToMainMenu(),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                        padding: const EdgeInsets.symmetric(vertical: 14.0),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                      ),
                      child: const Text(
                        'Ana Menü',
                        style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => gameManager.startGame(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF9EAA),
                        foregroundColor: const Color(0xFF221E2E),
                        padding: const EdgeInsets.symmetric(vertical: 14.0),
                        elevation: 4,
                        shadowColor: const Color(0xFFFF9EAA).withValues(alpha: 0.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.0),
                        ),
                      ),
                      child: const Text(
                        'Tekrar Dene',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatSummary(String label, String value, {bool isHighlight = false}) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white30,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: isHighlight ? const Color(0xFFFF9EAA) : Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
