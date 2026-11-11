import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/tower_spell_choice.dart';

import '../helpers/prop_test.dart';

void main() {
  // Feature: wizard-road, Property 10: The tower spell choice
  propTest('P10 tower spell choice', (r) {
    final g = Gen(r);
    final c = TowerSpellChoice(random: r);
    expect(c.order.length, 4);
    expect(c.order.toSet(), TowerCard.values.toSet());
    expect(c.order.where((x) => x == TowerCard.right).length, 1);

    var rightSeen = 0;
    for (var i = 0; i < 60; i++) {
      if (g.intInRange(0, 3) == 0) {
        c.wobbleEnded();
        expect(c.wobbling, isNull);
        continue;
      }
      final card = g.pick(TowerCard.values);
      final blocked = c.done || c.wobbling != null;
      final wobblingBefore = c.wobbling;
      final res = c.tap(card);
      if (blocked) {
        expect(res, TowerTap.ignored);
        expect(c.wobbling, wobblingBefore);
      } else if (card == TowerCard.right) {
        expect(res, TowerTap.right);
        rightSeen++;
        expect(c.done, isTrue);
      } else {
        expect(res, TowerTap.wrongWobble);
        expect(c.wobbling, card);
        expect(c.done, isFalse);
      }
      expect(c.rightTaps, rightSeen);
      expect(c.rightTaps, lessThanOrEqualTo(1));
    }
  });
}
