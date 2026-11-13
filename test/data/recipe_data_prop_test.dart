import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/recipe_data.dart';

import '../helpers/prop_test.dart';

RecipeDef _randomRecipe(Gen g) {
  final groupCount = g.intInRange(1, 4);
  var next = 0;
  return RecipeDef(
    id: g.word(),
    title: g.sentence(),
    separator: g.pick([' · ', ', ', ' / ', ' | ']),
    card: g.boolean() ? '' : g.sentence(),
    groups: [
      for (var i = 0; i < groupCount; i++)
        RecipeGroup(
          source: g.word(),
          heading: g.sentence(maxWords: 3),
          ingredients: [
            for (var j = 0, n = g.intInRange(1, 7); j < n; j++)
              RecipeIngredient(id: 'i${next++}', name: g.word()),
          ],
        ),
    ],
  );
}

void main() {
  // Feature: recipe-and-path-choice, Property 7
  // **Validates: Requirements 1.6, 1.7, 2.2, 2.3, 2.4**
  propTest('Property 7: recipe page lines come from the data', (random) {
    final def = _randomRecipe(Gen(random));
    final lines = recipeLines(def);

    expect(lines.length, 1 + 2 * def.groups.length);
    expect(lines.first, RecipeLine(RecipeLineKind.title, def.title));

    var names = 0;
    for (var i = 0; i < def.groups.length; i++) {
      final g = def.groups[i];
      expect(lines[1 + 2 * i],
          RecipeLine(RecipeLineKind.heading, g.heading));
      final items = lines[2 + 2 * i];
      expect(items.kind, RecipeLineKind.items);
      expect(items.text,
          g.ingredients.map((x) => x.name).join(def.separator));
      names += items.text.split(def.separator).length;
    }
    expect(names, def.allIngredients.length);

    expect(RecipeDef.fromJson(def.toJson()), def);
    expect(
      RecipeDef.fromJson(
          jsonDecode(jsonEncode(def.toJson())) as Map<String, dynamic>),
      def,
    );
  });

  group('real assets/data/recipes.json', () {
    late RecipeDef def;

    setUpAll(() {
      final json = jsonDecode(File('assets/data/recipes.json').readAsStringSync())
          as Map<String, dynamic>;
      final recipes = [
        for (final r in (json['recipes'] as List))
          RecipeDef.fromJson(r as Map<String, dynamic>),
      ];
      def = recipes.firstWhere((r) => r.id == 'vodyanoy_elixir');
    });

    test('title and filled card', () {
      expect(def.title, "Vodyanoy's Morning Elixir");
      expect(def.card, startsWith("Vodyanoy's Morning Elixir\n"));
    });

    test('two groups in order with headings and sources', () {
      expect(def.groups.map((g) => g.source), ['yaga', 'magician']);
      expect(def.groups.map((g) => g.heading),
          ['From Baba Yaga:', 'From the Magician:']);
    });

    test('nine ingredients with unique ids, names in order', () {
      expect(def.allIngredients.length, 9);
      expect(def.allIngredients.map((i) => i.id).toSet().length, 9);
      expect(def.groups[0].ingredients.map((i) => i.name), [
        'aloe gel',
        'ginger',
        'turmeric',
        'thyme',
        'marjoram',
        'rosemary',
      ]);
      expect(def.groups[1].ingredients.map((i) => i.name),
          ['lemon', 'flaxseed oil', 'honey']);
    });

    test('recipe lines are the five lines of the page', () {
      expect(recipeLines(def), [
        const RecipeLine(
            RecipeLineKind.title, "Vodyanoy's Morning Elixir"),
        const RecipeLine(RecipeLineKind.heading, 'From Baba Yaga:'),
        const RecipeLine(RecipeLineKind.items,
            'aloe gel · ginger · turmeric · thyme · marjoram · rosemary'),
        const RecipeLine(RecipeLineKind.heading, 'From the Magician:'),
        const RecipeLine(
            RecipeLineKind.items, 'lemon · flaxseed oil · honey'),
      ]);
    });
  });
}
