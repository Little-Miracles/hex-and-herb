import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/yaga_kitchen_config.dart';
import 'journal_state.dart';
import 'recipe_store.dart';
import 'yaga_kitchen.dart';

/// Keeps the one [KitchenGame] of the session, saves it locally and ticks the
/// gathered ingredients in the recipe. Leaving the hut and coming back finds
/// everything where it was.
class KitchenStore {
  KitchenStore._();
  static final KitchenStore instance = KitchenStore._();

  /// Saved kitchen progress (cleared together with the other progress).
  static const String prefsKey = 'yaga_kitchen_progress';
  static const String recipeId = 'vodyanoy_elixir';

  KitchenGame? _game;
  int _ticked = 0;

  /// The game of this session, restored from disk on the first call.
  Future<KitchenGame> open(YagaKitchenConfig cfg,
      {KitchenLedger? ledger, RecipeStore? recipes}) async {
    final existing = _game;
    if (existing != null) return existing;
    final game = KitchenGame(cfg, ledger ?? JournalState.instance);
    final recipeStore = recipes ?? RecipeStore.instance;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw != null) game.restore(jsonDecode(raw));
    } catch (e) {
      debugPrint('[KitchenStore] could not restore: $e');
    }
    _tick(game, recipeStore);
    game.addListener(() {
      _tick(game, recipeStore);
      _save(game);
    });
    _game = game;
    return game;
  }

  void _tick(KitchenGame game, RecipeStore recipes) {
    if (game.gathered.length == _ticked) return;
    _ticked = game.gathered.length;
    for (final item in game.gathered) {
      recipes.setTicked(recipeId, item, true);
    }
  }

  Future<void> _save(KitchenGame game) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, jsonEncode(game.toJson()));
    } catch (_) {/* best effort */}
  }

  /// Forgets the session game (after a progress reset, and in tests).
  void forget() {
    _game = null;
    _ticked = 0;
  }
}
