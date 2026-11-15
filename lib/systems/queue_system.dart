import 'dart:collection';
import '../core/tile_element.dart';

class QueueSystem {
  final Queue<TileElement> _queue = Queue<TileElement>();

  List<TileElement> get items => _queue.toList();

  bool get isEmpty => _queue.isEmpty;
  bool get isNotEmpty => _queue.isNotEmpty;

  int get length => _queue.length;

  /// Add a block to the end of the queue.
  void enqueue(TileElement element) {
    _queue.addLast(element);
  }

  /// Remove and return the first block in the queue.
  TileElement? dequeue() {
    if (_queue.isEmpty) return null;
    return _queue.removeFirst();
  }

  /// Clear all queued blocks.
  void clear() {
    _queue.clear();
  }
}
