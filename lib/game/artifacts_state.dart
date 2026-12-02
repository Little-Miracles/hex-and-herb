import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One thing the player can carry inside a container (an entry of
/// `assets/data/artifacts.json`).
class ArtifactItem {
  ArtifactItem({
    required this.id,
    required this.label,
    required this.image,
    required this.collected,
    required this.gather,
    this.action,
    this.consumed = false,
  });

  final String id;
  final String label;
  final String image;
  bool collected;

  /// True once the item was used up (for example after brewing). A consumed
  /// item is gone for good.
  bool consumed;

  /// True for the things the Academy asks the player to gather before going
  /// into the forest.
  final bool gather;

  /// Optional action when the card is tapped (for example `spell_text`).
  final String? action;

  bool get carried => collected && !consumed;
}

/// A container the player carries (the satchel, later a basket ...): a
/// picture, a label and its own list of items.
class ArtifactContainer {
  ArtifactContainer({
    required this.id,
    required this.label,
    required this.image,
    required List<ArtifactItem> items,
  }) : items = List.of(items);

  final String id;
  final String label;
  final String image;
  final List<ArtifactItem> items;

  /// The items that are really inside right now.
  List<ArtifactItem> get carried =>
      List.unmodifiable(items.where((i) => i.carried));
}

/// A big single artifact (for example a broom) that is not inside a container.
class BigArtifact {
  BigArtifact({
    required this.id,
    required this.label,
    required this.image,
    required this.collected,
    this.action,
  });

  final String id;
  final String label;
  final String image;
  bool collected;
  final String? action;
}

/// What the player carries. Containers and big artifacts come from the data
/// file; collecting is idempotent (nothing is added twice) and an item only
/// leaves a container when it is consumed.
class ArtifactsState extends ChangeNotifier {
  ArtifactsState();

  /// For tests and tools: one container ("satchel") holding [items].
  ArtifactsState.fromItems(List<ArtifactItem> items, {String gatherLine = ''})
      : _containers = [
          ArtifactContainer(
              id: 'satchel', label: 'Satchel', image: '', items: items),
        ],
        _gatherLine = gatherLine,
        _persist = false,
        _loaded = true;

  /// For tests and tools: build a state from ready containers and artifacts.
  ArtifactsState.fromData(
    List<ArtifactContainer> containers, {
    List<BigArtifact> bigArtifacts = const [],
    String gatherLine = '',
  })  : _containers = List.of(containers),
        _bigArtifacts = List.of(bigArtifacts),
        _gatherLine = gatherLine,
        _persist = false,
        _loaded = true;

  static final ArtifactsState instance = ArtifactsState();

  /// Saved collected / consumed ids (cleared in debug builds on every start).
  static const String prefsKey = 'artifacts_progress';

  List<ArtifactContainer> _containers = [];
  List<BigArtifact> _bigArtifacts = [];
  String _gatherLine = '';
  bool _loaded = false;
  bool _persist = true;

  /// True while the Academy asks the player to gather things (first visit).
  bool gatherMode = false;

  bool get loaded => _loaded;
  List<ArtifactContainer> get containers => List.unmodifiable(_containers);
  List<BigArtifact> get bigArtifacts => List.unmodifiable(_bigArtifacts);
  String get gatherLine => _gatherLine;

  ArtifactContainer? containerById(String id) {
    for (final c in _containers) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Every item of every container.
  List<ArtifactItem> get items =>
      List.unmodifiable([for (final c in _containers) ...c.items]);

  /// Every item that is really carried right now.
  List<ArtifactItem> get carried =>
      List.unmodifiable(items.where((i) => i.carried));

  bool isCollected(String id) {
    for (final i in items) {
      if (i.id == id) return i.collected;
    }
    for (final b in _bigArtifacts) {
      if (b.id == id) return b.collected;
    }
    return false;
  }

  /// All items the Academy asks for are collected.
  bool get allGathered =>
      items.where((i) => i.gather).every((i) => i.collected);

  /// The Academy's Continue button may show only when this is true.
  bool get canContinue => _loaded && allGathered;

  /// Puts the item (or big artifact) in. Returns true only the first time;
  /// a consumed item cannot come back.
  bool collect(String id) {
    for (final item in items) {
      if (item.id == id) {
        if (item.collected) return false;
        item.collected = true;
        _changed();
        return true;
      }
    }
    for (final b in _bigArtifacts) {
      if (b.id == id) {
        if (b.collected) return false;
        b.collected = true;
        _changed();
        return true;
      }
    }
    return false;
  }

  /// Puts a used-up or missing item back (the save repair only, 2 Dec: an
  /// old run had used the elixir up, so a new brew could not collect it).
  /// True when something changed.
  bool restoreItem(String id) {
    for (final item in items) {
      if (item.id == id) {
        if (item.carried) return false;
        item.collected = true;
        item.consumed = false;
        _changed();
        return true;
      }
    }
    return false;
  }

  /// Uses an item up (the only way an item leaves a container). Returns true
  /// only if the item was inside the container.
  bool consume(String containerId, String itemId) {
    final container = containerById(containerId);
    if (container == null) return false;
    for (final item in container.items) {
      if (item.id == itemId) {
        if (!item.carried) return false;
        item.consumed = true;
        _changed();
        return true;
      }
    }
    return false;
  }

  /// Empties a whole container (for example a basket after brewing).
  void consumeAll(String containerId) {
    final container = containerById(containerId);
    if (container == null) return;
    var changed = false;
    for (final item in container.items) {
      if (item.carried) {
        item.consumed = true;
        changed = true;
      }
    }
    if (changed) _changed();
  }

  /// Returning visit: everything the Academy asks for is already collected.
  void collectAllGathered() {
    var changed = false;
    for (final item in items) {
      if (item.gather && !item.collected) {
        item.collected = true;
        changed = true;
      }
    }
    if (changed) _changed();
  }

  void _changed() {
    notifyListeners();
    _save();
  }

  /// Forgets what was collected and consumed (Play again). The saved copy is
  /// removed and the data file is read again; a state built from ready items
  /// (tests) just un-collects them.
  Future<void> reset() async {
    gatherMode = false;
    if (_persist) {
      _containers = [];
      _bigArtifacts = [];
      _loaded = false;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(prefsKey);
      } catch (_) {/* best effort */}
      await load();
    } else {
      for (final item in items) {
        item.collected = false;
        item.consumed = false;
      }
      for (final b in _bigArtifacts) {
        b.collected = false;
      }
    }
    notifyListeners();
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final json = jsonDecode(
              await rootBundle.loadString('assets/data/artifacts.json'))
          as Map<String, dynamic>;
      _gatherLine = json['gather_line'].toString();
      _containers = [
        for (final c in (json['containers'] as List).cast<Map<String, dynamic>>())
          ArtifactContainer(
            id: c['id'].toString(),
            label: c['label'].toString(),
            image: c['image'].toString(),
            items: [
              for (final e in (c['items'] as List).cast<Map<String, dynamic>>())
                ArtifactItem(
                  id: e['id'].toString(),
                  label: e['label'].toString(),
                  image: e['image'].toString(),
                  collected: e['collected'] == true,
                  gather: e['gather'] == true,
                  action: e['action']?.toString(),
                ),
            ],
          ),
      ];
      _bigArtifacts = [
        for (final b
            in ((json['big_artifacts'] as List?) ?? const []).cast<Map<String, dynamic>>())
          BigArtifact(
            id: b['id'].toString(),
            label: b['label'].toString(),
            image: b['image'].toString(),
            collected: b['collected'] == true,
            action: b['action']?.toString(),
          ),
      ];
      await _restore();
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('[ArtifactsState] could not load artifacts: $e');
    }
  }

  Future<void> _restore() async {
    if (!_persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null) return;
      final saved = jsonDecode(raw) as Map<String, dynamic>;
      final collected = {for (final s in (saved['collected'] as List)) s.toString()};
      final consumed = {for (final s in (saved['consumed'] as List)) s.toString()};
      for (final item in items) {
        if (collected.contains(item.id)) item.collected = true;
        if (consumed.contains(item.id)) item.consumed = true;
      }
      for (final b in _bigArtifacts) {
        if (collected.contains(b.id)) b.collected = true;
      }
    } catch (_) {/* best effort */}
  }

  Future<void> _save() async {
    if (!_persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        prefsKey,
        jsonEncode({
          'collected': [
            ...items.where((i) => i.collected).map((i) => i.id),
            ..._bigArtifacts.where((b) => b.collected).map((b) => b.id),
          ],
          'consumed': items.where((i) => i.consumed).map((i) => i.id).toList(),
        }),
      );
    } catch (_) {/* best effort */}
  }
}
