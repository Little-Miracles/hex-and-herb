import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One thing the player can carry (an entry of `assets/data/satchel_items.json`).
class SatchelItem {
  SatchelItem({
    required this.id,
    required this.label,
    required this.image,
    required this.collected,
    required this.gather,
  });

  final String id;
  final String label;
  final String image;
  bool collected;

  /// True for the things the Academy asks the player to gather before going
  /// into the forest.
  final bool gather;
}

/// What the player carries. Items come from the data file; collecting is
/// idempotent (an item can never be added twice).
class SatchelState extends ChangeNotifier {
  SatchelState();

  /// For tests and tools: build a state from ready items.
  SatchelState.fromItems(List<SatchelItem> items, {String gatherLine = ''})
      : _items = List.of(items),
        _gatherLine = gatherLine,
        _loaded = true;

  static final SatchelState instance = SatchelState();

  List<SatchelItem> _items = [];
  String _satchelImage = '';
  String _gatherLine = '';
  bool _loaded = false;

  /// True while the Academy asks the player to gather things (first visit).
  bool gatherMode = false;

  bool get loaded => _loaded;
  List<SatchelItem> get items => List.unmodifiable(_items);
  String get satchelImage => _satchelImage;
  String get gatherLine => _gatherLine;

  List<SatchelItem> get carried =>
      List.unmodifiable(_items.where((i) => i.collected));

  bool isCollected(String id) => _items.any((i) => i.id == id && i.collected);

  /// All items the Academy asks for are in the satchel.
  bool get allGathered => _items.where((i) => i.gather).every((i) => i.collected);

  /// The Academy's Continue button may show only when this is true.
  bool get canContinue => _loaded && allGathered;

  /// Puts the item in the satchel. Returns true only the first time.
  bool collect(String id) {
    for (final item in _items) {
      if (item.id == id) {
        if (item.collected) return false;
        item.collected = true;
        notifyListeners();
        return true;
      }
    }
    return false;
  }

  /// Returning visit: everything the Academy asks for is already collected.
  void collectAllGathered() {
    var changed = false;
    for (final item in _items) {
      if (item.gather && !item.collected) {
        item.collected = true;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final json = jsonDecode(
              await rootBundle.loadString('assets/data/satchel_items.json'))
          as Map<String, dynamic>;
      _satchelImage = json['satchel_image'].toString();
      _gatherLine = json['gather_line'].toString();
      _items = [
        for (final e in (json['items'] as List).cast<Map<String, dynamic>>())
          SatchelItem(
            id: e['id'].toString(),
            label: e['label'].toString(),
            image: e['image'].toString(),
            collected: e['collected'] == true,
            gather: e['gather'] == true,
          ),
      ];
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('[SatchelState] could not load satchel items: $e');
    }
  }
}
