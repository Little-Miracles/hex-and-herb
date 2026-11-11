import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/rope_hint.dart';
import 'package:hex_and_herb/game/rope_round.dart';

import '../helpers/prop_test.dart';

void main() {
  group('Rope hint properties', () {
    // Feature: yaga-road, Property: no hint before the first threshold
    propTest('the hint never shows before softAfter wrong pulls in a row',
        (random) {
      final g = Gen(random);
      final soft = g.intInRange(1, 8);
      final strong = soft + g.intInRange(0, 8);
      final t = RopeHintTracker.forTest();
      for (var i = 0; i < 40; i++) {
        final level = t.level(softAfter: soft, strongAfter: strong);
        if (t.wrongInRow < soft) {
          expect(level, RopeHintLevel.none);
        } else if (t.wrongInRow < strong) {
          expect(level, RopeHintLevel.soft);
        } else {
          expect(level, RopeHintLevel.strong);
        }
        if (random.nextInt(4) == 0) {
          t.recordRight();
        } else {
          t.recordWrong();
        }
      }
    });

    // Feature: yaga-road, Property: the hint marks the right creature
    propTest('the hint always marks the rope with the right creature',
        (random) {
      final onRope = List<Creature>.of(Creature.values)..shuffle(random);
      final right = Gen(random).pick(Creature.values);
      for (final level in RopeHintLevel.values) {
        final rope = hintedRope(onRope, right, level);
        if (level == RopeHintLevel.none) {
          expect(rope, isNull);
        } else {
          expect(rope, isNotNull);
          expect(onRope[rope!], right);
        }
      }
      expect(hintedRope(onRope, null, RopeHintLevel.strong), isNull);
    });

    // Feature: yaga-road, Property: a right pull resets the counter
    propTest('the counter resets after a right pull and on reset', (random) {
      final t = RopeHintTracker.forTest();
      var expected = 0;
      for (var i = 0; i < 60; i++) {
        switch (random.nextInt(4)) {
          case 0:
            t.recordRight();
            expected = 0;
          case 1:
            t.reset();
            expected = 0;
          default:
            t.recordWrong();
            expected++;
        }
        expect(t.wrongInRow, expected);
      }
      t.recordWrong();
      t.recordRight();
      expect(t.level(softAfter: 1, strongAfter: 2), RopeHintLevel.none);
    });
  });
}
