import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/ambient_rules.dart';

import '../helpers/prop_test.dart';

// Feature: recipe-and-path-choice, Property 11: Ambient life timing and pausing
// **Validates: Requirements 8.2, 8.4, 8.8, 8.9, 8.10**

const _layouts = ['phonePortrait', 'tabletPortrait', 'landscape', 'phoneLandscape'];

void _expectPumpkinsInRange(Map<String, dynamic> pumpkins) {
  for (final layout in _layouts) {
    final list = pumpkins[layout] as List<dynamic>?;
    expect(list, isNotNull, reason: 'missing pumpkins for $layout');
    expect(list, isNotEmpty, reason: 'no pumpkins for $layout');
    for (final raw in list!) {
      final p = raw as Map<String, dynamic>;
      for (final key in ['x', 'y', 'size']) {
        final v = (p[key] as num).toDouble();
        expect(v, inInclusiveRange(0.0, 1.0), reason: '$layout $key=$v');
      }
    }
  }
}

void main() {
  propTest('nextWinkDelay is always between 6 and 10 seconds', (random) {
    for (var i = 0; i < 20; i++) {
      final d = nextWinkDelay(random);
      expect(d, greaterThanOrEqualTo(const Duration(seconds: 6)));
      expect(d, lessThanOrEqualTo(const Duration(seconds: 10)));
    }
  });

  propTest('ambientRunning is true exactly when clip and book are both off',
      (random) {
    final clip = random.nextBool();
    final book = random.nextBool();
    expect(
      ambientRunning(clipPlaying: clip, bookOpen: book),
      !clip && !book,
    );
  });

  test('ambientRunning covers all four flag pairs', () {
    expect(ambientRunning(clipPlaying: false, bookOpen: false), isTrue);
    expect(ambientRunning(clipPlaying: true, bookOpen: false), isFalse);
    expect(ambientRunning(clipPlaying: false, bookOpen: true), isFalse);
    expect(ambientRunning(clipPlaying: true, bookOpen: true), isFalse);
  });

  propTest('any generated pumpkins list stays within 0..1 when built in range',
      (random) {
    final gen = Gen(random);
    final pumpkins = <String, dynamic>{
      for (final layout in _layouts)
        layout: List.generate(
          gen.intInRange(1, 6),
          (_) => {
            'x': gen.doubleInRange(0, 1),
            'y': gen.doubleInRange(0, 1),
            'size': gen.doubleInRange(0, 1),
          },
        ),
    };
    _expectPumpkinsInRange(pumpkins);
  });

  test('real crossroads.json pumpkins are in 0..1 for all four layouts', () {
    final json = jsonDecode(
      File('assets/data/scenes/crossroads.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    _expectPumpkinsInRange(json['pumpkins'] as Map<String, dynamic>);
  });
}
