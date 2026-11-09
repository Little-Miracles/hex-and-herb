import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/dialogue_service.dart';

import '../helpers/prop_test.dart';

void main() {
  final service = DialogueService.instance;

  tearDown(service.resetForTesting);

  String randomKey(Gen g) => 'crossroads.${g.word()}_${g.word()}';

  // Fallbacks never contain the key prefix, as the property requires.
  String randomFallback(Gen g) {
    final s = g.sentence();
    return s.contains('crossroads.') ? 'To the ${g.word()}' : s;
  }

  void expectNoKey(String result, String key) {
    expect(result, isNot(key));
    expect(result.contains('crossroads.'), isFalse);
  }

  // Feature: recipe-and-path-choice, Property 8
  // **Validates: Requirements 7.1, 7.2, 7.3, 7.4, 7.6, 9.5**
  propTest('Property 8: a label never shows a key', (random) {
    final g = Gen(random);
    final key = randomKey(g);
    final fallback = randomFallback(g);

    // Cache state: 0 = not loaded, 1 = loaded but empty, 2 = random subset.
    final state = g.intInRange(0, 2);
    final cache = <String, String>{};
    service.resetForTesting();
    if (state == 1) {
      service.setCacheForTesting({});
    } else if (state == 2) {
      final count = g.intInRange(0, 6);
      for (var i = 0; i < count; i++) {
        cache[randomKey(g)] = g.sentence();
      }
      if (g.boolean()) cache[key] = g.sentence();
      service.setCacheForTesting(cache);
    }

    final cached = state == 2 ? cache[key] : null;

    final withFallback = service.get(key, fallback: fallback);
    expect(withFallback, cached ?? fallback);
    expectNoKey(withFallback, key);

    final without = service.get(key);
    expect(without, cached ?? '');
    expectNoKey(without, key);
  }, iterations: 200);

  test('Property 8 example: sign key before load shows the English fallback',
      () {
    service.resetForTesting();
    expect(
      service.get('crossroads.wizard_sign', fallback: 'To the Wizard'),
      'To the Wizard',
    );
    expect(service.get('crossroads.wizard_sign'), '');
  });
}
