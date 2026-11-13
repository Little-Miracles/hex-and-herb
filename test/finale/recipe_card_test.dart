import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Requirement 9.2, word for word.
const String kExpectedCard = '''Vodyanoy's Morning Elixir

A home recipe, not a medicine. Test for allergies; ask your doctor if pregnant, on medication or have a health condition.

Room-temperature or warm water (200 ml) · Aloe vera gel, clear inner gel only (1 tbsp / 15 g) · Juice of ½ small lemon (~15 ml) · Fresh ginger, 1 thin slice (~1 g) · Fresh turmeric root, 2–3 cm (~2–3 g) · Thyme, 1 small sprig (3–4 cm) · Marjoram, 2–3 leaves · Rosemary, a tiny piece (1–1.5 cm) · Honey, optional (½ tsp) · Flaxseed oil (1 tbsp / 15 ml)

No boiling — a cold-blended elixir.
0. Prepare the aloe: cut off both spiky side edges, 5–7 mm deep. Then slice away the top and bottom skin. Use only the clear inner gel — never the skin or the yellow layer under it.
1. Rinse the herbs. Put everything except the oil into a drink blender, pour in the water and blend.
2. Let it rest for 10–15 minutes.
3. Blend once more, then strain through a sieve.
4. Turmeric's secret: take a spoon of flaxseed oil first, then drink the elixir. Turmeric loves a little fat.

Tip: keep rosemary and ginger tiny — they quickly take over the taste.''';

void main() {
  test('the stored recipe card equals requirement 9.2 exactly', () {
    final json = jsonDecode(File('assets/data/recipes.json').readAsStringSync())
        as Map<String, dynamic>;
    final recipe = (json['recipes'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((r) => r['id'] == 'vodyanoy_elixir');
    expect(recipe['card'], kExpectedCard);
  });
}
