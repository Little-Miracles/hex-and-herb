// Fixes after the playthrough: a longer stay on the road start, a dark
// see-through mist, and a dark that is never empty.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/dark_eyes.dart';
import 'package:hex_and_herb/game/road_plans.dart';
import 'package:hex_and_herb/widgets/glow_prints.dart';
import 'package:hex_and_herb/widgets/road_fog.dart';
import 'package:hex_and_herb/widgets/rope_stage.dart';

import '../helpers/paint_probe.dart';
import '../helpers/road_rig.dart';

YagaRoadConfig _realConfig() => YagaRoadConfig.fromJson(
    Map<String, dynamic>.from(jsonDecode(
        File('assets/data/scenes/yaga_road.json').readAsStringSync()) as Map));

int _prints(WidgetTester tester) => (tester
        .widget<CustomPaint>(find.byKey(const Key('road_footprints')))
        .painter! as GlowPrintsPainter)
    .prints
    .length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the real yaga_road.json', () {
    test('road start: fade in, 1.5 s still, then a step every second', () {
      final cfg = _realConfig();
      final steps = cfg.road.steps.timesMs;
      expect(steps.first,
          greaterThanOrEqualTo((cfg.road.fadeInSec * 1000).round() + 1500));
      for (var i = 1; i < steps.length; i++) {
        expect(steps[i] - steps[i - 1], greaterThanOrEqualTo(1000));
      }
    });

    test('mist, candle, bubbles, flashes and texts follow the author', () {
      final cfg = _realConfig();
      expect(cfg.road.fog.startOpacity, lessThanOrEqualTo(0.9));
      expect(kMaxFogOpacity, 0.9);
      expect(cfg.road.fog.startOpacity, 0.85);
      expect(cfg.road.fog.coverTop, 0.6);
      expect(cfg.road.fog.reducePerStep, 0.12);
      expect(cfg.ropes.candle.heightPx, 40);
      expect(cfg.ropes.pullBubbleMs, 1500);
      expect(cfg.ropes.timerSeconds, 10);
      expect(cfg.wizardRoad.lightning.flashMaxMs, lessThanOrEqualTo(150));
      expect(cfg.wizardRoad.lightning.flashOpacity, lessThanOrEqualTo(0.6));
      expect(cfg.wizardRoad.whirlMs, 800);
      expect(cfg.texts['apprentice_dark'],
          'Oh! Where did the light go? What\'s happening?');
      expect(cfg.texts['apprentice_hut'],
          'A hut on chicken legs\u2026 I know the words! But which ones?');
      expect(cfg.texts['apprentice_wrong_1'], 'Hm\u2026 not those words.');
      expect(cfg.texts['apprentice_wrong_2'], 'The hut just snorted at me!');
      expect(cfg.texts['apprentice_wrong_3'], 'Wrong words \u2014 think again!');
      expect(cfg.texts['rope_hint'],
          'Three creatures know the way. Choose one and pull it down before the candle burns out!');
    });

    test('a flash longer than 150 ms or brighter than 0.6 is rejected', () {
      final json = Map<String, dynamic>.from(jsonDecode(
          File('assets/data/scenes/yaga_road.json').readAsStringSync()) as Map);
      final lightning =
          (json['wizardRoad'] as Map<String, dynamic>)['lightning'] as Map<String, dynamic>;
      lightning['flashMaxMs'] = 151;
      expect(() => YagaRoadConfig.fromJson(json),
          throwsA(isA<YagaRoadConfigError>()));
      lightning['flashMaxMs'] = 150;
      lightning['flashOpacity'] = 0.61;
      expect(() => YagaRoadConfig.fromJson(json),
          throwsA(isA<YagaRoadConfigError>()));
      final json2 = Map<String, dynamic>.from(jsonDecode(
          File('assets/data/scenes/yaga_road.json').readAsStringSync()) as Map);
      (((json2['road'] as Map)['fog']) as Map)['startOpacity'] = 0.91;
      expect(() => YagaRoadConfig.fromJson(json2),
          throwsA(isA<YagaRoadConfigError>()));
    });
  });

  testWidgets('the walk: 1.5 s still after the fade, then 1 s between steps',
      (tester) async {
    final rig = await pumpRoad(tester, const Size(1280, 800), startAtRopes: false);
    final cfg = rig.cfg;
    final firstStep = (cfg.road.fadeInSec * 1000).round() + 1500;
    final at = <int>[];
    var seen = 0;
    var maxFog = 0.0;
    for (var t = 0; t < 5600; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
      if (find.byKey(const Key('road_footprints')).evaluate().isEmpty) continue;
      final n = _prints(tester);
      if (n > seen) {
        seen = n;
        at.add(t + 20);
      }
      final fog = find.byKey(const Key('road_fog'));
      if (fog.evaluate().isNotEmpty) {
        final o = tester.widget<RoadFog>(fog).opacity;
        if (o > maxFog) maxFog = o;
      }
    }
    expect(at, hasLength(3));
    expect(at.first, greaterThanOrEqualTo(firstStep - 40));
    expect(at[1] - at[0], closeTo(1000, 60));
    expect(at[2] - at[1], closeTo(1000, 60));
    expect(maxFog, lessThanOrEqualTo(0.9));
    expect(maxFog, greaterThan(0.6));
    // One footsteps sound per step, each a little before the step.
    expect(rig.sounds.where((p) => p.endsWith('footsteps.mp3')), hasLength(3));
    await leaveRoad(tester);
  });

  testWidgets('the mist is dark, thick (max 0.9) and sways',
      (tester) async {
    final cfg = _realConfig();
    const size = Size(300, 300);
    Future<({int maxAlpha, double maxLum, int covered})> look(double t) async {
      final px = await paintToPixels(
          tester,
          FogPainter(
            config: cfg.road.fog,
            opacity: cfg.road.fog.startOpacity,
            loop: AlwaysStoppedAnimation<double>(t),
          ),
          size);
      var maxAlpha = 0;
      var maxLum = 0.0;
      var covered = 0;
      for (var i = 0; i < px.rgba.length; i += 4) {
        final a = px.rgba[i + 3];
        if (a > maxAlpha) maxAlpha = a;
        if (a > 0) {
          covered++;
          final lum = (px.rgba[i] * 0.3 + px.rgba[i + 1] * 0.59 + px.rgba[i + 2] * 0.11) / 255;
          if (lum > maxLum) maxLum = lum;
        }
      }
      return (maxAlpha: maxAlpha, maxLum: maxLum, covered: covered);
    }

    final a = await look(0.1);
    final b = await look(0.35);
    for (final r in [a, b]) {
      expect(r.maxAlpha, lessThanOrEqualTo((0.9 * 255).ceil() + 1),
          reason: 'never denser than 0.9');
      expect(r.maxAlpha, greaterThan(150), reason: 'thick fog');
      expect(r.maxLum, lessThan(0.75), reason: 'blue-grey night, not white');
      // Lighter than the night picture under it (about 0.2), or it is lost.
      expect(r.maxLum, greaterThan(0.3), reason: 'visible on the picture');
    }
    // Only the upper coverTop part is covered; the lower part stays clear.
    expect(a.covered,
        lessThanOrEqualTo(size.width * size.height * cfg.road.fog.coverTop));
    // The drifting patches move: two moments do not look the same.
    final pa = await paintToPixels(
        tester,
        FogPainter(
            config: cfg.road.fog,
            opacity: 0.85,
            loop: const AlwaysStoppedAnimation<double>(0.1)),
        size);
    final pb = await paintToPixels(
        tester,
        FogPainter(
            config: cfg.road.fog,
            opacity: 0.85,
            loop: const AlwaysStoppedAnimation<double>(0.2)),
        size);
    expect(pa.rgba, isNot(equals(pb.rgba)));
  });

  testWidgets('the fog layer is in the tree during the walk and is painted',
      (tester) async {
    await pumpRoad(tester, const Size(1280, 800), startAtRopes: false);
    await tester.pump(const Duration(milliseconds: 1500));
    final fog = find.byKey(const Key('road_fog'));
    expect(fog, findsOneWidget);
    final paint = tester.widget<CustomPaint>(
        find.descendant(of: fog, matching: find.byType(CustomPaint)).first);
    final painter = paint.painter! as FogPainter;
    expect(painter.paintedOpacity, greaterThan(0));
    expect(painter.paintedOpacity, lessThanOrEqualTo(0.9));
    await leaveRoad(tester);
  });

  testWidgets(
      'the dark is short and never empty: nothing waits longer than 1 s',
      (tester) async {
    final rig = await pumpRoad(tester, const Size(1280, 800), startAtRopes: false);
    int? darkAt;
    final marks = <int>[]; // when something new showed up
    var printCount = 0;
    var ghostSeen = false;
    var bubbleSeen = false;
    var ropesSeen = false;
    bool shown(Finder f) => f.evaluate().isNotEmpty;
    for (var t = 0; t < 40000 && !ropesSeen; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      if (darkAt == null &&
          rig.sounds.any((p) => p.endsWith('candle_out.mp3'))) {
        darkAt = t;
      }
      if (darkAt == null) continue;
      final now = t - darkAt;
      if (!ghostSeen && shown(find.byKey(const Key('road_ghost')))) {
        ghostSeen = true;
        marks.add(now);
      }
      if (!bubbleSeen &&
          shown(find.byWidgetPredicate((w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('bubble_rect_')))) {
        bubbleSeen = true;
        marks.add(now);
      }
      final prints = find.byKey(const Key('road_handprints'));
      if (shown(prints)) {
        final n = (tester.widget<CustomPaint>(prints).painter!
                as GlowPrintsPainter)
            .prints
            .length;
        if (n > printCount) {
          printCount = n;
          marks.add(now);
        }
      }
      if (shown(find.byKey(const Key('road_ropes')))) {
        ropesSeen = true;
        marks.add(now);
      }
    }
    expect(darkAt, isNotNull);
    expect(ropesSeen, isTrue);
    expect(ghostSeen && bubbleSeen, isTrue);
    expect(printCount, greaterThanOrEqualTo(4));
    expect(marks.first, lessThan(300), reason: 'the ghost comes at once');
    expect(marks.last, lessThanOrEqualTo(8000), reason: 'dark is about 7 s');
    for (var i = 1; i < marks.length; i++) {
      expect(marks[i] - marks[i - 1], lessThanOrEqualTo(1100),
          reason: 'empty gap before mark $i: $marks');
    }
    expect(find.byKey(RopeStage.hintKey), findsOneWidget);
    // The life of the dark is still there, softer, under the ropes.
    expect(find.byKey(const Key('road_dark_life')), findsOneWidget);
    await leaveRoad(tester);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('config: dark of at most 8 s, no gap over 1 s, any hand print plan', () {
    final cfg = _realConfig();
    final worst = DarkTimeline.worstCase(cfg.dark);
    expect(worst.ropesAtMs, lessThanOrEqualTo(8000));
    expect(worst.ropesAtMs, greaterThanOrEqualTo(6000));
    expect(worst.maxGapMs, lessThanOrEqualTo(1000));
    final h = cfg.dark.handPrints;
    for (var seed = 0; seed < 50; seed++) {
      final plan = HandPrintPlan.make(
          Random(seed),
          [for (final p in h.left) Offset(p.x, p.y)],
          [for (final p in h.right) Offset(p.x, p.y)],
          h);
      final line = DarkTimeline.fromPlan(cfg.dark, plan);
      expect(line.ropesAtMs, lessThanOrEqualTo(8000));
      expect(line.maxGapMs, lessThanOrEqualTo(1000));
    }
    // The ghost (3 s) and the apprentice's line are inside that time.
    expect(cfg.dark.ghost.seconds * 1000, lessThan(worst.ropesAtMs));
    expect(cfg.dark.apprenticeAtMs, lessThan(cfg.dark.handPrintsAtMs));
  });

  test('eyes: a new pair every 1.5-2.5 s, at most 3 at once, closing again', () {
    final life = _realConfig().dark.life;
    final s = EyeSchedule(Random(5), life);
    var maxAtOnce = 0;
    for (var t = 0; t <= 60000; t += 50) {
      s.advance(t);
      maxAtOnce = max(maxAtOnce, s.pairs.length);
      for (final p in s.pairs) {
        expect(p.x, inInclusiveRange(0.1, 0.9));
      }
    }
    expect(maxAtOnce, lessThanOrEqualTo(3));
    expect(maxAtOnce, greaterThanOrEqualTo(2));
    final starts = [for (final p in s.history) p.startMs];
    expect(starts.length, greaterThan(20));
    for (var i = 1; i < starts.length; i++) {
      final gap = starts[i] - starts[i - 1];
      expect(gap, inInclusiveRange(life.eyeNewMinMs, life.eyeNewMaxMs));
    }
    final p = s.history.first;
    expect(EyeSchedule.openness(p, p.startMs), 0);
    expect(EyeSchedule.openness(p, p.startMs + p.lifeMs ~/ 4), 1);
    expect(EyeSchedule.openness(p, p.startMs + p.lifeMs ~/ 2), lessThan(1));
    expect(EyeSchedule.openness(p, p.startMs + p.lifeMs), 0);
  });
}
