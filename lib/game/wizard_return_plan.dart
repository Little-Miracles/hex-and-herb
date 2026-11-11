// Who talks at the crossroads when the player comes back from the Wizard's
// road, and what they say. No UI in here.
import 'dart:math';

import '../data/wizard_road_config.dart' show WizardRoadConfig;
import 'road_plans.dart' show pickOne;

/// How the player left the Wizard's road.
enum WizardExit { wrongGate, yagaKick }

class WizardReturnPlan {
  const WizardReturnPlan(this.helper, this.line);

  /// The two helpers of the crossroads.
  static const List<String> helpers = ['dragon_road', 'keeper_road'];

  /// 'dragon_road' or 'keeper_road'; null when there is no line to say.
  final String? helper;

  /// One line of the exit; null when the config has none.
  final String? line;

  /// Picks the helper and the line with equal chances. With no config or no
  /// lines for this [exit] nobody talks.
  factory WizardReturnPlan.make(
      Random random, WizardExit exit, WizardRoadConfig? cfg) {
    if (cfg == null) return const WizardReturnPlan(null, null);
    final lines =
        exit == WizardExit.wrongGate ? cfg.wrongGateLines : cfg.yagaKickLines;
    if (lines.isEmpty) return const WizardReturnPlan(null, null);
    return WizardReturnPlan(pickOne(random, helpers), pickOne(random, lines));
  }
}
