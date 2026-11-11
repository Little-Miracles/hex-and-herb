import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/game/lab_plans.dart';

import '../helpers/prop_test.dart';
import '../helpers/wizard_config_gen.dart';

/// A valid lab.life section: every count and range drawn inside the limits
/// the requirements give, with min <= max.
LabLifeCfg _life(Gen g) {
  final lab = copyJson(realWizardJson())['lab'] as Map<String, dynamic>;
  final m = lab['life'] as Map<String, dynamic>;

  void range(String lo, String hi, double a, double b) {
    final x = g.doubleInRange(a, b);
    final y = g.doubleInRange(a, b);
    m[lo] = x < y ? x : y;
    m[hi] = x < y ? y : x;
  }

  range('flameCycleMinSec', 'flameCycleMaxSec', 0.5, 2.0);
  range('steamRiseMinSec', 'steamRiseMaxSec', 3, 6);
  range('pumpkinCycleMinSec', 'pumpkinCycleMaxSec', 2, 4);
  (m['beam'] as Map<String, dynamic>)['sparkles'] = g.intInRange(5, 12);
  final ghosts = m['ghosts'] as Map<String, dynamic>;
  ghosts['count'] = g.intInRange(2, 3);
  final bat = m['bat'] as Map<String, dynamic>;
  final hop = m['hoppers'] as Map<String, dynamic>;
  (m['airSparkles'] as Map<String, dynamic>)['count'] = g.intInRange(10, 20);

  // Nested ranges are written key by key.
  void nested(Map<String, dynamic> n, String lo, String hi, double a, double b) {
    final x = g.doubleInRange(a, b);
    final y = g.doubleInRange(a, b);
    n[lo] = x < y ? x : y;
    n[hi] = x < y ? y : x;
  }

  nested(ghosts, 'pauseMinSec', 'pauseMaxSec', 2, 10);
  nested(ghosts, 'crossMinSec', 'crossMaxSec', 8, 20);
  nested(bat, 'everyMinSec', 'everyMaxSec', 8, 15);
  nested(bat, 'crossMinSec', 'crossMaxSec', 3, 6);
  nested(hop, 'hopMinMs', 'hopMaxMs', 400, 800);
  nested(hop, 'pauseMinSec', 'pauseMaxSec', 2, 6);
  nested(m['airSparkles'] as Map<String, dynamic>, 'driftMinSec',
      'driftMaxSec', 3, 8);
  return LabLifeCfg(m);
}

void main() {
  // Feature: wizard-road, Property 24: Bats drop one at a time, 8..15 s apart
  propTest('P24 bat flights never overlap and keep their gaps', (r) {
    final g = Gen(r);
    final cfg = _life(g);
    final plan = LabLifePlan.make(r, cfg);
    plan.bats.activeAt(10 * 60 * 1000); // plan ten minutes ahead
    final events = plan.bats.events;
    expect(events.length, greaterThan(20));
    for (var i = 0; i < events.length; i++) {
      final e = events[i];
      expect(e.index, inInclusiveRange(0, 1));
      expect(e.durationMs, inInclusiveRange(3000, 6000));
      if (i == 0) {
        expect(e.startMs, inInclusiveRange(8000, 15000));
      } else {
        final gap = e.startMs - events[i - 1].endMs;
        expect(gap, inInclusiveRange(8000, 15000));
        // Only one bat flies at a time.
        expect(e.startMs, greaterThanOrEqualTo(events[i - 1].endMs));
      }
    }
    // activeAt agrees with the list.
    for (final e in events.take(10)) {
      expect(plan.bats.activeAt(e.startMs), same(e));
      expect(plan.bats.activeAt(e.endMs - 1), same(e));
      expect(plan.bats.activeAt(e.startMs - 1), isNull);
    }
  });

  // Feature: wizard-road, Property 25: Pumpkins hop one at a time
  propTest('P25 pumpkin hops never overlap, pauses are 2..6 s', (r) {
    final g = Gen(r);
    final plan = LabLifePlan.make(r, _life(g));
    plan.hoppers.activeAt(10 * 60 * 1000);
    final events = plan.hoppers.events;
    expect(events.length, greaterThan(20));
    for (var i = 0; i < events.length; i++) {
      final e = events[i];
      expect(e.index, inInclusiveRange(0, plan.hoppers.items - 1));
      expect(e.durationMs, inInclusiveRange(400, 800));
      final before = i == 0 ? 0 : events[i - 1].endMs;
      expect(e.startMs - before, inInclusiveRange(2000, 6000));
      if (i > 0 && plan.hoppers.items > 1) {
        expect(e.index, isNot(events[i - 1].index));
      }
    }
  });

  // Feature: wizard-road, Property 26: The hop pose squashes, stretches, lands
  propTest('P26 hop pose: squash, stretch in the air, squash on landing', (r) {
    final g = Gen(r);
    final t = g.doubleInRange(0, 1);
    final p = HopPose.at(t);
    expect(p.lift, inInclusiveRange(0.0, 1.0));
    expect(p.scaleX, inInclusiveRange(0.85, 1.2));
    expect(p.scaleY, inInclusiveRange(0.79, 1.21));
    if (t < 0.2) {
      expect(p.lift, 0); // squash before the jump
      expect(p.scaleY, lessThanOrEqualTo(1.0));
    }
    if (t > 0.8) {
      expect(p.lift, 0); // squash on landing
      expect(p.scaleY, lessThanOrEqualTo(1.0));
    }
    expect(HopPose.at(0.5).scaleY, greaterThan(1.0)); // stretched in the air
    expect(HopPose.at(0.5).lift, closeTo(1, 1e-9));
    expect(HopPose.at(-0.1).lift, 0);
    expect(HopPose.at(1.1).scaleY, 1);
  });

  // Feature: wizard-road, Property 27: The jack clip loops without a jump
  propTest('P27 ping-pong frames stay in range and move one step at a time',
      (r) {
    final g = Gen(r);
    final count = g.intInRange(2, 120);
    final start = g.intInRange(0, 5000);
    var prev = pingPongIndex(start, count);
    for (var i = 1; i < 3 * count; i++) {
      final cur = pingPongIndex(start + i, count);
      expect(cur, inInclusiveRange(0, count - 1));
      expect((cur - prev).abs(), lessThanOrEqualTo(1));
      prev = cur;
    }
    expect(pingPongIndex(0, count), 0);
    expect(pingPongIndex(count - 1, count), count - 1);
    expect(pingPongIndex(count, count), count - 2 < 0 ? 0 : count - 2);
  });

  // Feature: wizard-road, Property 20: The lab life stays inside its ranges and its budget
  propTest('P20 lab life stays inside its ranges and its budget', (r) {
    final g = Gen(r);
    final plan = LabLifePlan.make(r, _life(g));

    for (final c in plan.flameCyclesMs) {
      expect(c, inInclusiveRange(500, 2000));
    }
    for (final s in plan.steam) {
      expect(s.riseMs, inInclusiveRange(3000, 6000));
    }
    expect(plan.beamSparkles, inInclusiveRange(5, 12));
    for (final c in plan.pumpkinCyclesMs) {
      expect(c, inInclusiveRange(2000, 4000));
    }
    expect(plan.ghosts.length, inInclusiveRange(2, 3));
    for (final gh in plan.ghosts) {
      expect(gh.pauseMs, inInclusiveRange(2000, 10000));
      expect(gh.crossMs, inInclusiveRange(8000, 20000));
    }
    expect(plan.bats.items, 2);
    expect(plan.hoppers.items, inInclusiveRange(2, 3));
    expect(plan.jackStartFrames, hasLength(plan.hoppers.items));
    for (final f in plan.jackStartFrames) {
      expect(f, inInclusiveRange(0, 69));
    }
    expect(plan.airSparkles.length, inInclusiveRange(10, 20));
    for (final a in plan.airSparkles) {
      expect(a.driftMs, inInclusiveRange(3000, 8000));
    }
    expect(plan.animatedItems, lessThanOrEqualTo(60));
  });

  test('P20 the real config fits the budget', () {
    final cfg = WizardRoadConfig.fromJson(realWizardJson()).config!;
    final plan = LabLifePlan.make(Random(1), cfg.lab.life);
    expect(plan.animatedItems, cfg.lab.life.animatedItems);
    expect(plan.animatedItems, lessThanOrEqualTo(60));
  });

  // Feature: wizard-road, Property 21: The lab introduction timeline
  propTest('P21 lab introduction timeline', (r) {
    final g = Gen(r);
    final t = LabIntroTimeline(
      mistInMs: g.intInRange(1, 500),
      wizardFadeMs: g.intInRange(800, 1200),
      mistThinMs: g.intInRange(1000, 2000),
    );
    var lastWizard = 0.0;
    for (var ms = 0; ms <= t.endMs + 200; ms += 10) {
      final w = t.wizardOpacity(ms);
      expect(w, inInclusiveRange(0.0, 1.0));
      expect(w, greaterThanOrEqualTo(lastWizard));
      lastWizard = w;
      if (ms <= t.mistInMs) expect(w, 0);
      if (ms >= t.bubbleStartMs) expect(w, 1);
    }
    // The mist is up within mistInMs and positive while it rises.
    expect(t.mistOpacity(t.mistInMs), 1);
    expect(t.mistOpacity(1), greaterThan(0));
    // The mist only thins after the Wizard has fully appeared.
    var lastMist = 1.0;
    for (var ms = t.bubbleStartMs; ms <= t.endMs + 200; ms += 10) {
      final m = t.mistOpacity(ms);
      expect(m, lessThanOrEqualTo(lastMist));
      lastMist = m;
    }
    expect(t.mistOpacity(t.endMs), 0);
    // First moment the Wizard is fully visible.
    expect(t.wizardOpacity(t.bubbleStartMs), 1);
    expect(t.wizardOpacity(t.bubbleStartMs - 1), lessThan(1));
  });

  // Feature: wizard-road, Property 22: The lab pan stays between its stops
  propTest('P22 lab pan stays between its stops', (r) {
    final g = Gen(r);
    final a = g.doubleInRange(0, 1);
    final b = g.doubleInRange(0, 1);
    final speed = g.doubleInRange(0.02, 0.5);
    final pan = LabPan(
        a: a, b: b, speedPerSec: speed, pauseMs: g.intInRange(0, 3000));
    final lo = a < b ? a : b;
    final hi = a < b ? b : a;
    var prev = pan.positionAt(0);
    expect(prev, a);
    for (var ms = 1; ms <= 60000; ms += 25) {
      final p = pan.positionAt(ms);
      expect(p, inInclusiveRange(lo - 1e-9, hi + 1e-9));
      // 25 ms apart: never faster than the speed, so no jumps.
      expect((p - prev).abs(), lessThanOrEqualTo(speed * 0.025 + 1e-9));
      prev = p;
    }

    // Drags keep the view inside 0..1; it stays where the drag ends.
    var pos = g.doubleInRange(0, 1);
    final range = g.doubleInRange(50, 1500);
    for (var i = 0; i < 40; i++) {
      pos = LabPan.dragged(pos, g.doubleInRange(-400, 400), range);
      expect(pos, inInclusiveRange(0.0, 1.0));
    }
    final end = pos;
    expect(LabPan.dragged(end, 0, range), end);
  });
}
