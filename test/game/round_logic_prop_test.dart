import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/round_logic.dart';
import 'package:hex_and_herb/game/yaga_trip.dart';

import '../helpers/memory_ledger.dart';
import '../helpers/prop_test.dart';

RoundLogic _logic(Random r,
    {int score = 0, int holdMs = 2000, int step = 10, YagaTrip? trip}) {
  return RoundLogic(
    ledger: MemoryLedger(score),
    holdTimeMs: holdMs,
    percentStep: step,
    trip: trip,
  );
}

Gate _wrongGate(RoundLogic l) =>
    Gate.values.firstWhere((g) => g != l.rightGate);

List<int> _snapshot(RoundLogic l) => [
      l.phase.index,
      l.rightGate?.index ?? -1,
      l.held?.index ?? -1,
      l.percent,
      l.roundsStarted,
      l.roundsCompleted,
      l.timeouts,
      l.wrongHolds,
      l.lastDeducted,
      (l.ledger as MemoryLedger).score,
    ];

/// Applies one random event; used by several properties.
void _randomEvent(RoundLogic l, Gen g) {
  switch (g.intInRange(0, 5)) {
    case 0:
      l.startRound();
    case 1:
      l.press(g.pick(Gate.values));
    case 2:
    case 3:
      l.tick(g.intInRange(0, 700));
    case 4:
      g.boolean() ? l.release() : l.cancelHold();
    default:
      l.timeout();
  }
}

void main() {
  // Fixed gates, Property 1: each gate always leads to its own place, for any
  // order of holds on one trip.
  propTest('P1 fixed gates: star opens, moon hut once, comet crossroads', (r) {
    final g = Gen(r);
    final trip = YagaTrip();
    final ledger = MemoryLedger(100);
    var yagaSeen = 0;
    var wrong = 0;
    final n = g.intInRange(1, 40);
    for (var i = 0; i < n; i++) {
      final l = RoundLogic(
          ledger: ledger, holdTimeMs: 2000, percentStep: 10, trip: trip);
      l.startRound();
      // Candle timeouts and early releases change nothing.
      for (var k = g.intInRange(0, 3); k > 0; k--) {
        if (g.boolean()) {
          l.timeout();
        } else {
          l.press(g.pick(Gate.values));
          l.tick(g.intInRange(0, 1900));
          l.release();
        }
      }
      expect(l.rightGate, Gate.star);
      final gate = g.pick(Gate.values);
      final before = ledger.score;
      l.press(gate);
      final ev = l.tick(2000);
      switch (gate) {
        case Gate.star:
          expect(ev, HoldEvent.completedRight);
          expect(l.phase, GatePhase.opened);
          expect(ledger.score, before + 1, reason: 'the right gate pays 1');
        case Gate.comet:
          expect(ev, HoldEvent.completedWrong);
          expect(l.outcome, GateOutcome.crossroads);
          expect(ledger.score, before - 1);
          wrong++;
        case Gate.moon:
          expect(ev, HoldEvent.completedWrong);
          final first = yagaSeen == 0;
          expect(l.outcome, first ? GateOutcome.yaga : GateOutcome.crossroads);
          if (first) yagaSeen++;
          expect(ledger.score, before - 1);
          wrong++;
      }
      expect(trip.misses, wrong);
      expect(trip.yagaVisited, yagaSeen == 1);
    }
  });

  // Fixed gates, Property 2: the Star gate is the same in every Round.
  propTest('P2 the star gate is the same in every round', (r) {
    final g = Gen(r);
    final l = _logic(r);
    l.startRound();
    for (var i = 0; i < 200; i++) {
      _randomEvent(l, g);
      if (l.phase == GatePhase.running) {
        expect(l.rightGate, Gate.star);
      } else {
        expect(l.rightGate, isNull);
      }
      if (l.phase != GatePhase.running) break;
    }
  });

  test('the mapping must send one gate to each place', () {
    expect(isValidGateMap(kDefaultGateMap), isTrue);
    expect(
        isValidGateMap({
          Gate.moon: GateDestination.yaga,
          Gate.comet: GateDestination.yaga,
          Gate.star: GateDestination.wizard,
        }),
        isFalse);
  });

  test('the star hint comes after the misses of the whole trip', () {
    final trip = YagaTrip();
    for (var i = 0; i < 3; i++) {
      // A new RoundLogic each visit: the misses are kept by the trip.
      final l = RoundLogic(
          ledger: MemoryLedger(9),
          holdTimeMs: 2000,
          percentStep: 10,
          hintAfterMisses: 2,
          trip: trip);
      l.startRound();
      expect(l.starHintOn, i >= 2);
      l.press(Gate.comet);
      l.tick(2000);
    }
    trip.reset();
    final fresh = RoundLogic(
        ledger: MemoryLedger(9), holdTimeMs: 2000, percentStep: 10, trip: trip);
    expect(fresh.starHintOn, isFalse);
  });

  // Feature: wizard-road, Property 3: Hold progress follows time in steps
  propTest('P3 hold progress follows time in steps', (r) {
    final g = Gen(r);
    final holdMs = g.pick([1000, 2000, 3000, 5000]);
    final step = g.pick([1, 2, 4, 5, 10, 20, 25, 50]);
    final l = _logic(r, holdMs: holdMs, step: step);
    l.startRound();
    final gate = g.pick(Gate.values);
    expect(l.press(gate), isTrue);
    expect(l.percent, 0);
    final other = g.pick(Gate.values.where((x) => x != gate).toList());
    expect(l.press(other), isFalse);
    expect(l.held, gate);
    var total = 0;
    var last = 0;
    while (l.phase == GatePhase.running) {
      final dt = g.intInRange(0, 700);
      total += dt;
      l.tick(dt);
      if (l.phase == GatePhase.running) {
        expect(l.press(other), isFalse);
        expect(l.held, gate);
      }
      final expected = total >= holdMs
          ? 100
          : min(100, (total ~/ l.stepMs) * step);
      expect(l.percent, expected);
      expect(l.percent % step, 0);
      expect(l.percent, greaterThanOrEqualTo(last));
      expect(l.percent, lessThanOrEqualTo(100));
      last = l.percent;
    }
    expect(total, greaterThanOrEqualTo(holdMs));
    expect(l.percent, 100);
  });

  // Feature: wizard-road, Property 4: Release and cancel reset the hold and nothing else
  propTest('P4 release and cancel reset the hold only', (r) {
    final g = Gen(r);
    final a =
        RoundLogic(ledger: MemoryLedger(3), holdTimeMs: 2000, percentStep: 10);
    final b =
        RoundLogic(ledger: MemoryLedger(3), holdTimeMs: 2000, percentStep: 10);
    a.startRound();
    b.startRound();
    final gate = g.pick(Gate.values);
    a.press(gate);
    b.press(gate);
    final dt = g.intInRange(0, 1990);
    a.tick(dt);
    b.tick(dt);
    final before = _snapshot(a);
    expect(a.release(), isTrue);
    expect(b.cancelHold(), isTrue);
    expect(_snapshot(a), _snapshot(b));
    final after = _snapshot(a);
    expect(after[1], before[1]); // same right gate
    expect(after[3], 0);
    expect(after[0], GatePhase.running.index);
    expect(after.sublist(4), before.sublist(4));
    final again = g.pick(Gate.values);
    expect(a.press(again), isTrue);
    expect(a.percent, 0);
  });

  // Feature: wizard-road, Property 5: Timeout reshuffles and never costs points
  propTest('P5 timeout reshuffles and never costs points', (r) {
    final g = Gen(r);
    final l = _logic(r, score: g.intInRange(0, 9));
    l.startRound();
    if (g.boolean()) {
      l.press(g.pick(Gate.values));
      l.tick(g.intInRange(0, 1900));
    }
    final started = l.roundsStarted;
    final completed = l.roundsCompleted;
    final score = (l.ledger as MemoryLedger).score;
    l.timeout();
    expect(l.held, isNull);
    expect(l.percent, 0);
    expect(l.phase, GatePhase.running);
    expect(l.rightGate, isNotNull);
    expect(l.roundsStarted, started + 1);
    expect(l.timeouts, 1);
    expect(l.roundsCompleted, completed);
    expect(l.ledger.score, score);
  });

  // Feature: wizard-road, Property 6: A finished Round is closed
  propTest('P6 a finished round is closed', (r) {
    final g = Gen(r);
    final l = _logic(r, score: 5);
    l.startRound();
    final right = g.boolean();
    final gate = right ? l.rightGate! : _wrongGate(l);
    l.press(gate);
    l.tick(2000);
    final phase = right ? GatePhase.opened : GatePhase.wrongOutcome;
    expect(l.phase, phase);
    final score = l.ledger.score;
    expect(score, right ? 6 : 4);
    for (var i = 0; i < 60; i++) {
      switch (g.intInRange(0, 4)) {
        case 0:
          expect(l.press(g.pick(Gate.values)), isFalse);
        case 1:
          expect(l.tick(g.intInRange(0, 3000)), HoldEvent.none);
        case 2:
          l.release();
        case 3:
          l.cancelHold();
        default:
          l.timeout();
          l.startRound();
      }
      expect(l.phase, phase);
      expect(l.percent, 100);
      expect(l.roundsCompleted, 1);
      expect(l.ledger.score, score);
    }
  });

  // Feature: wizard-road, Property 7: A wrong hold costs exactly one point and never goes below zero
  propTest('P7 wrong hold costs one point, never below zero', (r) {
    final g = Gen(r);
    final start = g.intInRange(0, 30);
    final n = g.intInRange(1, 50);
    final ledger = MemoryLedger(start);
    for (var i = 0; i < n; i++) {
      final before = ledger.score;
      final l = RoundLogic(
        ledger: ledger,
        holdTimeMs: 2000,
        percentStep: 10,
      );
      l.startRound();
      l.press(_wrongGate(l));
      expect(l.tick(2000), HoldEvent.completedWrong);
      expect(l.lastDeducted, min(1, before));
      expect(ledger.score, max(0, before - 1));
      expect(ledger.score, greaterThanOrEqualTo(0));
    }
    expect(ledger.score, max(0, start - n));
  });

  // Feature: wizard-road, Property 9: Light and glow only grow with the percent
  propTest('P9 light and glow only grow with the percent', (r) {
    final g = Gen(r);
    final base = g.doubleInRange(0, 0.5);
    final peak = base + g.doubleInRange(0.1, 0.5);
    final p = g.intInRange(0, 100);
    final q = g.intInRange(p, 100);
    expect(gateBrightness(p, base: base, peak: peak),
        lessThanOrEqualTo(gateBrightness(q, base: base, peak: peak)));
    expect(gateBrightness(0, base: base, peak: peak), base);
    expect(gateBrightness(100, base: base, peak: peak), closeTo(peak, 1e-12));
    expect(holdGlowRadius(p, minR: base, maxR: peak),
        lessThanOrEqualTo(holdGlowRadius(q, minR: base, maxR: peak)));
    expect(holdGlowRadius(0, minR: base, maxR: peak), base);
    expect(holdGlowRadius(100, minR: base, maxR: peak), closeTo(peak, 1e-12));
  });

  // Feature: wizard-road, Property 3 (R15.6): percent rises in steps of 10, resets on release or cancel
  propTest('R15.6 hold, release and cancel sequences', (r) {
    final g = Gen(r);
    final l = _logic(r);
    l.startRound();
    var last = 0;
    for (var i = 0; i < 80 && l.phase == GatePhase.running; i++) {
      switch (g.intInRange(0, 3)) {
        case 0:
          l.press(g.pick(Gate.values));
          last = l.percent;
        case 1:
          if (l.held != null) {
            l.tick(g.intInRange(0, 500));
            expect(l.percent, greaterThanOrEqualTo(last));
            last = l.percent;
          }
        default:
          final wasHeld = l.held != null;
          g.boolean() ? l.release() : l.cancelHold();
          if (wasHeld) expect(l.percent, 0);
          last = 0;
      }
      expect(l.percent % 10, 0);
      expect(l.percent, inInclusiveRange(0, 100));
    }
  });
}
