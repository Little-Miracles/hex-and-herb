// The laboratory shows no sparkles in the air on any of the four layouts
// (play-clear, Requirement 21). The moonbeam sparkles, the jack-o'-lanterns
// and the rest of the lab life stay as they were.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/game/lab_plans.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/widgets/lab_life.dart';

import '../helpers/wizard_config_gen.dart' show realWizardJson;
import '../helpers/wizard_rig.dart';

const Map<String, Size> _layouts = {
  'phonePortrait': Size(360, 780),
  'tabletPortrait': Size(768, 1024),
  'landscape': Size(1280, 800),
  'phoneLandscape': Size(844, 390),
};

/// The warm cream colour the air sparkles were painted in.
const int _airSparkleRgb = 0xFFF3C4;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the data and the plan have no air sparkles; the rest is unchanged', () {
    final json = realWizardJson();
    final life = ((json['lab'] as Map)['life'] as Map);
    expect(life.containsKey('airSparkles'), isFalse);
    final cfg = WizardRoadConfig.fromJson(json).config!.lab.life;
    final plan = LabLifePlan.make(Random(1), cfg);
    expect(plan.beamSparkles, cfg.beamSparkles);
    expect(plan.beamSparkles, greaterThan(0));
    expect(plan.flameCyclesMs, hasLength(cfg.candles.length));
    expect(plan.pumpkinCyclesMs, hasLength(cfg.pumpkins.length));
    expect(plan.ghosts, hasLength(cfg.ghostCount));
    expect(plan.bats.items, cfg.batAnchors.length);
    expect(plan.hoppers.items, cfg.hopperCount);
    expect(plan.animatedItems, cfg.animatedItems);
  });

  for (final e in _layouts.entries) {
    testWidgets('no air sparkles are painted: ${e.key}', (tester) async {
      final rig = await makeWizardRig(tester, e.value);
      await tester.pumpWidget(wizardApp(
          WizardLabScreen(config: rig.cfg, random: Random(1)), rig));
      await pumpFor(tester, 1500);
      final lifeFinder = find.byType(LabLife);
      expect(lifeFinder, findsOneWidget);
      final plan = tester.widget<LabLife>(lifeFinder).plan;
      final painter = tester
          .widgetList<CustomPaint>(
              find.descendant(of: lifeFinder, matching: find.byType(CustomPaint)))
          .map((c) => c.painter)
          .whereType<CustomPainter>()
          .single;
      final canvas = _Circles();
      painter.paint(canvas, e.value);
      expect(canvas.colours.where((c) => c == _airSparkleRgb), isEmpty);
      // The only plain small dots left are the moonbeam sparkles.
      final small = canvas.colours.where((c) => c == 0xFFFFFF).length;
      expect(small, plan.beamSparkles,
          reason: 'the moonbeam sparkles are still there');
      await leaveWizard(tester);
    });
  }
}

/// Records the colour of every plain (unshaded) circle; ignores the rest.
class _Circles implements Canvas {
  final List<int> colours = [];

  @override
  void drawCircle(Offset c, double radius, Paint paint) {
    if (paint.shader == null) colours.add(paint.color.value & 0xFFFFFF);
  }

  @override
  int getSaveCount() => 1;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
