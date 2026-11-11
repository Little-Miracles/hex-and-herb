import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/game/star_layout.dart';

import '../helpers/prop_test.dart';
import '../helpers/wizard_config_gen.dart';

void _check(Size screen, double topInset, double wordH, double hintH,
    double candleW, double candleH, WizardRoadConfig config) {
  final name = sceneLayoutFor(screen.width / screen.height).name;
  final star = config.starSpace;
  final res = StarLayout.compute(
    screen: screen,
    topInset: topInset,
    cfg: star.layout(name),
    hintTop: star.hintTop,
    wordHeight: wordH,
    hintHeight: hintH,
    candleWidth: candleW,
    candleHeight: candleH,
  );
  const eps = 1e-6;
  final all = <String, Rect>{
    for (var i = 0; i < 3; i++) 'gate$i': res.gates[i],
    for (var i = 0; i < 3; i++) 'word$i': res.words[i],
    'hint': res.hint,
    'candle': res.candle,
  };
  expect(res.gates, hasLength(3));
  expect(res.words, hasLength(3));
  expect(res.hits, hasLength(3));
  final why = '$screen layout $name';
  all.forEach((k, r) {
    expect(r.left, greaterThanOrEqualTo(-eps), reason: '$k left, $why');
    expect(r.top, greaterThanOrEqualTo(topInset - eps), reason: '$k top, $why');
    expect(r.right, lessThanOrEqualTo(screen.width + eps),
        reason: '$k right, $why');
    expect(r.bottom, lessThanOrEqualTo(screen.height + eps),
        reason: '$k bottom, $why');
  });
  final keys = all.keys.toList();
  for (var i = 0; i < keys.length; i++) {
    for (var j = i + 1; j < keys.length; j++) {
      final a = all[keys[i]]!.deflate(eps);
      final b = all[keys[j]]!;
      expect(a.overlaps(b), isFalse,
          reason: '${keys[i]} overlaps ${keys[j]}, $why');
    }
  }
  for (var i = 0; i < 3; i++) {
    final hit = res.hits[i];
    expect(hit.width, greaterThanOrEqualTo(kMinHoldSide - eps), reason: why);
    expect(hit.height, greaterThanOrEqualTo(kMinHoldSide - eps), reason: why);
    expect(hit.left, greaterThanOrEqualTo(-eps), reason: why);
    expect(hit.right, lessThanOrEqualTo(screen.width + eps), reason: why);
    expect(hit.top, greaterThanOrEqualTo(-eps), reason: why);
    expect(hit.bottom, lessThanOrEqualTo(screen.height + eps), reason: why);
    expect(hit.contains(res.gates[i].center), isTrue, reason: why);
    if (i > 0) {
      expect(res.hits[i - 1].deflate(eps).overlaps(hit), isFalse, reason: why);
    }
  }
}

void main() {
  final config = WizardRoadConfig.parse(jsonEncode(realWizardJson())).config!;

  // Feature: wizard-road, Property 11: The star layout always fits
  propTest('P11 star layout always fits', (r) {
    final g = Gen(r);
    final height = g.doubleInRange(320, 1200);
    final ratio = g.doubleInRange(9 / 19.5, 19.5 / 9);
    _check(
      Size(height * ratio, height),
      54 + g.doubleInRange(0, 40),
      g.doubleInRange(20, 44),
      g.doubleInRange(16, 60),
      g.doubleInRange(12, 30),
      g.doubleInRange(24, 48),
      config,
    );
  }, iterations: 300);

  test('P11 fixed sizes 360x640 and 1280x800', () {
    _check(const Size(360, 640), 54, 30, 40, 20, 40, config);
    _check(const Size(1280, 800), 54, 30, 40, 20, 40, config);
  });
}
