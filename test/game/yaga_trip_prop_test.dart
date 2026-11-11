import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/round_logic.dart';
import 'package:hex_and_herb/game/yaga_trip.dart';

import '../helpers/memory_ledger.dart';
import '../helpers/prop_test.dart';

/// One wrong gate on [trip]: a fresh Round, a wrong hold to 100%, the draw.
GateOutcome _wrongGate(Random r, YagaTrip trip) {
  final l = RoundLogic(
    ledger: MemoryLedger(100),
    holdTimeMs: 2000,
    percentStep: 10,
    random: r,
    trip: trip,
  );
  l.startRound();
  l.press(Gate.values.firstWhere((g) => g != l.rightGate));
  l.tick(2000);
  return l.chooseOutcome();
}

void main() {
  // Feature: wizard-road, Property 30: Baba Yaga happens at most once per trip
  propTest('P30 on one trip the Yaga outcome appears at most once', (r) {
    final g = Gen(r);
    final trip = YagaTrip();
    var yaga = 0;
    var afterYaga = false;
    final n = g.intInRange(1, 12);
    for (var i = 0; i < n; i++) {
      final o = _wrongGate(r, trip);
      if (afterYaga) {
        expect(o, GateOutcome.crossroads,
            reason: 'after the hut every wrong gate goes to the crossroads');
      }
      if (o == GateOutcome.yaga) {
        yaga++;
        afterYaga = true;
      }
    }
    expect(yaga, lessThanOrEqualTo(1));
    expect(trip.yagaVisited, yaga == 1);

    // The laboratory (or the title screen) starts a new trip.
    trip.reset();
    expect(trip.yagaVisited, isFalse);
  });

  test('without a Yaga visit the split stays about fifty fifty', () {
    final r = Random(11);
    var yaga = 0;
    const n = 600;
    for (var i = 0; i < n; i++) {
      // A fresh trip every time: nothing has been seen yet.
      if (_wrongGate(r, YagaTrip()) == GateOutcome.yaga) yaga++;
    }
    expect(yaga / n, inInclusiveRange(0.4, 0.6));
  });

  test('after a reset the hut can happen again', () {
    final trip = YagaTrip();
    final r = Random(5);
    var firstTripYaga = 0;
    for (var i = 0; i < 40; i++) {
      if (_wrongGate(r, trip) == GateOutcome.yaga) firstTripYaga++;
    }
    expect(firstTripYaga, 1);
    trip.reset();
    var secondTripYaga = 0;
    for (var i = 0; i < 40; i++) {
      if (_wrongGate(r, trip) == GateOutcome.yaga) secondTripYaga++;
    }
    expect(secondTripYaga, 1);
  });
}
