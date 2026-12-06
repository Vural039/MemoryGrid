import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/tile_element.dart';
import '../systems/game_manager.dart';
import 'glass_card.dart';

/// Block size and tray height for a given number of slots.
class InventoryLayout {
  static const double gap = 6;
  static const List<double> blockSizes = [48, 40, 36];
  static const double _minHeight = 56;

  final double blockSize;
  final double height;

  /// Whether the rows don't all fit, so the tray has to scroll vertically.
  final bool scrolls;

  const InventoryLayout._(this.blockSize, this.height, this.scrolls);

  /// Picks the largest block that fits in two rows. If none does, the smallest
  /// block is used and rows are added, up to [maxRows]. Past that, half of the
  /// next row stays visible to show that there is more.
  factory InventoryLayout.fit({
    required int slotCount,
    required double width,
    required int maxRows,
  }) {
    int rowsFor(double blockSize) {
      final perRow = math.max(1, (width + gap) ~/ (blockSize + gap));
      return (slotCount / perRow).ceil();
    }

    final blockSize = blockSizes.firstWhere(
      (size) => rowsFor(size) <= 2,
      orElse: () => blockSizes.last,
    );
    final rows = rowsFor(blockSize);
    final scrolls = rows > maxRows;
    final height = scrolls
        ? maxRows * (blockSize + gap) + blockSize / 2
        : rows * (blockSize + gap) - gap;

    return InventoryLayout._(blockSize, math.max(_minHeight, height), scrolls);
  }
}

class InventoryPanel extends StatefulWidget {
  final GameManager gameManager;

  const InventoryPanel({
    super.key,
    required this.gameManager,
  });

  @override
  State<InventoryPanel> createState() => _InventoryPanelState();
}

class _InventoryPanelState extends State<InventoryPanel> {
  /// Screens shorter than this get fewer rows so the grid stays large enough.
  static const double _shortScreenHeight = 700;

  /// Space on each side of the blocks, where the scrollbar sits.
  static const double _gutter = 12;

  final ScrollController _scrollController =
      ScrollController(keepScrollOffset: false);

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gameManager = widget.gameManager;
    final isRecall = gameManager.phase == GamePhase.recall;
    final screenHeight = MediaQuery.sizeOf(context).height -
        MediaQuery.viewPaddingOf(context).vertical;

    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 4.0),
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
          LayoutBuilder(
            builder: (context, constraints) {
              final layout = InventoryLayout.fit(
                slotCount: gameManager.inventorySlotCount,
                width: constraints.maxWidth - 2 * _gutter,
                maxRows: screenHeight < _shortScreenHeight ? 2 : 4,
              );

              // Same height in every phase, so the grid doesn't move or resize
              // between memorizing and placing.
              return SizedBox(
                height: layout.height,
                child: Center(
                  child: isRecall
                      ? _buildTray(layout)
                      : const Text(
                          'Desen hazırlanıyor...',
                          style: TextStyle(
                            color: Colors.white24,
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTray(InventoryLayout layout) {
    final items = widget.gameManager.inventorySystem.items;

    return RawScrollbar(
      controller: _scrollController,
      thumbVisibility: layout.scrolls,
      thumbColor: Colors.white38,
      thickness: 4,
      radius: const Radius.circular(2),
      child: ScrollConfiguration(
        // Desktop would otherwise add a second scrollbar.
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: SingleChildScrollView(
          controller: _scrollController,
          // Only clip when scrolling, so the glow around blocks isn't cut off.
          clipBehavior: layout.scrolls ? Clip.hardEdge : Clip.none,
          padding: const EdgeInsets.symmetric(horizontal: _gutter),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: InventoryLayout.gap,
              runSpacing: InventoryLayout.gap,
              children: [
                for (int i = 0; i < items.length; i++)
                  _buildSlot(i, items[i], layout.blockSize),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlot(int index, TileElement? item, double blockSize) {
    if (item == null) {
      return Container(
        key: ValueKey('inventory_slot_$index'),
        width: blockSize,
        height: blockSize,
        decoration: BoxDecoration(
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.03),
            width: 1,
          ),
          borderRadius: BorderRadius.circular(4),
          color: Colors.white.withValues(alpha: 0.01),
        ),
      );
    }

    return Tooltip(
      key: ValueKey('inventory_slot_$index'),
      message: 'Sıraya eklemek için tıkla',
      child: GestureDetector(
        onTap: () => widget.gameManager.queueInventoryItemAtIndex(index),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            width: blockSize,
            height: blockSize,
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
            padding: EdgeInsets.all(blockSize / 6),
            child: Hero(
              tag: 'inv_${item.hashCode}_$index',
              child: item.shape.buildWidget(context, item.color),
            ),
          ),
        ),
      ),
    );
  }
}
