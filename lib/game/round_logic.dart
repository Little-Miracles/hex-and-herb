// Rules of the three gate windows without any UI: which gate is right, how a
// hold fills up, what a wrong gate costs. The screen feeds it elapsed
// milliseconds, so there is no timer in here.
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'rope_round.dart' show PointsLedger;
import 'yaga_trip.dart';

enum Gate { moon, star, comet }

enum GatePhase { idle, running, opened, wrongOutcome }

enum HoldEvent { none, stepped, completedRight, completedWrong }

enum GateOutcome { crossroads, yaga }

class RoundLogic {
  RoundLogic({
    required this.ledger,
    required this.holdTimeMs,
    required this.percentStep,
    Random? random,
    @visibleForTesting GateOutcome? forcedOutcome,
    YagaTrip? trip,
  })  : _trip = trip ?? YagaTrip(),
        _random = random ?? Random(),
        _forcedOutcome = forcedOutcome,
        stepMs = holdTimeMs * percentStep ~/ 100;

  final PointsLedger ledger;
  final int holdTimeMs;
  final int percentStep;

  /// Milliseconds one percent step lasts.
  final int stepMs;

  final Random _random;
  final GateOutcome? _forcedOutcome;

  /// Remembers whether Baba Yaga's hut was already seen on this trip.
  final YagaTrip _trip;

  GatePhase _phase = GatePhase.idle;
  Gate? _right;
  Gate? _held;
  int _holdMs = 0;
  int _percent = 0;
  GateOutcome? _outcome;

  int roundsStarted = 0;
  int roundsCompleted = 0;
  int timeouts = 0;
  int wrongHolds = 0;
  int outcomeDraws = 0;
  int lastDeducted = 0;

  GatePhase get phase => _phase;

  /// The gate that opens the lab; non-null while [phase] is running.
  Gate? get rightGate => _phase == GatePhase.running ? _right : null;

  Gate? get held => _held;

  /// 0..100, always a multiple of [percentStep].
  int get percent => _percent;

  /// Starts a Round with a freshly drawn right gate (1/3 each, independent of
  /// earlier Rounds). Does nothing once a Round has finished.
  void startRound() {
    if (_phase == GatePhase.opened || _phase == GatePhase.wrongOutcome) return;
    _right = Gate.values[_random.nextInt(Gate.values.length)];
    _clearHold();
    _phase = GatePhase.running;
    roundsStarted++;
  }

  /// Starts a hold on [g]. False when nothing was started.
  bool press(Gate g) {
    if (_phase != GatePhase.running || _held != null) return false;
    _held = g;
    _holdMs = 0;
    _percent = 0;
    return true;
  }

  /// Adds [dtMs] to the running hold.
  HoldEvent tick(int dtMs) {
    if (_phase != GatePhase.running || _held == null) return HoldEvent.none;
    _holdMs += max(0, dtMs);
    final before = _percent;
    if (_holdMs >= holdTimeMs) {
      _percent = 100;
      final wasRight = _held == _right;
      roundsCompleted++;
      if (wasRight) {
        _phase = GatePhase.opened;
        return HoldEvent.completedRight;
      }
      _phase = GatePhase.wrongOutcome;
      wrongHolds++;
      lastDeducted = ledger.deduct(1);
      return HoldEvent.completedWrong;
    }
    _percent = min(100, (_holdMs ~/ stepMs) * percentStep);
    return _percent != before ? HoldEvent.stepped : HoldEvent.none;
  }

  /// Finger up before 100%.
  bool release() => _cancel();

  /// Pointer left the window before 100%.
  bool cancelHold() => _cancel();

  bool _cancel() {
    if (_phase != GatePhase.running || _held == null) return false;
    _clearHold();
    return true;
  }

  /// The candle ran out: no points lost, a new Round starts.
  void timeout() {
    if (_phase != GatePhase.running) return;
    timeouts++;
    startRound();
  }

  /// Drawn once per wrong hold; later calls return the same answer. Fifty
  /// fifty until the trip has been at Baba Yaga's; after that always the
  /// crossroads, so the hut happens at most once per trip.
  GateOutcome chooseOutcome() {
    if (_phase != GatePhase.wrongOutcome) return GateOutcome.crossroads;
    if (_outcome == null) {
      if (_trip.yagaVisited) {
        _outcome = GateOutcome.crossroads;
      } else {
        _outcome = _forcedOutcome ??
            (_random.nextBool() ? GateOutcome.yaga : GateOutcome.crossroads);
      }
      if (_outcome == GateOutcome.yaga) _trip.markYagaVisited();
      outcomeDraws = 1;
    }
    return _outcome!;
  }

  void _clearHold() {
    _held = null;
    _holdMs = 0;
    _percent = 0;
  }
}

/// Light of the held gate: [base] at 0%, [peak] at 100%, never decreasing.
double gateBrightness(int percent,
    {required double base, required double peak}) {
  final p = percent.clamp(0, 100) / 100;
  return base + (peak - base) * p;
}

/// Radius of the soft glow under the finger, growing with the percent.
double holdGlowRadius(int percent,
    {required double minR, required double maxR}) {
  final p = percent.clamp(0, 100) / 100;
  return minR + (maxR - minR) * p;
}
