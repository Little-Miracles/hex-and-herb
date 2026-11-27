// Rules of the three gate windows without any UI: where each gate leads, how
// a hold fills up, what a wrong gate costs. The screen feeds it elapsed
// milliseconds, so there is no timer in here. Nothing is random: every gate
// always leads to its own place (the table comes from the config).
import 'dart:math';

import 'rope_round.dart' show PointsLedger;
import 'yaga_trip.dart';
import 'points_rules.dart';

enum Gate { moon, star, comet }

enum GatePhase { idle, running, opened, wrongOutcome }

enum HoldEvent { none, stepped, completedRight, completedWrong }

enum GateOutcome { crossroads, yaga }

/// Where a gate leads.
enum GateDestination { yaga, crossroads, wizard }

/// The mapping of the real game (also the one in `wizard_road.json`).
const Map<Gate, GateDestination> kDefaultGateMap = {
  Gate.moon: GateDestination.yaga,
  Gate.comet: GateDestination.crossroads,
  Gate.star: GateDestination.wizard,
};

/// True when [map] sends exactly one gate to each destination.
bool isValidGateMap(Map<Gate, GateDestination> map) =>
    map.length == Gate.values.length &&
    map.values.toSet().length == GateDestination.values.length;

class RoundLogic {
  RoundLogic({
    required this.ledger,
    required this.holdTimeMs,
    required this.percentStep,
    Map<Gate, GateDestination> gateMap = kDefaultGateMap,
    this.hintAfterMisses = 2,
    YagaTrip? trip,
  })  : assert(isValidGateMap(gateMap)),
        gateMap = Map.unmodifiable(gateMap),
        _trip = trip ?? YagaTrip(),
        stepMs = holdTimeMs * percentStep ~/ 100;

  final PointsLedger ledger;
  final int holdTimeMs;
  final int percentStep;

  /// Where each gate leads.
  final Map<Gate, GateDestination> gateMap;

  /// After this many wrong holds on the trip the Star gate is marked.
  final int hintAfterMisses;

  /// Milliseconds one percent step lasts.
  final int stepMs;

  /// Remembers the hut visit and the misses of this trip.
  final YagaTrip _trip;

  GatePhase _phase = GatePhase.idle;
  Gate? _held;
  int _holdMs = 0;
  int _percent = 0;
  GateOutcome? _outcome;

  int roundsStarted = 0;
  int roundsCompleted = 0;
  int timeouts = 0;
  int wrongHolds = 0;
  int lastDeducted = 0;

  GatePhase get phase => _phase;

  /// The gate that leads to the Wizard; non-null while [phase] is running.
  Gate? get rightGate => _phase == GatePhase.running ? starGate : null;

  /// The gate that leads to the Wizard (always the same one).
  Gate get starGate =>
      gateMap.entries.firstWhere((e) => e.value == GateDestination.wizard).key;

  Gate? get held => _held;

  /// 0..100, always a multiple of [percentStep].
  int get percent => _percent;

  /// Wrong holds so far on this trip (kept across visits to the star space).
  int get tripMisses => _trip.misses;

  /// True when the Star gate should be marked for the player.
  bool get starHintOn => tripMisses >= hintAfterMisses;

  /// What a wrong hold led to; null before one finished.
  GateOutcome? get outcome => _outcome;

  /// Starts a Round. Nothing is drawn: the gates are always the same. Does
  /// nothing once a Round has finished.
  void startRound() {
    if (_phase == GatePhase.opened || _phase == GatePhase.wrongOutcome) return;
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
      final dest = gateMap[_held]!;
      roundsCompleted++;
      if (dest == GateDestination.wizard) {
        _phase = GatePhase.opened;
        ledger.award(PointsRules.rightChoice, reason: 'Right gate');
        return HoldEvent.completedRight;
      }
      _phase = GatePhase.wrongOutcome;
      wrongHolds++;
      _trip.addMiss();
      // Baba Yaga's hut happens at most once per trip.
      if (dest == GateDestination.yaga && !_trip.yagaVisited) {
        _outcome = GateOutcome.yaga;
        _trip.markYagaVisited();
      } else {
        _outcome = GateOutcome.crossroads;
      }
      lastDeducted = ledger.deduct(PointsRules.wrongChoice, reason: 'Wrong gate');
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

  /// The candle ran out: no points lost, the Round starts again.
  void timeout() {
    if (_phase != GatePhase.running) return;
    timeouts++;
    startRound();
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
