// Things stand where the picture says: every jar's foot is the picture pixel
// of its spot (same transform as the picture), its height scales with the
// picture, and the code-drawn bundles hang from the beam.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/hut_hit.dart';
import 'package:hex_and_herb/game/jar_placement.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/yaga_kitchen.dart';
import 'package:hex_and_herb/screens/yaga_hut_screen.dart';
import 'package:hex_and_herb/widgets/hut_spots.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/road_rig.dart';

void main() {
  const sizes = [Size(390, 844), Size(820, 1180), Size(1280, 800)];
  for (final size in sizes) {
    for (final glideDone in [false, true]) {
      testWidgets(
          'jars and bundles stand on the picture at ${size.width.toInt()}x'
          '${size.height.toInt()}, glide ${glideDone ? 'end' : 'start'}',
          (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final road = await prepareRoad(tester);
        final kc = kitchenConfig();
        final decoys = kc.decoyJars;
        var n = 0;
        final placement = JarPlacement(
            {for (final s in kc.jarSpots) s.id: decoys[n++].item},
            [for (var i = 0; i < 8; i++) decoys[n++]]);
        await tester.pumpWidget(LanguageScope(
          notifier: LanguageState(),
          child: AudioStateScope(
            notifier: AudioState(),
            child: MaterialApp(
              home: YagaHutScreen(
                  config: road,
                  kitchen: kc,
                  game: KitchenGame(kc, MemoryKitchenLedger(10)),
                  random: Random(1),
                  placement: placement),
            ),
          ),
        ));
        await tester.pump();
        if (glideDone) await pumpFor(tester, road.hut.glideMs + 300);
        final image = tester.widget<Image>(find.byKey(const Key('hut_picture')));
        final map = PictureMap(
            size, image.alignment.resolve(TextDirection.ltr), kc.picture);

        for (final spot in kc.jarSpots) {
          final r = tester.getRect(find.byKey(JarSpotsLayer.spotKey(spot.id)));
          final foot = map.toScreen(spot.foot);
          expect((r.bottomCenter - foot).distance, lessThan(1.0),
              reason: 'foot of ${spot.id}');
          expect(r.height, closeTo(spot.height * map.scale, 1.0),
              reason: 'height of ${spot.id}');
        }

        // The drawn bundles hang from the beam.
        for (final h in kc.herbs.where((h) => h.drawn != null)) {
          final box = tester.renderObject<RenderBox>(find.byKey(ValueKey('sway_${h.id}')));
          final top = box.localToGlobal(Offset(box.size.width / 2, 0));
          final want = map.toScreen(
              Offset(h.rect.center.dx, kc.beamY(h.rect.center.dx)));
          expect((top.dy - want.dy).abs(), lessThan(6 * map.scale),
              reason: 'string top of ${h.id}');
        }
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 10));
      });
    }
  }
}
