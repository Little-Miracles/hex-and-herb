// resetAll() must not throw when saved progress cannot be reached. This file
// sets up no mock for shared_preferences on purpose: every read and write
// fails with a missing-plugin error.
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/progress_reset.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/recipe_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('resetAll swallows a storage failure and still clears memory', () async {
    final recipes = RecipeStore.instance;
    recipes.setTicked('vodyanoy_elixir', 'honey', true);
    FinaleProgress.instance.advance(FinalePhase.mixed);

    await expectLater(resetAll(), completes);

    expect(recipes.tickedOf('vodyanoy_elixir'), isEmpty);
    expect(FinaleProgress.instance.phase, FinalePhase.none);
  });
}
