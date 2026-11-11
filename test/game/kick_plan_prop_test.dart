import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/game/kick_plan.dart';

import '../helpers/prop_test.dart';
import '../helpers/wizard_config_gen.dart';

/// A valid yagaKick section with every number drawn inside its rule.
YagaKickCfg _cfg(Gen g) {
  final m = copyJson(realWizardJson())['yagaKick'] as Map<String, dynamic>;
  m['tiltMs'] = g.intInRange(200, 500);
  m['thumpMs'] = g.intInRange(100, 400);
  m['joltMs'] = g.intInRange(100, 400);
  m['joltPx'] = g.intInRange(1, 40);
  m['bonkMs'] = g.intInRange(200, 500);
  m['stars'] = g.intInRange(5, 8);
  m['tumbleMs'] = g.intInRange(400, 1000);
  return YagaKickCfg(m);
}

void main() {
  // Feature: wizard-road, Property 18: The Yaga_Kick timeline
  propTest('P18 kick timeline', (r) {
    final g = Gen(r);
    final cfg = _cfg(g);
    final t = KickTimeline.make(r, cfg);
    final order = [t.tilt, t.thump, t.jolt, t.bonk, t.tumble];
    expect(order.first.startMs, 0);
    for (var i = 0; i < order.length; i++) {
      expect(order[i].durationMs, greaterThan(0));
      if (i > 0) expect(order[i].startMs, order[i - 1].endMs);
    }
    expect(t.tilt.durationMs, inInclusiveRange(200, 500));
    expect(t.jolt.durationMs, lessThanOrEqualTo(400));
    expect(t.starCount, inInclusiveRange(5, 8));
    expect(t.totalMs, lessThanOrEqualTo(3000));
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
