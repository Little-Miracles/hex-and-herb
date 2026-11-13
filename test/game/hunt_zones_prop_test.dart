// Property tests for which hunt zone a tap reaches (pure Dart).
import 'dart:ui';

import 'package:flutter/widgets.dart' show Alignment;
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/hunt_zones.dart';
import 'package:hex_and_herb/game/hut_hit.dart';
import 'package:hex_and_herb/game/hut_steps.dart';

import '../helpers/prop_test.dart';

void main() {
  final zones = HuntZones(HuntConfig.forTesting().zones);
  const picture = Size(1536, 719);

  PictureMap randomMap(Gen gen) => PictureMap(
        Size(gen.doubleInRange(390, 2000), gen.doubleInRange(600, 1000)),
        Alignment(gen.doubleInRange(-1, 1), 0),
        picture,
      );

  // Feature: play-clear, Property 9: A tap reaches exactly one hunt zone and
  // never loses a bundle's core
  // **Validates: Requirements 9.2, 9.3, 9.6, 9.7, 9.9**
  propTest('a tap in a bundle core always reaches that bundle', (random) {
    final gen = Gen(random);
    final map = randomMap(gen);
    for (final z in zones.zones) {
      final r = map.rectToScreen(z.rect);
      final p = Offset(
        r.left + r.width * gen.doubleInRange(0.05, 0.95),
        r.top + r.height * gen.doubleInRange(0.05, 0.95),
      );
      expect(zones.pick(p, map)?.id, z.id);
    }
  }, iterations: 200);

  propTest('enlarged zones are at least 44 x 44 px on screen', (random) {
    final gen = Gen(random);
    final map = randomMap(gen);
    for (final z in zones.zones) {
      final e = zones.enlarged(z, map);
      expect(e.width, greaterThanOrEqualTo(44 - 1e-6));
      expect(e.height, greaterThanOrEqualTo(44 - 1e-6));
      expect(e.contains(map.rectToScreen(z.rect).center), isTrue);
    }
  });

  propTest('a random tap gives at most one zone, none outside every zone',
      (random) {
    final gen = Gen(random);
    final map = randomMap(gen);
    for (var i = 0; i < 20; i++) {
      final p = Offset(gen.doubleInRange(0, map.screen.width),
          gen.doubleInRange(0, map.screen.height));
      final hit = zones.pick(p, map);
      final inCore = zones.zones
          .where((z) => map.rectToScreen(z.rect).contains(p))
          .toList();
      final inEnlarged =
          zones.zones.where((z) => zones.enlarged(z, map).contains(p)).toList();
      if (inEnlarged.isEmpty) {
        expect(hit, isNull);
      } else {
        expect(hit, isNotNull);
        expect(inEnlarged.map((z) => z.id), contains(hit!.id));
      }
      if (inCore.isNotEmpty) {
        expect(inCore.map((z) => z.id), contains(hit!.id));
      }
    }
  }, iterations: 200);
}
