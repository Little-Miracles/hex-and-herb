import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/round_logic.dart';

import '../helpers/memory_ledger.dart';
import '../helpers/prop_test.dart';

RoundLogic _logic(Random r, {int score = 0, int holdMs = 2000, int step = 10}) {
  return RoundLogic(
    ledger: MemoryLedger(score),
    holdTimeMs: holdMs,
    percentStep: step,
    random: Random(r.nextInt(1 << 30)),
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
  // Feature: wizard-road, Property 1: The Right_Window is uniform over Rounds
  propTest('P1 right window is uniform over rounds', (r) {
    final l = _logic(r);
    const rounds = 3000;
    final wins = List<int>.filled(3, 0);
    final seq = <int>[];
    for (var i = 0; i < rounds; i++) {
      l.startRound();
      final w = l.rightGate!.index;
      wins[w]++;
      seq.add(w);
    }
    for (final c in wins) {
      expect(c / rounds, inInclusiveRange(0.28, 0.39));
    }
    // Every gate wins in every window of 100 consecutive Rounds.
    final inWindow = List<int>.filled(3, 0);
    for (var i = 0; i < rounds; i++) {
      inWindow[seq[i]]++;
      if (i >= 100) inWindow[seq[i - 100]]--;
      if (i >= 99) {
        expect(inWindow.every((c) => c > 0), isTrue, reason: 'window ending $i');
      }
    }
  }, iterations: 20);

  // Feature: wizard-road, Property 2: Each Round has exactly one Right_Window, chosen independently
  propTest('P2 one right window per round, independent of the last', (r) {
    final g = Gen(r);
    final l = _logic(r);
    l.startRound();
    for (var i = 0; i < 200; i++) {
      _randomEvent(l, g);
      if (l.phase == GatePhase.running) {
        expect(l.rightGate, isNotNull);
      } else {
        expect(l.rightGate, isNull);
      }
      if (l.phase != GatePhase.running) l.startRound(); // no-op when closed
      if (l.phase != GatePhase.running) break;
    }
    final l2 = _logic(r);
    l2.startRound();
    var repeats = 0;
    const rounds = 3000;
    for (var i = 0; i < rounds; i++) {
      final prev = l2.rightGate;
      if (i.isEven) {
        l2.timeout();
      } else {
        l2.startRound();
      }
      if (l2.rightGate == prev) repeats++;
    }
    expect(repeats / rounds, inInclusiveRange(0.28, 0.39));
  }, iterations: 20);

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
    final seed = r.nextInt(1 << 30);
    final a = RoundLogic(
        ledger: MemoryLedger(3),
        holdTimeMs: 2000,
        percentStep: 10,
        random: Random(seed));
    final b = RoundLogic(
        ledger: MemoryLedger(3),
        holdTimeMs: 2000,
        percentStep: 10,
        random: Random(seed));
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
    expect(score, right ? 5 : 4);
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
        random: Random(r.nextInt(1 << 30)),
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

  // Feature: wizard-road, Property 8: The wrong outcome is drawn once and is fair
  propTest('P8 wrong outcome is drawn once and is fair', (r) {
    var yaga = 0;
    const draws = 400;
    for (var i = 0; i < draws; i++) {
      final l = _logic(r);
      l.startRound();
      l.press(_wrongGate(l));
      l.tick(2000);
      final first = l.chooseOutcome();
      for (var k = 0; k < 3; k++) {
        expect(l.chooseOutcome(), first);
      }
      expect(l.outcomeDraws, 1);
      if (first == GateOutcome.yaga) yaga++;
    }
    expect(yaga / draws, inInclusiveRange(0.4, 0.6));
  }, iterations: 5);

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
