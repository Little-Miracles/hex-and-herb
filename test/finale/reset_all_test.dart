// Play again: resetAll() forgets the saved keys and the progress kept in
// memory, and never throws.
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/academy_prefs.dart';
import 'package:hex_and_herb/data/progress_reset.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/kitchen_store.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _keys = [
  AcademyPrefs.flagKey,
  ArtifactsState.prefsKey,
  JournalState.prefsKey,
  RecipeStore.prefsKey,
  KitchenStore.prefsKey,
  FinaleProgress.prefsKey,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('resetAll clears memory and every saved key', () async {
    SharedPreferences.setMockInitialValues({
      for (final k in _keys) k: '{}',
    });
    final journal = JournalState.instance;
    final recipes = RecipeStore.instance;
    final satchel = ArtifactsState.instance;
    final finale = FinaleProgress.instance;
    await journal.reset();
    await recipes.reset();
    await satchel.reset();
    await finale.reset();

    journal.record('reset_probe', text: 'Probe', points: 5);
    recipes.markKnown('vodyanoy_elixir');
    recipes.setTicked('vodyanoy_elixir', 'lemon', true);
    satchel.collect('elixir');
    finale.advance(FinalePhase.warm);
    expect(journal.score, 5);
    expect(satchel.isCollected('elixir'), isTrue);

    await resetAll();

    expect(journal.score, 0);
    expect(journal.entries, isEmpty);
    expect(recipes.isKnown('vodyanoy_elixir'), isFalse);
    expect(recipes.tickedOf('vodyanoy_elixir'), isEmpty);
    expect(satchel.isCollected('elixir'), isFalse);
    expect(satchel.carried.where((i) => i.id == 'elixir'), isEmpty);
    expect(finale.phase, FinalePhase.none);
    final prefs = await SharedPreferences.getInstance();
    for (final k in _keys) {
      expect(prefs.containsKey(k), isFalse, reason: '$k is removed');
    }
  });

  test('resetAll can run twice in a row', () async {
    SharedPreferences.setMockInitialValues({});
    await resetAll();
    await resetAll();
    expect(JournalState.instance.score, 0);
  });
}
