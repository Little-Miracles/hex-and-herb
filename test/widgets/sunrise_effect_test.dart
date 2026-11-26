import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/widgets/sunrise_effect.dart';

void main() {
  test('the sunrise is 1.5 s up, 0.7 s hold, 1 s down', () {
    expect(Sunrise.totalMs, 3200);
    expect(Sunrise.peak * Sunrise.totalMs, closeTo(1500, 0.001));
    expect(Sunrise.holdEnd * Sunrise.totalMs, closeTo(2200, 0.001));
  });

  test('at the peak the bloom hides the swap; the disc fades last', () {
    final start = Sunrise.levels(0);
    expect(start.disc + start.rays + start.glow + start.bloom, 0);
    final peak = Sunrise.levels(Sunrise.peak);
    expect(peak.bloom, 1);
    expect(peak.disc, 1);
    expect(peak.rise, 1);
    final holdEnd = Sunrise.levels(Sunrise.holdEnd);
    expect(holdEnd.bloom, 1, reason: 'still bright when the fade starts');
    final late = Sunrise.levels(0.95);
    expect(late.bloom, 0);
    expect(late.rays, 0);
    expect(late.glow, 0);
    expect(late.disc, greaterThan(0), reason: 'the disc is last to go');
    expect(Sunrise.levels(1).disc, 0);
  });
}
