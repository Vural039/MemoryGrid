import 'package:flutter/material.dart';
import '../systems/game_manager.dart';
import 'glass_card.dart';

class StatusHeader extends StatelessWidget {
  final GameManager gameManager;

  const StatusHeader({
    super.key,
    required this.gameManager,
  });

  @override
  Widget build(BuildContext context) {
    final score = gameManager.pointsSystem.score;
    final best = gameManager.pointsSystem.bestScore;
    final level = gameManager.level;
    final comboMultiplier = gameManager.comboSystem.multiplier;
    final isMemorizing = gameManager.phase == GamePhase.memorize;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildStatCard('Skor', '$score'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildStatCard('En İyi', '$best'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildStatCard('Seviye', '$level'),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildStatCard(
                'Kombo',
                'x${comboMultiplier.toStringAsFixed(2)}',
                textColor: comboMultiplier > 1.0 ? const Color(0xFFFFDAC1) : Colors.white70,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Timer Progress Bar or Separator line
        Container(
          height: 4,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(2),
          ),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: isMemorizing ? gameManager.previewProgress : 1.0,
            child: AnimatedContainer(
              duration: isMemorizing ? const Duration(milliseconds: 16) : const Duration(milliseconds: 300),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isMemorizing
                      ? [const Color(0xFFFFDAC1), const Color(0xFFFF9EAA)]
                      : [Colors.white24, Colors.white12],
                ),
                borderRadius: BorderRadius.circular(2),
                boxShadow: isMemorizing
                    ? [
                        BoxShadow(
                          color: const Color(0xFFFFDAC1).withValues(alpha: 0.5),
                          blurRadius: 4,
                          spreadRadius: 1,
                        )
                      ]
                    : null,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, {Color? textColor}) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white38,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: textColor ?? Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
