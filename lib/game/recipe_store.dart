import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which recipes the player knows and which ingredients are ticked.
/// Saved locally with shared_preferences (best effort).
class RecipeStore extends ChangeNotifier {
  RecipeStore();

  /// For tests: keeps everything in memory unless [persist] is true.
  RecipeStore.forTesting({bool persist = false}) : _persist = persist;

  static final RecipeStore instance = RecipeStore();

  /// Saved recipe progress (cleared together with the other progress).
  static const String prefsKey = 'recipe_progress';

  final Set<String> _known = <String>{};
  final Map<String, Set<String>> _ticked = <String, Set<String>>{};
  bool _persist = true;
  bool _loaded = false;

  bool get loaded => _loaded;

  bool isKnown(String recipeId) => _known.contains(recipeId);

  bool isTicked(String recipeId, String ingredientId) =>
      _ticked[recipeId]?.contains(ingredientId) ?? false;

  Set<String> tickedOf(String recipeId) =>
      Set<String>.unmodifiable(_ticked[recipeId] ?? const <String>{});

  /// Idempotent. Keeps the ticks the player already made.
  void markKnown(String recipeId) {
    if (!_known.add(recipeId)) return;
    _changed();
  }

  void setTicked(String recipeId, String ingredientId, bool ticked) {
    final set = _ticked.putIfAbsent(recipeId, () => <String>{});
    final changed = ticked ? set.add(ingredientId) : set.remove(ingredientId);
    if (!changed) return;
    _changed();
  }

  void _changed() {
    notifyListeners();
    _save();
  }

  /// Forgets every known recipe and tick (Play again) and removes the saved
  /// copy.
  Future<void> reset() async {
    _known.clear();
    _ticked.clear();
    if (_persist) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(prefsKey);
      } catch (_) {/* best effort */}
    }
    _loaded = false;
    await load();
  }

  Future<void> load() async {
    if (_loaded) return;
    if (_persist) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(prefsKey);
        if (raw != null) {
          // Parse everything first; apply only if all of it was readable.
          final saved = jsonDecode(raw) as Map<String, dynamic>;
          final known = <String>{
            for (final k in saved['known'] as List) k.toString(),
          };
          final ticked = <String, Set<String>>{};
          (saved['ticked'] as Map<String, dynamic>).forEach((recipe, ids) {
            ticked[recipe] = <String>{
              for (final i in ids as List) i.toString(),
            };
          });
          _known.addAll(known);
          ticked.forEach((recipe, ids) {
            _ticked.putIfAbsent(recipe, () => <String>{}).addAll(ids);
          });
        }
      } catch (e) {
        debugPrint('[RecipeStore] could not restore: $e');
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    if (!_persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        prefsKey,
        jsonEncode({
          'known': _known.toList()..sort(),
          'ticked': {
            for (final e in _ticked.entries)
              if (e.value.isNotEmpty) e.key: (e.value.toList()..sort()),
          },
        }),
      );
    } catch (_) {/* best effort */}
  }
}
