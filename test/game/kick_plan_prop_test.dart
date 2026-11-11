import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/game/kick_plan.dart';

import '../helpers/prop_test.dart';
import '../helpers/wizard_config_gen.dart';

/// A valid yagaKick section with every number drawn inside its rule.
YagaKickCfg _cfg(Gen g) {
  final m = copyJson(realWizardJson())['yagaKick'] as Map<String, dynamic>;
  m['joltMs'] = g.intInRange(100, 400);
  m['joltPx'] = g.intInRange(1, 40);
  m['bamMs'] = g.intInRange(400, 900);
  m['popMs'] = g.intInRange(150, 350);
  m['flashes'] = g.intInRange(3, 4);
  m['flashMs'] = g.intInRange(30, 100);
  m['rays'] = g.intInRange(10, 24);
  m['tumbleMs'] = g.intInRange(400, 1000);
  final frames = (m['baba'] as Map<String, dynamic>)['frames'] as Map<String, dynamic>;
  frames['count'] = g.intInRange(2, 80);
  frames['fps'] = g.intInRange(1, 30);
  return YagaKickCfg(m);
}

void main() {
  // Feature: wizard-road, Property 18: The Yaga_Kick timeline
  propTest('P18 kick timeline: swing, then BAM with the jolt, then tumble',
      (r) {
    final g = Gen(r);
    final cfg = _cfg(g);
    final t = KickTimeline.make(r, cfg);
    final order = [t.swing, t.bam, t.tumble];
    expect(order.first.startMs, 0);
    for (var i = 0; i < order.length; i++) {
      expect(order[i].durationMs, greaterThan(0));
      if (i > 0) expect(order[i].startMs, order[i - 1].endMs);
    }
    // The swing ends when the last frame appears.
    final b = cfg.baba;
    expect(t.swing.endMs, ((b.frameCount - 1) * 1000 / b.fps).round());
    // The jolt starts with the hit and stays inside the burst.
    expect(t.jolt.startMs, t.bam.startMs);
    expect(t.jolt.endMs, lessThanOrEqualTo(t.bam.endMs));
    expect(t.popMs, lessThanOrEqualTo(t.bam.durationMs));
    // 3..4 quick white flashes, sorted, apart, inside the burst.
    expect(t.flashes.length, inInclusiveRange(3, 4));
    for (var i = 0; i < t.flashes.length; i++) {
      final f = t.flashes[i];
      expect(f.startMs, greaterThanOrEqualTo(t.bam.startMs));
      expect(f.endMs, lessThanOrEqualTo(t.bam.endMs));
      expect(f.durationMs, greaterThan(0));
      if (i > 0) expect(f.startMs, greaterThanOrEqualTo(t.flashes[i - 1].endMs));
    }
    expect(t.totalMs, t.tumble.endMs);
  });

  test('the real config: 37 frames at 12 fps, frame 37 at 3 s', () {
    final cfg = WizardRoadConfig.fromJson(realWizardJson()).config!.yagaKick;
    final t = KickTimeline.make(Random(1), cfg);
    expect(cfg.baba.frameCount, 37);
    expect(cfg.baba.fps, 12);
    expect(t.swing.endMs, 3000);
    expect(swingFrameAt(0, 12, 37), 0);
    expect(swingFrameAt(2999, 12, 37), 35);
    expect(swingFrameAt(3000, 12, 37), 36);
    expect(swingFrameAt(99999, 12, 37), 36, reason: 'stays on frame 37');
    expect(cfg.baba.bamAnchor.x, 0.75);
    expect(cfg.baba.bamAnchor.y, 0.52);
  });

  // Feature: wizard-road, Property 28: The burst pops 0 -> 1.2 -> 1
  propTest('P28 pop scale: 0, overshoot to 1.2, settle at 1', (r) {
    final g = Gen(r);
    final pop = g.intInRange(150, 350);
    expect(popScale(0, pop), 0);
    expect(popScale(pop, pop), 1);
    expect(popScale(pop + 500, pop), 1);
    var peak = 0.0;
    for (var ms = 0; ms <= pop; ms++) {
      final v = popScale(ms, pop);
      expect(v, inInclusiveRange(0.0, 1.2 + 1e-9));
      if (v > peak) peak = v;
    }
    expect(peak, closeTo(1.2, 0.02));
  });

  // Feature: wizard-road, Property 29: The rays differ in length
  propTest('P29 burst rays have different lengths', (r) {
    final g = Gen(r);
    final count = g.intInRange(10, 24);
    final seed = r.nextInt(1 << 30);
    final lengths = burstRayLengths(seed, count);
    expect(lengths, hasLength(count));
    for (final l in lengths) {
      expect(l, inInclusiveRange(0.55, 1.0));
    }
    expect(lengths.toSet().length, greaterThan(count ~/ 2));
    for (var i = 1; i < count; i++) {
      expect(lengths[i], isNot(lengths[i - 1]));
    }
    expect(burstRayLengths(seed, count), lengths, reason: 'same seed, same star');
  });

  // Feature: wizard-road, Property 19: The jolt stays inside its amplitude and ends at zero
  propTest('P19 jolt stays inside its amplitude and ends at zero', (r) {
    final g = Gen(r);
    final joltMs = g.intInRange(1, 400);
    final amp = g.doubleInRange(1, 40);
    final seed = r.nextInt(1 << 30);
    for (var i = 0; i < 40; i++) {
      final ms = g.intInRange(-100, 700);
      final o = joltOffset(ms, joltMs, amp, seed);
      expect(o.dx.abs(), lessThanOrEqualTo(amp));
      expect(o.dy.abs(), lessThanOrEqualTo(amp));
      if (ms < 0 || ms >= joltMs) expect(o, Offset.zero);
    }
    expect(joltOffset(joltMs, joltMs, amp, seed), Offset.zero);
    expect(joltOffset(-1, joltMs, amp, seed), Offset.zero);
  });
}
