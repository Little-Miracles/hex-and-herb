// Help on the ropes after wrong pulls in a row: a faint glow on the right
// creature, a sparkle on its bubble, a stronger pulse after more misses.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/rope_hint.dart';
import 'package:hex_and_herb/game/rope_round.dart';
import 'package:hex_and_herb/widgets/rope_stage.dart';

import '../helpers/road_rig.dart';

const _size = Size(1280, 800);
final Finder _glow = find.byKey(RopeStage.assistGlowKey);
final Finder _sparkle = find.byKey(RopeStage.assistSparkleKey);

/// Opacity of the first colour of the glow gradient.
double _glowOpacity(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(_glow);
  final g = (box.decoration as BoxDecoration).gradient! as RadialGradient;
  return g.colors.first.opacity;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('no wrong pulls yet: no glow and no sparkle', (tester) async {
    await pumpRoad(tester, _size);
    await pumpFor(tester, 4000);
    expect(_glow, findsNothing);
    expect(_sparkle, findsNothing);
    await leaveRoad(tester);
  });

  testWidgets('1 wrong pull in a row is still no help', (tester) async {
    await pumpRoad(tester, _size, wrongInRow: 1);
    await pumpFor(tester, 4000);
    expect(_glow, findsNothing);
    await leaveRoad(tester);
  });

  testWidgets('after 2 wrong pulls the soft glow marks the right creature',
      (tester) async {
    final rig = await pumpRoad(tester, _size, wrongInRow: 2);
    await pumpFor(tester, 3000);
    expect(_glow, findsOneWidget);
    final round = tester.widget<RopeStage>(find.byType(RopeStage)).round;
    final creature = find.byKey(ValueKey<Creature>(round.rightCreature!));
    expect(tester.getCenter(_glow).dx,
        closeTo(tester.getCenter(creature).dx, 2));
    expect(_glowOpacity(tester), closeTo(rig.cfg.ropes.assist.softGlow, 0.01));
    await leaveRoad(tester);
  });

  testWidgets('the bubble of the right creature gets a sparkle',
      (tester) async {
    await pumpRoad(tester, _size, wrongInRow: 2);
    var seen = false;
    for (var i = 0; i < 80 && !seen; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      seen = _sparkle.evaluate().isNotEmpty;
    }
    expect(seen, isTrue);
    await leaveRoad(tester);
  });

  testWidgets('after 4 wrong pulls the glow pulses clearly', (tester) async {
    final rig = await pumpRoad(tester, _size, wrongInRow: 4);
    await pumpFor(tester, 2500);
    final seen = <double>[];
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      seen.add(_glowOpacity(tester));
    }
    final lo = seen.reduce((a, b) => a < b ? a : b);
    final hi = seen.reduce((a, b) => a > b ? a : b);
    expect(hi, lessThanOrEqualTo(rig.cfg.ropes.assist.strongGlow + 1e-9));
    expect(hi - lo, greaterThan(0.2), reason: 'a clear pulse');
    await leaveRoad(tester);
  });

  testWidgets('a right pull resets the counter', (tester) async {
    final rig = await pumpRoad(tester, _size, wrongInRow: 3);
    await pumpFor(tester, 3000);
    await pullRightCreature(tester, rig);
    expect(RopeHintTracker.instance.wrongInRow, 0);
    await leaveRoad(tester);
  });
}
