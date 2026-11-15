import '../core/tile_element.dart';

class InventorySystem {
  final List<TileElement?> _items = [];

  List<TileElement?> get items => List.unmodifiable(_items);

  /// Number of slots in the inventory (including empty ones).
  int get length => _items.length;

  /// Whether the inventory has no active (non-null) items left.
  bool get isEmpty => _items.every((item) => item == null);

  /// Generate inventory items by combining correct tiles and fake distractors, then shuffling.
  void generate(List<TileElement> correctElements, List<TileElement> fakeElements) {
    _items.clear();
    _items.addAll(correctElements);
    _items.addAll(fakeElements);
    _items.shuffle(); // Randomize positioning to test memory
  }

  /// Try to take an item from the inventory. Returns true if successful.
  /// Replaces the item with null to prevent layout shifts.
  bool takeItem(TileElement element) {
    // Find the first matching item in inventory
    final index = _items.indexWhere((item) => item == element);
    if (index != -1) {
      _items[index] = null;
      return true;
    }
    return false;
  }

  /// Try to take an item from the inventory by its tray slot index.
  /// Replaces the item with null to prevent layout shifts.
  bool takeItemAtIndex(int index) {
    if (index >= 0 && index < _items.length && _items[index] != null) {
      _items[index] = null;
      return true;
    }
    return false;
  }

  /// Retrieve the item at a specific slot index.
  TileElement? getItemAt(int index) {
    if (index >= 0 && index < _items.length) {
      return _items[index];
    }
    return null;
  }

  /// Return an item to the inventory (e.g. when dequeued/cancelled).
  /// Places it back in the first empty (null) slot to maintain positions.
  void returnItem(TileElement element) {
    final index = _items.indexOf(null);
    if (index != -1) {
      _items[index] = element;
    } else {
      _items.add(element);
    }
  }

  /// Clear the inventory.
  void clear() {
    _items.clear();
  }
}
