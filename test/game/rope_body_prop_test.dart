import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/road_plans.dart';
import 'package:hex_and_herb/game/rope_body.dart';
import 'package:hex_and_herb/game/rope_round.dart';

import '../helpers/prop_test.dart';

void main() {
  setUp(() => YagaRoadConfig.lastGood = null);
  tearDown(() => YagaRoadConfig.lastGood = null);

  // Feature: yaga-road, Property 8: Rope bodies stay on their rope and climb
  // with a smooth ramp
  // Validates: Requirements 4.5, 4.6
  propTest('Property 8: rope bodies stay on their rope and climb smoothly',
      (random) {
    final g = Gen(random);
    final length = g.doubleInRange(0.3, 1.0);
    final minY = g.doubleInRange(0.0, length - 0.05);
    final pull = g.doubleInRange(0.01, 0.5);
    final body = RopeBody(length: length, pullDistance: pull, minY: minY);
    expect(body.y, inInclusiveRange(minY, length));

    final start = g.doubleInRange(0.001, 0.05);
    final full = start + g.doubleInRange(0.001, 0.2);
    final ramp = g.doubleInRange(0.1, 5.0);

    for (var i = 0; i < 60; i++) {
      switch (g.intInRange(0, 3)) {
        case 0:
          final before = body.y;
          final wasHeld = body.held;
          final dt = g.boolean() ? 0.0 : g.doubleInRange(0, 2);
          final speed = climbSpeed(body.sinceRelease,
              start: start, full: full, ramp: ramp);
          body.update(dt, speed);
          if (wasHeld) expect(body.y, before);
          expect(body.y, lessThanOrEqualTo(before));
        case 1:
          body.grab();
        case 2:
          body.dragTo(g.doubleInRange(-2, 2));
        default:
          body.release();
          expect(body.sinceRelease, 0);
      }
      expect(body.y, inInclusiveRange(minY, length));
    }

    // Ramp restarts on release.
    body.release();
    expect(body.sinceRelease, 0);
    body.update(0.5, start);
    expect(body.sinceRelease, closeTo(0.5, 1e-12));

    // climbSpeed is monotone, bounded by full, starts at start.
    expect(climbSpeed(0, start: start, full: full, ramp: ramp), start);
    var prev = start;
    for (var k = 1; k <= 40; k++) {
      final t = ramp * 1.5 * k / 40;
      final v = climbSpeed(t, start: start, full: full, ramp: ramp);
      expect(v, greaterThanOrEqualTo(prev));
      expect(v, lessThanOrEqualTo(full));
      if (t >= ramp) expect(v, full);
      prev = v;
    }
    expect(climbSpeed(ramp + g.doubleInRange(0, 100),
        start: start, full: full, ramp: ramp), full);
  }, iterations: 200);

  // Feature: yaga-road, Property 9: Rope assignment uses three different
  // lengths and three different creatures
  // Validates: Requirements 4.1
  propTest('Property 9: three different lengths and three creatures',
      (random) async {
    final config = await YagaRoadConfig.load(
      reload: true,
      source: File('assets/data/scenes/yaga_road.json').readAsStringSync(),
    );
    final lengths = config.ropes.ropes.map((r) => r.length).toSet();
    expect(config.ropes.ropes.length, 3);
    expect(lengths.length, 3);

    final assignment = shuffleCreaturesOnRopes(Random(random.nextInt(1 << 30)));
    expect(assignment.length, 3);
    expect(assignment.toSet(), Creature.values.toSet());
  });

  test('Property 9: equal rope lengths are rejected by the config', () {
    final json = jsonDecode(File('assets/data/scenes/yaga_road.json')
        .readAsStringSync()) as Map<String, dynamic>;
    final ropes = (json['ropes'] as Map<String, dynamic>)['ropes'] as List;
    (ropes[1] as Map<String, dynamic>)['length'] =
        (ropes[0] as Map<String, dynamic>)['length'];
    expect(() => YagaRoadConfig.fromJson(json),
        throwsA(isA<YagaRoadConfigError>()));
  });
}
