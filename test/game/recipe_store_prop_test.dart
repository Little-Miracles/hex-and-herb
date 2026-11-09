// Property tests for RecipeStore (mock shared_preferences).
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/game/recipe_store.dart';

import '../helpers/prop_test.dart';

const _recipe = 'vodyanoy_elixir';
const _ingredients = [
  'aloe_gel',
  'lemon',
  'ginger',
  'turmeric',
  'parsley',
  'mint',
  'honey',
  'water',
  'oil',
];

/// Lets the fire-and-forget saves finish.
Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Set<String> _subset(Gen gen) =>
    {for (final id in _ingredients) if (gen.boolean()) id};

Future<RecipeStore> _fresh() async {
  final store = RecipeStore.forTesting(persist: true);
  await store.load();
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Feature: recipe-and-path-choice, Property 5
  // Validates: Requirements 2.9, 4.3
  propTest('recipe progress survives a restart', (random) async {
    final gen = Gen(random);
    SharedPreferences.setMockInitialValues({});
    final known = gen.boolean();
    final ticked = _subset(gen);

    final first = await _fresh();
    if (known) first.markKnown(_recipe);
    for (final id in ticked) {
      first.setTicked(_recipe, id, true);
    }
    await _settle();

    final second = await _fresh();
    expect(second.isKnown(_recipe), known);
    expect(second.tickedOf(_recipe), ticked);
  });

  // Feature: recipe-and-path-choice, Property 6
  // Validates: Requirements 2.5, 2.8, 4.2
  propTest('replay never loses what the player ticked', (random) {
    final gen = Gen(random);
    final store = RecipeStore.forTesting();
    final ticked = _subset(gen);
    for (final id in ticked) {
      store.setTicked(_recipe, id, true);
    }
    for (var i = 0; i < gen.intInRange(1, 5); i++) {
      store.markKnown(_recipe);
      expect(store.isKnown(_recipe), isTrue);
      expect(store.tickedOf(_recipe), ticked);
    }
  });

  // Feature: recipe-and-path-choice, Property 6
  // Validates: Requirements 2.8
  propTest('ticking and unticking affects only that id', (random) {
    final gen = Gen(random);
    final store = RecipeStore.forTesting();
    final expected = <String>{};
    for (var i = 0; i < gen.intInRange(0, 30); i++) {
      final id = gen.pick(_ingredients);
      final on = gen.boolean();
      store.setTicked(_recipe, id, on);
      on ? expected.add(id) : expected.remove(id);
      expect(store.tickedOf(_recipe), expected);
      expect(store.isTicked(_recipe, id), on);
    }
  });

  propTest('unreadable stored data gives an empty store without error',
      (random) async {
    final gen = Gen(random);
    final garbage = [
      '${gen.string(maxLen: 30)}{',
      '[1, 2, 3]',
      '"text"',
      '42',
      'null',
      '{"known": 5, "ticked": 7}',
    ];
    SharedPreferences.setMockInitialValues({
      RecipeStore.prefsKey: gen.pick(garbage),
    });

    final store = RecipeStore.forTesting(persist: true);
    await store.load();

    expect(store.loaded, isTrue);
    expect(store.isKnown(_recipe), isFalse);
    expect(store.tickedOf(_recipe), isEmpty);
  });
}
