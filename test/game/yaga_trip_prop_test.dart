import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/round_logic.dart';
import 'package:hex_and_herb/game/yaga_trip.dart';

import '../helpers/memory_ledger.dart';
import '../helpers/prop_test.dart';

/// One hold of [gate] on [trip]: a fresh Round, held to 100%.
GateOutcome? _hold(YagaTrip trip, Gate gate) {
  final l = RoundLogic(
    ledger: MemoryLedger(100),
    holdTimeMs: 2000,
    percentStep: 10,
    trip: trip,
  );
  l.startRound();
  l.press(gate);
  l.tick(2000);
  return l.outcome;
}

void main() {
  // Feature: wizard-road, Property 30: Baba Yaga happens at most once per trip
  propTest('P30 on one trip the Moon gate reaches the hut at most once', (r) {
    final g = Gen(r);
    final trip = YagaTrip();
    var yaga = 0;
    final n = g.intInRange(1, 12);
    for (var i = 0; i < n; i++) {
      final gate = g.pick([Gate.moon, Gate.comet]);
      final o = _hold(trip, gate);
      if (gate == Gate.comet) expect(o, GateOutcome.crossroads);
      if (o == GateOutcome.yaga) {
        expect(gate, Gate.moon);
        yaga++;
      }
    }
    expect(yaga, lessThanOrEqualTo(1));
    expect(trip.yagaVisited, yaga == 1);
    expect(trip.misses, n);

    // The laboratory (or the title screen) starts a new trip.
    trip.reset();
    expect(trip.yagaVisited, isFalse);
    expect(trip.misses, 0);
  });

  test('the first Moon hold goes to the hut, the second to the crossroads', () {
    final trip = YagaTrip();
    expect(_hold(trip, Gate.moon), GateOutcome.yaga);
    expect(_hold(trip, Gate.moon), GateOutcome.crossroads);
  });

  test('after a reset the hut can happen again', () {
    final trip = YagaTrip();
    expect(_hold(trip, Gate.moon), GateOutcome.yaga);
    trip.reset();
    expect(_hold(trip, Gate.moon), GateOutcome.yaga);
  });
}
