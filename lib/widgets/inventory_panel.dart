import 'package:flutter/material.dart';
import '../systems/game_manager.dart';
import 'glass_card.dart';

class InventoryPanel extends StatelessWidget {
  final GameManager gameManager;

  const InventoryPanel({
    super.key,
    required this.gameManager,
  });

  @override
  Widget build(BuildContext context) {
    final inventoryItems = gameManager.inventorySystem.items;
    final isRecall = gameManager.phase == GamePhase.recall;

    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
      borderRadius: BorderRadius.circular(20.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Envanter',
            style: TextStyle(
              color: Colors.white38,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          if (!isRecall)
            const SizedBox(
              height: 56,
              child: Center(
                child: Text(
                  'Desen hazırlanıyor...',
                  style: TextStyle(
                    color: Colors.white24,
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            )
          else if (inventoryItems.isEmpty)
            const SizedBox(
              height: 56,
              child: Center(
                child: Text(
                  'Tüm bloklar sırada',
                  style: TextStyle(
                    color: Colors.white24,
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 56,
              child: Center(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(inventoryItems.length, (index) {
                      final item = inventoryItems[index];

                      if (item == null) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6.0),
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.03),
                                width: 1,
                              ),
                              borderRadius: BorderRadius.circular(4),
                              color: Colors.white.withValues(alpha: 0.01),
                            ),
                          ),
                        );
                      }

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6.0),
                        child: Tooltip(
                          message: 'Sıraya eklemek için tıkla',
                          child: GestureDetector(
                            onTap: () => gameManager.queueInventoryItemAtIndex(index),
                            child: MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: Colors.white12,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                  color: Colors.black26,
                                  boxShadow: [
                                    BoxShadow(
                                      color: item.color.withValues(alpha: 0.15),
                                      blurRadius: 6,
                                      spreadRadius: 1,
                                    ),
                                  ],
                                ),
                                padding: const EdgeInsets.all(8.0),
                                child: Hero(
                                  tag: 'inv_${item.hashCode}_$index',
                                  child: item.shape.buildWidget(context, item.color),
                                ),
                              ),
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
