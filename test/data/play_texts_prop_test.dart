// Property tests for play-clear texts (pure Dart).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/play_clear_config.dart';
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

  // Feature: play-clear, Property 12: Texts round-trip through the data file
  // **Validates: Requirements 20.1, 20.4, 20.5, 1.4, 4.1**
  propTest('texts round-trip through the play clear data', (random) {
    final gen = Gen(random);
    const specials = [
      GoalLineResolver.placeholder,
      'Bring ☐ Baba Yaga\'s herbs and ☐ the Wizard\'s starlight.',
      'Grind — the herbs: "now"!',
    ];
    final text = gen.boolean() ? gen.pick(specials) : gen.sentence();
    final file = jsonEncode({
      'texts': {'goal_done': text, 'other': 'x'}
    });
    final cfg = PlayClearConfig.fromJson(jsonDecode(file));
    expect(cfg.text('goal_done'), text);
    // Replacing the marker with a supplied text needs no code change.
    final supplied = 'Supplied ${gen.sentence()}';
    final cfg2 = PlayClearConfig.fromJson(jsonDecode(jsonEncode({
      'texts': {'goal_done': supplied}
    })));
    expect(cfg2.text('goal_done'), supplied);
  });

  test('the real file holds the author line and the shared numbers', () {
    final cfg = PlayClearConfig.fromJson(
        jsonDecode(File('assets/data/play_clear.json').readAsStringSync()));
    expect(cfg.text('goal_done'), 'Done! Go back to the crossroads.');
    expect(cfg.idleMs, 6000);
    expect(cfg.signPulseMaxMs, 10000);
    expect(cfg.text('missing_key'), 'TODO: text from author');
  });

  test('broken input falls back to defaults', () {
    final cfg = PlayClearConfig.fromJson('garbage');
    expect(cfg.idleMs, 6000);
    expect(cfg.texts, isEmpty);
  });

  test('no text yet shows the marker; the marker is shown unchanged', () {
    final resolver = GoalLineResolver();
    expect(resolver.resolve(null), 'TODO: text from author');
    expect(resolver.resolve('Find the herbs.'), 'Find the herbs.');
    expect(resolver.resolve('TODO: text from author'), 'TODO: text from author');
    expect(resolver.resolve(''), 'TODO: text from author');
  });
}
