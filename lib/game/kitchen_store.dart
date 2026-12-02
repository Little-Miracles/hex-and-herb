import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/yaga_kitchen_config.dart';
import 'artifacts_state.dart';
import 'hut_steps.dart';
import 'journal_state.dart';
import 'recipe_store.dart';
import 'yaga_kitchen.dart' show KitchenLedger;

/// Keeps the one [HutSteps] of the session, saves it locally and ticks the
/// found herbs in the recipe. Leaving the hut and coming back finds everything
/// where it was.
class KitchenStore {
  KitchenStore._();
  static final KitchenStore instance = KitchenStore._();

  /// Saved kitchen progress (cleared together with the other progress). The
  /// key is the same as before the herb hunt; the old format is migrated.
  static const String prefsKey = 'yaga_kitchen_progress';
  static const String recipeId = 'vodyanoy_elixir';

  /// The satchel item the made base becomes.
  static const String baseItemId = 'herbal_base';

  /// Baba Yaga's locked yarn ball (18 Nov): the Dragon's key opens it.
  static const String yarnItemId = 'yarn_ball';

  /// The Journal task that tells the old gathering was finished.
  static const String baseTaskId = 'yaga_base';

  /// Gift ids whose recipe line has another id.
  static const Map<String, String> _recipeIds = {'aloe': 'aloe_gel'};

  HutSteps? _steps;
  final Set<String> _ticked = <String>{};

  /// The steps of this session, restored from disk on the first call.
  /// [baseTaskDone] tells whether the Journal task is done (only used to
  /// migrate an old save); tests pass it, the app reads the Journal.
  Future<HutSteps> open(YagaKitchenConfig cfg,
      {KitchenLedger? ledger,
      RecipeStore? recipes,
      ArtifactsState? artifacts,
      bool? baseTaskDone}) async {
    final existing = _steps;
    if (existing != null) return existing;
    final steps = HutSteps(cfg.hunt, ledger ?? JournalState.instance);
    final recipeStore = recipes ?? RecipeStore.instance;
    final satchel = artifacts ?? ArtifactsState.instance;
    var needsSave = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        steps.restore(decoded,
            baseTaskDone: baseTaskDone ??
                (JournalState.instance.entry(baseTaskId)?.done ?? false));
        // An old save is written once in the new format.
        needsSave = decoded is Map && decoded['v'] != 2;
      }
    } catch (e) {
      debugPrint('[KitchenStore] could not restore: $e');
    }
    _tick(steps, cfg, recipeStore);
    if (needsSave) await _save(steps);
    // A saved hut that is done has the satchel item too.
    await _collectBase(steps, satchel);
    steps.addListener(() {
      _tick(steps, cfg, recipeStore);
      _save(steps);
      _collectBase(steps, satchel);
    });
    _steps = steps;
    return steps;
  }

  /// The made base goes into the satchel as `herbal_base`. Collecting is
  /// idempotent, and a base that was already used up is not given back.
  Future<void> _collectBase(HutSteps steps, ArtifactsState satchel) async {
    if (steps.step != HutStep.done) return;
    try {
      if (!satchel.loaded) await satchel.load();
      satchel.collect(baseItemId);
      if (steps.yarnGiven) satchel.collect(yarnItemId);
    } catch (e) {
      debugPrint('[KitchenStore] could not collect the base: $e');
    }
  }

  /// Found herbs are ticked in the recipe; ginger, turmeric and aloe once the
  /// apprentice takes them from Baba Yaga's shelf.
  void _tick(HutSteps steps, YagaKitchenConfig cfg, RecipeStore recipes) {
    final items = <String>{...steps.found, ...steps.gifts};
    for (final taken in items) {
      // The gift is the aloe; the recipe line is its gel (2 Dec: the aloe
      // was never ticked in the book).
      final item = _recipeIds[taken] ?? taken;
      if (_ticked.add(item)) recipes.setTicked(recipeId, item, true);
    }
  }

  Future<void> _save(HutSteps steps) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, jsonEncode(steps.toJson()));
    } catch (_) {/* best effort */}
  }

  /// Forgets the session steps (after a progress reset, and in tests).
  void forget() {
    _steps = null;
    _ticked.clear();
  }

  /// Play again: forgets the session steps and removes the saved copy.
  Future<void> reset() async {
    forget();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(prefsKey);
    } catch (_) {/* best effort */}
  }
}
