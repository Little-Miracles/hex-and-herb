import 'package:flutter/foundation.dart';

import '../../data/finale_config.dart';
import '../yaga_kitchen.dart' show KitchenLedger;

/// The Dragon's warmth, without any UI. The widget feeds it time ([tick]) and
/// whether the player holds the Dragon; there is no clock inside, so the 3 s
/// rule is exact in tests.
///
/// Rise and fall speeds, the zones and the hold time come from data. Entering
/// the red zone never changes the score.
class WarmthGame extends ChangeNotifier {
  WarmthGame(this.cfg, this.ledger);

  /// Journal id of the one event this step writes.
  static const String eventId = 'finale_warm';

  /// The longest time step used by [tick] (a slow frame must not skip the
  /// red zone).
  static const double maxStep = 0.1;

  final BrewConfig cfg;
  final KitchenLedger ledger;

  double _needle = 0;
  double _green = 0;
  bool _done = false;
  bool _burst = false;
  int _redEntries = 0;

  /// Called once per entry into the red zone.
  VoidCallback? onTooHot;

  GaugeCfg get gauge => cfg.gauge;

  /// 0 to [GaugeCfg.max].
  double get needle => _needle;

  /// Continuous seconds in the green zone.
  double get greenSeconds => _green;

  bool get done => _done;

  /// A steam burst is playing (set on a red entry, cleared by [endBurst]).
  bool get burstActive => _burst;

  /// How many times the red zone was entered.
  int get redEntries => _redEntries;

  bool get inGreen => _needle >= gauge.greenLo && _needle <= gauge.greenHi;

  /// Advances by [dt] seconds. [held] is true while the player presses the
  /// Dragon. After the step is done nothing changes any more.
  void tick(double dt, {required bool held}) {
    if (_done) return;
    final step = dt.isNaN ? 0.0 : dt.clamp(0.0, maxStep).toDouble();
    final g = gauge;
    _needle = (_needle + (held ? g.risePerSec : -g.fallPerSec) * step)
        .clamp(0.0, g.max)
        .toDouble();

    if (_needle >= g.redLo) {
      _needle = g.resetTo;
      _green = 0;
      _burst = true;
      _redEntries++;
      notifyListeners();
      onTooHot?.call();
      return;
    }

    if (inGreen) {
      _green += step;
    } else {
      _green = 0;
    }
    if (_green >= g.holdSec) {
      _done = true;
      ledger.record(eventId,
          text: cfg.text('warm_text'), points: cfg.pointsWarm);
    }
    notifyListeners();
  }

  /// The steam burst is over.
  void endBurst() {
    if (!_burst) return;
    _burst = false;
    notifyListeners();
  }

  /// A step that was already finished before a reload.
  void markDone() {
    if (_done) return;
    _done = true;
    _needle = gauge.resetTo;
    notifyListeners();
  }
}
