import 'package:flutter/material.dart';
import '../systems/game_manager.dart';
import 'glass_card.dart';

class QueuePanel extends StatelessWidget {
  final GameManager gameManager;

  const QueuePanel({
    super.key,
    required this.gameManager,
  });

  @override
  Widget build(BuildContext context) {
    final queueItems = gameManager.queueSystem.items;

    return GlassCard(
      padding: const EdgeInsets.all(12.0),
      borderRadius: BorderRadius.circular(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Sıra',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 12),
          if (queueItems.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24.0, horizontal: 8.0),
              child: Text(
                'Boş',
                style: TextStyle(
                  color: Colors.white24,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            )
          else
            // Shrink and scroll when a tall inventory leaves less room.
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: SingleChildScrollView(
                  child: Column(
                    children: List.generate(queueItems.length, (index) {
                      final item = queueItems[index];

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6.0),
                        child: Tooltip(
                          message: 'Tıkla ve Sıradan Kaldır',
                          child: GestureDetector(
                            onTap: () => gameManager.dequeueItem(item),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Visual Block Container
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: index == 0
                                          ? const Color(0xFFF59E0B) // Highlight the next block in queue
                                          : Colors.white24,
                                      width: index == 0 ? 2 : 1,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                    color: Colors.black26,
                                  ),
                                  padding: const EdgeInsets.all(6.0),
                                  child: item.shape.buildWidget(context, item.color),
                                ),
                                // Badge showing placement order
                                if (index == 0)
                                  Positioned(
                                    top: -2,
                                    right: -2,
                                    child: Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFF59E0B),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 10,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
