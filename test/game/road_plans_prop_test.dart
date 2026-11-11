import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/road_plans.dart';

import '../helpers/prop_test.dart';

HandPrintsCfg _handCfg(Gen g) {
  final min = g.intInRange(4, 6);
  final max = g.intInRange(min, 6);
  final gapMin = g.intInRange(300, 600);
  final gapMax = g.intInRange(gapMin, 600);
  return HandPrintsCfg(min, max, gapMin, gapMax, const [], const []);
}

List<Offset> _points(Gen g, int n) => [
      for (var i = 0; i < n; i++)
        Offset(g.doubleInRange(0, 1), g.doubleInRange(0, 1)),
    ];

LightningCfg _lightningCfg(Gen g) {
  final min = g.intInRange(2, 3);
  final fMin = g.intInRange(100, 150);
  final gMin = g.intInRange(300, 600);
  final sMin = g.intInRange(200, 400);
  return LightningCfg(
    min: min,
    max: g.intInRange(min, 3),
    flashMinMs: fMin,
    flashMaxMs: g.intInRange(fMin, 150),
    gapMinMs: gMin,
    gapMaxMs: g.intInRange(gMin, 600),
    shakeMinMs: sMin,
    shakeMaxMs: g.intInRange(sMin, 400),
    shakePx: g.doubleInRange(0, 12),
    darken: 0.5,
    flashOpacity: 0.6,
  );
}

void main() {
  // Feature: yaga-road, Property 13: The walk always has three steps and
  // footprints follow the available points
  propTest('Property 13: walk steps and footprints', (random) {
    final n = Gen(random).intInRange(0, 10);
    final plan = WalkPlan(3, n);
    expect(plan.stepCount, 3);
    expect(plan.footprintIndexPerStep.length, 3);
    expect(plan.footprintsShown, min(3, n));
    for (var k = 0; k < 3; k++) {
      expect(plan.footprintIndexPerStep[k], k < n ? k : isNull);
    }
  });

  // Feature: yaga-road, Property 14: Fog thins but stays visible
  propTest('Property 14: fog thins but stays visible', (random) {
    final g = Gen(random);
    final start = 0.001 + g.random.nextDouble() * 0.999;
    final r = g.doubleInRange(0.05, 0.10);
    for (var k = 0; k < 3; k++) {
      final a = foggedOpacity(start, r, k);
      final b = foggedOpacity(start, r, k + 1);
      expect(b, lessThan(a));
      expect(a - b, closeTo(r * start, 1e-9));
    }
    expect(foggedOpacity(start, r, 3), greaterThan(0));
  });

  // Feature: yaga-road, Property 15: Hand print plan
  propTest('Property 15: hand print plan', (random) {
    final g = Gen(random);
    final cfg = _handCfg(g);
    final left = _points(g, g.intInRange(1, 6));
    final right = _points(g, g.intInRange(1, 6));
    final plan = HandPrintPlan.make(random, left, right, cfg);
    final events = plan.events;
    expect(events.length, inInclusiveRange(4, 6));
    expect(events.length, inInclusiveRange(cfg.min, cfg.max));
    final used = <bool, List<int>>{true: [], false: []};
    for (var i = 0; i < events.length; i++) {
      final e = events[i];
      final list = e.left ? left : right;
      expect(e.pointIndex, inInclusiveRange(0, list.length - 1));
      if (i > 0) {
        final gap = e.atMs - events[i - 1].atMs;
        expect(gap, inInclusiveRange(300, 600));
        expect(e.left, isNot(events[i - 1].left));
      }
      final seen = used[e.left]!;
      if (seen.length % list.length != 0) {
        // Unused points remain on this side: no reuse within the round.
        expect(seen.sublist(seen.length - seen.length % list.length),
            isNot(contains(e.pointIndex)));
      }
      seen.add(e.pointIndex);
    }
  });

  // Feature: yaga-road, Property 16: Lightning plan
  propTest('Property 16: lightning plan', (random) {
    final cfg = _lightningCfg(Gen(random));
    final plan = LightningPlan.make(random, cfg);
    final s = plan.strikes;
    expect(s.length, inInclusiveRange(2, 3));
    expect(plan.thunderCount, s.length);
    for (var i = 0; i < s.length; i++) {
      expect(s[i].flashMs, inInclusiveRange(100, 150));
      expect(s[i].shakeMs, inInclusiveRange(200, 400));
      expect(s[i].shakeAmplitudePx, lessThanOrEqualTo(12));
      expect(s[i].shakeEndOffsetPx, 0);
      if (i > 0) {
        final gap = s[i].startMs - (s[i - 1].startMs + s[i - 1].flashMs);
        expect(gap, inInclusiveRange(300, 600));
      }
    }
  });

  // Feature: yaga-road, Property 18: Helper and line are drawn from the
  // allowed sets
  group('Property 18: helper and line draws', () {
    final json = jsonDecode(
        File('assets/data/scenes/yaga_road.json').readAsStringSync())
        as Map<String, dynamic>;
    final lines = List<String>.from((json['wrong'] as Map)['lines'] as List);
    const helpers = ['dragon_road', 'keeper_road'];

    propTest('only allowed values', (random) {
      expect(helpers, contains(pickOne(random, helpers)));
      expect(lines, contains(pickOne(random, lines)));
    });

    test('600 seeded draws show every helper and line', () {
      expect(lines.length, 3);
      final seenHelpers = <String>{};
      final seenLines = <String>{};
      for (var seed = 0; seed < 600; seed++) {
        final r = Random(seed);
        seenHelpers.add(pickOne(r, helpers));
        seenLines.add(pickOne(r, lines));
      }
      expect(seenHelpers, helpers.toSet());
      expect(seenLines, lines.toSet());
    });
  });
}
