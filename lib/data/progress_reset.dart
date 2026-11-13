import 'package:shared_preferences/shared_preferences.dart';

import '../game/artifacts_state.dart';
import '../game/finale/finale_progress.dart';
import '../game/journal_state.dart';
import '../game/kitchen_store.dart';
import '../game/recipe_store.dart';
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
    KitchenStore.instance.forget();
  } catch (_) {/* best effort */}
}
