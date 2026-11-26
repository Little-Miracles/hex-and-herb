import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import '../game/academy_cards.dart';
import '../game/artifacts_state.dart';
import '../game/finale/finale_progress.dart';
import '../game/journal_state.dart';
import '../game/place_store.dart';
import '../game/visit_store.dart';
import '../game/kitchen_store.dart';
import '../game/recipe_store.dart';
import '../game/rope_hint.dart';
import '../game/spell_progress.dart';
import '../game/storeroom_state.dart';
import '../game/yaga_trip.dart';
import 'academy_prefs.dart';

/// Forgets all saved progress: the Academy flag, collected artifacts, the
/// journal and the score. Language and sound settings are kept.
Future<void> resetSavedProgress() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AcademyPrefs.flagKey);
    await prefs.remove(ArtifactsState.prefsKey);
    await prefs.remove(JournalState.prefsKey);
    await prefs.remove(RecipeStore.prefsKey);
    await prefs.remove(KitchenStore.prefsKey);
    await prefs.remove(FinaleProgress.prefsKey);
    await prefs.remove(AcademyCardsStore.prefsKey);
    await prefs.remove(PlaceStore.prefsKey);
    for (final k in VisitStore.keys) {
      await prefs.remove(k);
    }
    KitchenStore.instance.forget();
  } catch (_) {/* best effort */}
}

/// Play again: forgets the saved progress (every key) and the progress kept
/// in memory, so the next run starts clean. Every step is tried on its own
/// and a failure is swallowed; the caller always goes on to the title screen.
Future<void> resetAll() async {
  Future<void> step(FutureOr<void> Function() run) async {
    try {
      await run();
    } catch (_) {/* best effort */}
  }

  await step(resetSavedProgress);
  await step(JournalState.instance.reset);
  await step(RecipeStore.instance.reset);
  await step(ArtifactsState.instance.reset);
  await step(KitchenStore.instance.reset);
  await step(FinaleProgress.instance.reset);
  await step(AcademyCardsStore.instance.reset);
  await step(StoreroomState.instance.reset);
  await step(PlaceStore.instance.clear);
  await step(VisitStore.instance.reset);
  await step(YagaTrip.instance.reset);
  await step(RopeHintTracker.instance.reset);
  await step(() => SpellProgress.instance.attempts = 0);
}

/// Debug builds only: the "Keep progress" switch of the title screen. ON (the
/// default) erases nothing at start; OFF erases the progress as before.
/// Release builds never read it and never erase.
class DebugKeepProgress {
  DebugKeepProgress._();
  static const String prefsKey = 'debug_keep_progress';

  static Future<bool> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(prefsKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> write(bool keep) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsKey, keep);
    } catch (_) {/* best effort */}
  }
}
