import 'dart:math';
import 'points_rules.dart';

/// The three creatures that hang on the ropes.
enum Creature { spider, bat, ghost }

enum RoundPhase { idle, running, wrongPending, wizardMenu, wizardAngry, glade }

/// What a drag did: nothing yet, ignored, or a completed pull.
enum PullResult { none, ignored, right, wrong }

enum WrongOutcome { crossroads, wizardRoad }

enum WizardChoice { goOn, crossroads, backToYaga }

/// The part of the player's points that the round needs.
abstract class PointsLedger {
  int get score;

  /// Takes [amount] points away (the real journal may go below 0; the
  /// tests' fake ledgers stop at 0). Returns the points
  /// really taken.
  int deduct(int amount, {String reason = ''});

  /// Adds [amount] points for a right choice (27 Nov: one action, one
  /// number — a right choice earns what a wrong one costs). Returns them.
  int award(int amount, {String reason = ''});
}

/// Where each creature leads. No roulette: the same creature always leads to
/// the same place, in every round and every game (the author's rule). The
/// spider knows Baba Yaga's hut (a web hangs in her corner), the bat knows the
/// Wizard's road (bats live in his lab), the ghost leads back to the
/// crossroads (where the ghosts gather).
const Creature kHutCreature = Creature.spider;
const Map<Creature, WrongOutcome> kWrongRoutes = {
  Creature.bat: WrongOutcome.wizardRoad,
  Creature.ghost: WrongOutcome.crossroads,
};

/// Rules of the rope game without any UI: which creature is right, what a
/// pull does, and what a wrong pull or the Wizard costs.
class RopeRound {
  RopeRound({
    required this.ledger,
    required this.pullDistance,
    // Kept so callers need not change; the routes are fixed now.
    Random? random,
  });

  final PointsLedger ledger;

  /// Same unit as the drag passed to [drag].
  final double pullDistance;

  RoundPhase _phase = RoundPhase.idle;
  Creature? _right;
  Creature? _held;
  Creature? _lastWrong;
  int _round = 0;
  int _gladeSignals = 0;
  int _wrongPulls = 0;
  int _timeouts = 0;

  RoundPhase get phase => _phase;

  /// Not null while the round is running.
  Creature? get rightCreature => _right;
  Creature? get held => _held;
  int get round => _round;

  /// 0 or 1, ever: the glade opens once.
  int get gladeSignals => _gladeSignals;
  int get wrongPulls => _wrongPulls;
  int get timeouts => _timeouts;

  /// Begins a round. The right creature is always [kHutCreature].
  void startRound() {
    if (_gladeSignals > 0) return;
    _right = kHutCreature;
    _held = null;
    _phase = RoundPhase.running;
    _round++;
  }

  /// The player presses on a creature. Only one can be held.
  bool grab(Creature c) {
    if (_phase != RoundPhase.running || _held != null) return false;
    _held = c;
    return true;
  }

  /// [distance] is the downward drag so far. A pull completes when it
  /// reaches [pullDistance]; later pulls in the same round are ignored.
  PullResult drag(Creature c, double distance) {
    if (_phase != RoundPhase.running || _held != c) return PullResult.ignored;
    if (distance < pullDistance) return PullResult.none;
    _held = null;
    if (c == _right) {
      _phase = RoundPhase.glade;
      _gladeSignals = 1;
      ledger.award(PointsRules.rightChoice, reason: 'Right rope');
      return PullResult.right;
    }
    _phase = RoundPhase.wrongPending;
    _lastWrong = c;
    _wrongPulls++;
    ledger.deduct(PointsRules.wrongChoice, reason: 'Wrong rope');
    return PullResult.wrong;
  }

  /// The pointer is up. True means the creature scrambles back up.
  bool release(Creature c) {
    if (_phase != RoundPhase.running || _held != c) return false;
    _held = null;
    return true;
  }

  /// The candle is out: fresh round, points unchanged, any held creature let go.
  void timeout() {
    if (_phase != RoundPhase.running) return;
    _held = null;
    _timeouts++;
    startRound();
  }

  /// Where the wrong creature just pulled leads: always the same place for
  /// the same creature ([kWrongRoutes]).
  WrongOutcome chooseWrongOutcome() {
    if (_phase != RoundPhase.wrongPending) {
      return WrongOutcome.crossroads;
    }
    final route = kWrongRoutes[_lastWrong] ?? WrongOutcome.crossroads;
    _phase = route == WrongOutcome.crossroads
        ? RoundPhase.idle
        : RoundPhase.wizardMenu;
    return route;
  }

  /// One of the three buttons on the Wizard's road. Back to Baba Yaga pays 1,
  /// the crossroads costs 1; going on costs its point when he throws the
  /// apprentice back ([wizardAngerDone]).
  void wizardChoose(WizardChoice c) {
    if (_phase != RoundPhase.wizardMenu) return;
    switch (c) {
      case WizardChoice.goOn:
        _phase = RoundPhase.wizardAngry;
      case WizardChoice.crossroads:
        ledger.deduct(PointsRules.wrongChoice, reason: 'Ran off to the crossroads');
        _phase = RoundPhase.idle;
      case WizardChoice.backToYaga:
        ledger.award(PointsRules.rightChoice, reason: 'Back to Baba Yaga');
        _phase = RoundPhase.idle;
        startRound();
    }
  }

  /// The Apprentice was thrown back: the one extra point is taken here.
  void wizardAngerDone() {
    if (_phase != RoundPhase.wizardAngry) return;
    ledger.deduct(1, reason: 'The Wizard threw you back');
    _phase = RoundPhase.idle;
  }
}
