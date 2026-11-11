// The bats near the top of the Wizard's tower are the side-view picture:
// mirrored by their flight direction, wings flapping gently, circling slowly.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/balcony_bats_cfg.dart';
import 'package:hex_and_herb/widgets/balcony_bats.dart';

import '../helpers/prop_test.dart';

const BalconyBatsCfg _cfg = BalconyBatsCfg(
  image: 'assets/images/wizard_road/bat_fly_side.webp',
  count: 2,
  height: 0.03,
  flapHz: 6,
  flapMin: 0.8,
  centerDx: 0.02,
  centerDy: -0.07,
  radiusX: 0.07,
  radiusY: 0.03,
  radiusStep: 0.02,
);

void main() {
  propTest('flap stays between the minimum and 1; mirrored by direction',
      (random) {
    final unit = 300 + random.nextInt(900).toDouble();
    const balcony = Offset(400, 200);
    for (var n = 0; n < 40; n++) {
      final t = random.nextDouble() * 0.99;
      for (var i = 0; i < 2; i++) {
        final a = balconyBatPose(
            cfg: _cfg, balcony: balcony, unit: unit, t: t, loopSec: 9, i: i);
        final b = balconyBatPose(
            cfg: _cfg,
            balcony: balcony,
            unit: unit,
            t: t + 0.0005,
            loopSec: 9,
            i: i);
        expect(a.flap, inInclusiveRange(_cfg.flapMin - 1e-9, 1 + 1e-9));
        final dx = b.centre.dx - a.centre.dx;
        if (dx.abs() > 1e-4) {
          expect(a.mirrored, dx > 0, reason: 'bat $i at t=$t');
        }
        // Near the top of the tower, on a small circle.
        expect((a.centre - balcony).distance, lessThan(unit * 0.25));
      }
    }
  });

  testWidgets('two small bats of the side picture, about 3% of the height',
      (tester) async {
    const unit = 800.0;
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [
        BalconyBats(
            cfg: _cfg, t: 0.2, balcony: Offset(500, 300), unit: unit),
      ]),
    ));
    for (var i = 0; i < 2; i++) {
      final f = find.byKey(BalconyBats.batKey(i));
      expect(f, findsOneWidget);
      final image = tester.widget<Image>(f);
      expect((image.image as AssetImage).assetName, _cfg.image);
      expect(tester.getSize(f).height, closeTo(0.03 * unit, 0.5));
    }
    // The flap changes the wing height over time, never below 0.8.
    double wings() => tester
        .widget<Transform>(find
            .ancestor(
                of: find.byKey(BalconyBats.batKey(0)),
                matching: find.byType(Transform))
            .first)
        .transform
        .storage[5];
    final seen = <double>[];
    for (var k = 0; k < 20; k++) {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(children: [
          BalconyBats(
              cfg: _cfg,
              t: 0.2 + k * 0.004,
              balcony: const Offset(500, 300),
              unit: unit),
        ]),
      ));
      seen.add(wings());
    }
    expect(seen.reduce(min), greaterThanOrEqualTo(0.8 - 1e-9));
    expect(seen.reduce(max), lessThanOrEqualTo(1 + 1e-9));
    expect(seen.reduce(max) - seen.reduce(min), greaterThan(0.1));
  });
}
