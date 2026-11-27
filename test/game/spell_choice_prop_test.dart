import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/spell_choice.dart';

import '../helpers/memory_ledger.dart';
import '../helpers/prop_test.dart';

void main() {
  // Feature: yaga-road fixes, Property: the spell choice
  // Any order of taps on the four cards (with repeats): the turn starts
  // exactly once, only after the right card, and the points lost equal the
  // number of distinct wrong cards tapped before it.
  propTest('random taps: one turn, only after the right card, exact loss',
      (random) {
    final g = Gen(random);
    final start = g.intInRange(0, 6);
    final ledger = MemoryLedger(start);
    final choice = SpellChoice(ledger: ledger, random: random);
    expect(choice.order.toSet(), SpellCardId.values.toSet());
    expect(choice.order, hasLength(4));

    final wrongBefore = <SpellCardId>{};
    var rightSeen = false;
    var turns = 0;
    for (var i = 0; i < g.intInRange(1, 30); i++) {
      final card = g.pick(SpellCardId.values);
      final result = choice.tap(card);
      if (rightSeen) {
        // After the right card nothing counts any more.
        expect(result, SpellTap.ignored);
      } else if (card == SpellCardId.right) {
        expect(result, SpellTap.right);
        rightSeen = true;
        turns++;
      } else if (wrongBefore.contains(card)) {
        expect(result, SpellTap.ignored, reason: 'a card costs once');
      } else {
        expect(result, SpellTap.wrong);
        wrongBefore.add(card);
      }
      expect(choice.turnStarts, turns);
      expect(turns, lessThanOrEqualTo(1));
    }
    expect(choice.turnStarts, rightSeen ? 1 : 0);
    // Points lost = distinct wrong cards tapped before the right one
    // (never more than the player had).
    final expectedLoss =
        wrongBefore.length < start ? wrongBefore.length : start;
    expect(choice.pointsLost, expectedLoss);
    // 27 Nov: the right card pays 1.
    expect(ledger.score, start - expectedLoss + (rightSeen ? 1 : 0));
    expect(ledger.score, greaterThanOrEqualTo(0));
    expect(choice.faded, wrongBefore);
  }, iterations: 500);

  propTest('the right card is at a random place among the four',
      (random) {
    final seen = <int>{};
    for (var i = 0; i < 40; i++) {
      final c = SpellChoice(ledger: MemoryLedger(1), random: random);
      seen.add(c.order.indexOf(SpellCardId.right));
    }
    expect(seen, {0, 1, 2, 3});
  }, iterations: 20);
}
