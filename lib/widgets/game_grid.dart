import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../systems/game_manager.dart';

class GameGrid extends StatelessWidget {
  /// Border of the pattern tiles the player did not find, softer than the red
  /// of a mistake.
  static const Color missedColor = Color(0xFFE0707F);

  /// Same color as the frame of the first block in the queue, because the hint
  /// is about that block.
  static const Color hintColor = Color(0xFFF59E0B);

  final GameManager gameManager;

  const GameGrid({
    super.key,
    required this.gameManager,
  });

  @override
  Widget build(BuildContext context) {
    final size = gameManager.gridSystem.size;
    final tiles = gameManager.gridSystem.tiles;
    final isRecall = gameManager.phase == GamePhase.recall;
    final hasQueueItems = gameManager.queueSystem.isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Calculate grid width and height to fit in available space
        final maxSide = math.min(constraints.maxWidth, constraints.maxHeight);
        final cellSize = (maxSide - (size - 1) * 8) / size;

        return Center(
          child: SizedBox(
            width: maxSide,
            height: maxSide,
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              itemCount: tiles.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: size,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemBuilder: (context, index) {
                final tile = tiles[index];
                final isShaking = gameManager.errorTiles.contains(tile);
                final isError = isShaking || tile == gameManager.fatalTile;
                final isHint = !isError && tile == gameManager.hintTile;
                final showContent = tile.isRevealed;
                // Part of the answer that the player did not find
                final isMissed = gameManager.isShowingAnswer &&
                    showContent &&
                    !tile.isCorrect;

                return ShakeWidget(
                  shake: isShaking,
                  child: Tooltip(
                    message: isRecall && hasQueueItems
                        ? 'Yerleştirmek için tıkla'
                        : 'Önce envanterden blok seç',
                    child: GestureDetector(
                      onTap: () {
                        if (isRecall && hasQueueItems) {
                          gameManager.tapGridTile(tile.x, tile.y);
                        }
                      },
                      child: MouseRegion(
                        cursor: isRecall && hasQueueItems
                            ? SystemMouseCursors.click
                            : SystemMouseCursors.basic,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          decoration: BoxDecoration(
                            color: isError
                                ? const Color(0xFFEF4444).withValues(alpha: 0.2)
                                : isHint
                                ? hintColor.withValues(alpha: 0.25)
                                : (showContent && tile.isCorrect
                                    ? tile.priorElement!.color.withValues(alpha: 0.08)
                                    : Colors.white.withValues(alpha: 0.03)),
                            border: Border.all(
                              color: isError
                                  ? const Color(0xFFEF4444)
                                  : isHint
                                  ? hintColor
                                  : (showContent && tile.isCorrect
                                      ? tile.priorElement!.color.withValues(alpha: 0.6)
                                      : isMissed
                                          ? missedColor
                                          : (isRecall && hasQueueItems
                                              ? Colors.white24 // Cue player that grid is active
                                              : Colors.white.withValues(alpha: 0.08))),
                              width: isError || isHint || isMissed || (showContent && tile.isCorrect)
                                  ? 2.0
                                  : 1.0,
                            ),
                            borderRadius: BorderRadius.circular(4),
                            boxShadow: showContent && tile.isCorrect
                                ? [
                                    BoxShadow(
                                      color: tile.priorElement!.color.withValues(alpha: 0.15),
                                      blurRadius: 8,
                                      spreadRadius: 1,
                                    ),
                                  ]
                                : isHint
                                    ? [
                                        BoxShadow(
                                          color: hintColor.withValues(alpha: 0.5),
                                          blurRadius: 12,
                                          spreadRadius: 1,
                                        ),
                                      ]
                                    : null,
                          ),
                          padding: EdgeInsets.all(cellSize * 0.15),
                          child: Center(
                            child: AnimatedScale(
                              scale: showContent ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOutBack,
                              child: showContent && tile.priorElement != null
                                  ? tile.priorElement!.shape.buildWidget(
                                      context,
                                      tile.priorElement!.color,
                                    )
                                  : const SizedBox.expand(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Custom Shake Animation Widget for showing input errors
class ShakeWidget extends StatefulWidget {
  final Widget child;
  final bool shake;
  final Duration duration;

  const ShakeWidget({
    super.key,
    required this.child,
    required this.shake,
    this.duration = const Duration(milliseconds: 500),
  });

  @override
  State<ShakeWidget> createState() => _ShakeWidgetState();
}

class _ShakeWidgetState extends State<ShakeWidget> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didUpdateWidget(covariant ShakeWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shake && !oldWidget.shake) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double getTranslation(double t) {
    // Decaying sine wave for shaking effect
    if (t == 0.0 || t == 1.0) return 0.0;
    return 10.0 * math.sin(t * 5 * math.pi) * (1.0 - t);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final offset = getTranslation(_controller.value);
        return Transform.translate(
          offset: Offset(offset, 0),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
