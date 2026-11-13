// Property tests for play-clear texts (pure Dart).
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/goal_line.dart';

import '../helpers/prop_test.dart';

void main() {
  // Feature: play-clear, Property 11: The goal line never loses its text
  // **Validates: Requirements 1.5, 20.4**
  propTest('goal line keeps the latest present text', (random) {
    final gen = Gen(random);
    final resolver = GoalLineResolver();
    String? latest;
    for (var i = 0; i < gen.intInRange(1, 30); i++) {
      String? input;
      switch (gen.intInRange(0, 3)) {
        case 0:
          input = null;
        case 1:
          input = '';
        case 2:
          input = GoalLineResolver.placeholder; // the marker is a real text
        default:
          input = 'x${gen.sentence()}';
      }
      final shown = resolver.resolve(input);
      if (input != null && input.trim().isNotEmpty) latest = input;
      expect(shown, latest ?? GoalLineResolver.placeholder);
    }
  });

  test('no text yet shows the marker; the marker is shown unchanged', () {
    final resolver = GoalLineResolver();
    expect(resolver.resolve(null), 'TODO: text from author');
    expect(resolver.resolve('Find the herbs.'), 'Find the herbs.');
    expect(resolver.resolve('TODO: text from author'), 'TODO: text from author');
    expect(resolver.resolve(''), 'TODO: text from author');
  });
}
