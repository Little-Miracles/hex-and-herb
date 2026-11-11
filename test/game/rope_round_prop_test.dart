import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/rope_round.dart';

import '../helpers/memory_ledger.dart';
import '../helpers/prop_test.dart';

const double _pull = 100;

RopeRound _make(MemoryLedger ledger, Random random) =>
    RopeRound(ledger: ledger, pullDistance: _pull, random: random);

/// True when the last [_randomEvent] was a `wizardAngerDone` call.
bool _lastWasAnger = false;

/// Applies one random event. Returns the pull result when the event was a
/// drag, otherwise null.
PullResult? _randomEvent(RopeRound r, Random random) {
  final g = Gen(random);
  final c = g.pick(Creature.values);
  _lastWasAnger = false;
  switch (random.nextInt(8)) {
    case 0:
      r.startRound();
      return null;
    case 1:
      r.grab(c);
      return null;
    case 2:
    case 3:
      // Bias towards the held creature so pulls really complete.
      final target = r.held ?? c;
      return r.drag(target, g.doubleInRange(0, _pull * 1.5));
    case 4:
      r.release(r.held ?? c);
      return null;
    case 5:
      r.timeout();
      return null;
    case 6:
      r.chooseWrongOutcome();
      return null;
    default:
      if (random.nextBool()) {
        r.wizardChoose(g.pick(WizardChoice.values));
      } else {
        _lastWasAnger = true;
        r.wizardAngerDone();
      }
      return null;
  }
}

/// Grabs and drags a creature all the way, so a pull completes.
PullResult _pullFully(RopeRound r, Creature c) {
  r.grab(c);
  return r.drag(c, _pull);
}

void main() {
  group('RopeRound properties', () {
    // Feature: yaga-road, Property 1: Exactly one right creature per running round
    propTest('Property 1: exactly one right creature per running round',
        (random) {
      final r = _make(MemoryLedger(), random);
      for (var i = 0; i < 50; i++) {
        r.startRound();
        expect(r.phase, RoundPhase.running);
        expect(r.rightCreature, isNotNull);
        expect(Creature.values.where((c) => c == r.rightCreature).length, 1);
        // Timeout starts a fresh running round, again with one right creature.
        r.timeout();
        expect(r.phase, RoundPhase.running);
        expect(r.rightCreature, isNotNull);
      }
    });

    // Feature: yaga-road, Property 2: Every creature gets chosen
    test('Property 2: every creature gets chosen (300 rounds, fixed seed)', () {
      final seen = <Creature>{};
      final random = Random(7);
      for (var i = 0; i < 300; i++) {
        final r = _make(MemoryLedger(), random);
        r.startRound();
        seen.add(r.rightCreature!);
      }
      expect(seen, Set<Creature>.from(Creature.values), reason: 'seed 7');
    });

    // Feature: yaga-road, Property 2: Every creature gets chosen
    test('Property 2: each creature is right in 28% to 39% of 3,000 rounds',
        () {
      const seed = 2024;
      final random = Random(seed);
      final counts = <Creature, int>{for (final c in Creature.values) c: 0};
      for (var i = 0; i < 3000; i++) {
        final r = _make(MemoryLedger(), random);
        r.startRound();
        counts[r.rightCreature!] = counts[r.rightCreature!]! + 1;
      }
      for (final c in Creature.values) {
        final share = counts[c]! / 3000;
        expect(share, inInclusiveRange(0.28, 0.39),
            reason: '$c share $share, seed $seed');
      }
    });

    // Feature: yaga-road, Property 3: Points never negative and deductions exact
    propTest('Property 3: points never negative and deductions exact',
        (random) {
      final g = Gen(random);
      final ledger = MemoryLedger(g.intInRange(0, 6));
      final r = _make(ledger, random);
      final events = g.intInRange(1, 1000);
      for (var i = 0; i < events; i++) {
        final before = ledger.score;
        final wrongBefore = r.wrongPulls;
        final phaseBefore = r.phase;
        _randomEvent(r, random);
        final spent = before - ledger.score;
        expect(ledger.score, greaterThanOrEqualTo(0));
        final wrongNow = r.wrongPulls - wrongBefore;
        final angerDone =
            _lastWasAnger && phaseBefore == RoundPhase.wizardAngry;
        final expected = min(before, wrongNow + (angerDone ? 1 : 0));
        expect(spent, expected, reason: 'event $i');
      }
    }, iterations: 40);

    // Feature: yaga-road, Property 4: The glade opens at most once and only after a right pull
    propTest('Property 4: glade opens at most once, only after a right pull',
        (random) {
      final g = Gen(random);
      final r = _make(MemoryLedger(g.intInRange(0, 5)), random);
      var rightPulls = 0;
      final events = g.intInRange(1, 300);
      for (var i = 0; i < events; i++) {
        final res = _randomEvent(r, random);
        if (res == PullResult.right) rightPulls++;
        expect(r.gladeSignals, anyOf(0, 1));
        expect(r.gladeSignals, rightPulls > 0 ? 1 : 0);
        expect(rightPulls, lessThanOrEqualTo(1));
      }
    });

    // Feature: yaga-road, Property 5: A pull completes iff the drag reaches the pull distance
    propTest('Property 5: pull completes iff drag reaches the pull distance',
        (random) {
      final g = Gen(random);
      final r = _make(MemoryLedger(3), random);
      r.startRound();
      final c = g.pick(Creature.values);
      expect(r.grab(c), isTrue);
      final short = g.doubleInRange(0, _pull - 0.001);
      expect(r.drag(c, short), PullResult.none);
      expect(r.held, c);
      final enough = _pull + g.doubleInRange(0, 50);
      final res = r.drag(c, enough);
      expect(res, c == r.rightCreature ? PullResult.right : PullResult.wrong);
      // Exactly the distance counts as a completed pull.
      final r2 = _make(MemoryLedger(3), random)..startRound();
      r2.grab(c);
      expect(r2.drag(c, _pull), isNot(PullResult.none));
      // Releasing a short drag never completes a pull.
      final r3 = _make(MemoryLedger(3), random)..startRound();
      r3.grab(c);
      r3.drag(c, short);
      expect(r3.release(c), isTrue);
      expect(r3.phase, RoundPhase.running);
      expect(r3.wrongPulls, 0);
    });

    // Feature: yaga-road, Property 6: One wrong pull causes one deduction and one outcome
    propTest('Property 6: one wrong pull causes one deduction and one outcome',
        (random) {
      final g = Gen(random);
      final start = g.intInRange(1, 5);
      final ledger = MemoryLedger(start);
      final r = _make(ledger, random)..startRound();
      final wrong =
          g.pick(Creature.values.where((c) => c != r.rightCreature).toList());
      expect(_pullFully(r, wrong), PullResult.wrong);
      expect(ledger.score, start - 1);
      expect(ledger.taken, [1]);
      // Further pulls in the same round are ignored and cost nothing.
      expect(_pullFully(r, g.pick(Creature.values)), PullResult.ignored);
      expect(ledger.score, start - 1);
      final out = r.chooseWrongOutcome();
      expect(
          r.phase,
          out == WrongOutcome.crossroads
              ? RoundPhase.idle
              : RoundPhase.wizardMenu);
      // A second call gives no second outcome and no second deduction.
      final phase = r.phase;
      r.chooseWrongOutcome();
      expect(r.phase, phase);
      expect(ledger.score, start - 1);
    }, iterations: 100);

    // Feature: yaga-road, Property 6: One wrong pull causes one deduction and one outcome
    test('Property 6: both outcomes appear 40% to 60% in 400 seeded draws', () {
      const seed = 99;
      final random = Random(seed);
      var crossroads = 0;
      for (var i = 0; i < 400; i++) {
        final r = _make(MemoryLedger(1), random)..startRound();
        final wrong = Creature.values.firstWhere((c) => c != r.rightCreature);
        _pullFully(r, wrong);
        if (r.chooseWrongOutcome() == WrongOutcome.crossroads) crossroads++;
      }
      final share = crossroads / 400;
      expect(share, inInclusiveRange(0.4, 0.6),
          reason: 'share $share, seed $seed');
    });

    // Feature: yaga-road, Property 7: Timeout restarts the round and never costs points
    propTest('Property 7: timeout restarts the round and never costs points',
        (random) {
      final g = Gen(random);
      final start = g.intInRange(0, 5);
      final ledger = MemoryLedger(start);
      final r = _make(ledger, random)..startRound();
      final times = g.intInRange(1, 30);
      for (var i = 0; i < times; i++) {
        if (g.boolean()) r.grab(g.pick(Creature.values));
        final roundBefore = r.round;
        r.timeout();
        expect(r.round, roundBefore + 1);
        expect(r.phase, RoundPhase.running);
        expect(r.held, isNull);
        expect(r.rightCreature, isNotNull);
        expect(ledger.score, start);
      }
      expect(r.timeouts, times);
    });

    // Feature: yaga-road, Property 13.5: random event sequences keep every invariant
    propTest('R13.5: invariants hold after every event of random sequences',
        (random) {
      final g = Gen(random);
      final ledger = MemoryLedger(g.intInRange(0, 4));
      final r = _make(ledger, random)..startRound();
      var rightPulls = 0;
      final events = g.intInRange(1, 50);
      for (var i = 0; i < events; i++) {
        switch (random.nextInt(4)) {
          case 0:
            final c = g.pick(Creature.values);
            final res = _pullFully(r, c);
            if (res == PullResult.right) rightPulls++;
          case 1:
            final Creature c = r.held ?? g.pick(Creature.values);
            r.release(c);
          case 2:
            r.timeout();
          default:
            r.chooseWrongOutcome();
        }
        if (r.phase == RoundPhase.running) {
          expect(r.rightCreature, isNotNull, reason: 'event $i');
        }
        expect(ledger.score, greaterThanOrEqualTo(0), reason: 'event $i');
        expect(r.gladeSignals, rightPulls > 0 ? 1 : 0, reason: 'event $i');
      }
    }, iterations: 150);
  });
}
