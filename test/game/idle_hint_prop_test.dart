// Property tests for the idle hint clock (pure Dart).
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/idle_hint.dart';

import '../helpers/prop_test.dart';

void main() {
  // Feature: play-clear, Property 8: The idle hint follows the last input
  // **Validates: Requirements 3.1, 3.3, 3.6, 3.7, 26.7**
  propTest('pointer shows exactly 6 s after the last input', (random) {
    final gen = Gen(random);
    final hint = IdleHint();
    var now = 0;
    var last = 0;
    hint.input(0);
    for (var i = 0; i < gen.intInRange(1, 40); i++) {
      now += gen.intInRange(0, 9000);
      if (gen.boolean()) {
        hint.input(now);
        last = now;
        expect(hint.at(now).showPointer, isFalse);
      } else {
        final s = hint.at(now);
        expect(s.showPointer, now - last >= 6000, reason: 'now $now last $last');
      }
    }
  }, iterations: 200);

  propTest('spoken repeat comes at most once per idle period', (random) {
    final gen = Gen(random);
    final hint = IdleHint();
    var now = 0;
    hint.input(0);
    var spokenInPeriod = 0;
    for (var i = 0; i < gen.intInRange(1, 60); i++) {
      now += gen.intInRange(0, 4000);
      if (gen.intInRange(0, 5) == 0) {
        hint.input(now);
        spokenInPeriod = 0;
        continue;
      }
      if (hint.at(now).speakNow) spokenInPeriod++;
      expect(spokenInPeriod, lessThanOrEqualTo(1));
    }
  });

  propTest('an open helper bubble holds the speech back, not the pointer',
      (random) {
    final gen = Gen(random);
    final hint = IdleHint()..input(0);
    final t = 6000 + gen.intInRange(0, 5000);
    final held = hint.at(t, helperBubbleOpen: true);
    expect(held.showPointer, isTrue);
    expect(held.speakNow, isFalse);
    // Not used up: it can still come once, then never again in this period.
    expect(hint.at(t + 1).speakNow, isTrue);
    expect(hint.at(t + 2).speakNow, isFalse);
  });

  propTest('an inactive hint is quiet and restarts the count when turned on',
      (random) {
    final gen = Gen(random);
    final hint = IdleHint()..input(0);
    final off = gen.intInRange(0, 20000);
    hint.setActive(false, off);
    expect(hint.at(off + 20000).showPointer, isFalse);
    hint.setActive(true, off + 20000);
    expect(hint.at(off + 20000 + 5999).showPointer, isFalse);
    expect(hint.at(off + 20000 + 6000).showPointer, isTrue);
  });

  test('exact boundary: 5 s 999 ms quiet, 6 s 0 ms shown, input resets', () {
    final hint = IdleHint()..input(1000);
    expect(hint.at(1000 + 5999).showPointer, isFalse);
    final s = hint.at(1000 + 6000);
    expect(s.showPointer, isTrue);
    expect(s.speakNow, isTrue);
    hint.input(8000);
    expect(hint.at(8000).showPointer, isFalse);
    expect(hint.at(8000 + 5999).showPointer, isFalse);
    expect(hint.at(8000 + 6000).speakNow, isTrue);
  });
}
