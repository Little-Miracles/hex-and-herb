import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/game/wizard_return_plan.dart';

import '../helpers/prop_test.dart';
import '../helpers/wizard_config_gen.dart';

WizardRoadConfig _real() => WizardRoadConfig.fromJson(realWizardJson()).config!;

WizardRoadConfig _withoutLines() {
  final m = copyJson(realWizardJson());
  m['helperLines'] = {'wrongGate': <String>[], 'yagaKick': <String>[]};
  final result = WizardRoadConfig.fromJson(m);
  expect(result.issues, isEmpty);
  return result.config!;
}

void main() {
  // Feature: wizard-road, Property 16: The crossroads helper and line
  propTest('P16 helper and line belong to the exit', (r) {
    final cfg = _real();
    for (final exit in WizardExit.values) {
      final lines = exit == WizardExit.wrongGate
          ? cfg.wrongGateLines
          : cfg.yagaKickLines;
      final plan = WizardReturnPlan.make(r, exit, cfg);
      expect(WizardReturnPlan.helpers, contains(plan.helper));
      expect(lines, contains(plan.line));
    }
  });

  test('P16 600 seeded draws show both helpers and every line', () {
    final cfg = _real();
    for (final exit in WizardExit.values) {
      final lines = exit == WizardExit.wrongGate
          ? cfg.wrongGateLines
          : cfg.yagaKickLines;
      final helpers = <String?>{};
      final seen = <String?>{};
      for (var seed = 0; seed < 600; seed++) {
        final plan = WizardReturnPlan.make(Random(seed), exit, cfg);
        helpers.add(plan.helper);
        seen.add(plan.line);
      }
      expect(helpers, {'dragon_road', 'keeper_road'});
      expect(seen, lines.toSet());
    }
  });

  test('P16 no lines (or no config) means nobody talks', () {
    final empty = _withoutLines();
    for (final exit in WizardExit.values) {
      for (final cfg in <WizardRoadConfig?>[empty, null]) {
        final plan = WizardReturnPlan.make(Random(3), exit, cfg);
        expect(plan.helper, isNull);
        expect(plan.line, isNull);
      }
    }
  });
}
