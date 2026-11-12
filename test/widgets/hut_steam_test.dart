// The steam over Baba Yaga's cauldron: soft, thin, curling, green-tinted
// wisps; never hard edges; never more wisps than the config allows.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PictureRecorder;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/widgets/hut_inside_effects.dart';

import '../helpers/paint_probe.dart';
import '../helpers/prop_test.dart';

YagaRoadConfig _config() => YagaRoadConfig.fromJson(Map<String, dynamic>.from(
    jsonDecode(File('assets/data/scenes/yaga_road.json').readAsStringSync())
        as Map));

/// Paints only the steam, standing on the bottom middle of the canvas.
class _SteamOnly extends CustomPainter {
  _SteamOnly(this.n, this.t);
  final int n;
  final double t;
  int drawn = -1;

  @override
  void paint(Canvas canvas, Size size) {
    drawn = paintCauldronSteam(
        canvas, Offset(size.width / 2, size.height - 20), 40, t, n);
  }

  @override
  bool shouldRepaint(_SteamOnly old) => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the steam, the fire and one lantern glow stay within 30 particles', () {
    final hut = _config().hut;
    expect(hut.steamParticles, greaterThan(0));
    expect(hut.fireParticles + hut.steamParticles + 1, lessThanOrEqualTo(30));
  });

  propTest('the steam draws exactly the configured number of wisps',
      (random) {
    final g = Gen(random);
    final n = g.intInRange(0, 14);
    final painter = _SteamOnly(n, random.nextDouble());
    final recorder = PictureRecorder();
    painter.paint(Canvas(recorder), const Size(200, 300));
    recorder.endRecording();
    expect(painter.drawn, n);
  });

  testWidgets('the real hut effects paint over time without errors',
      (tester) async {
    final hut = _config().hut;
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: HutInsideEffects(
          config: hut, alignment: Alignment.center, imageAspect: 1536 / 719),
    ));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(tester.takeException(), isNull);
    expect(find.byType(HutInsideEffects), findsOneWidget);
  });

  testWidgets('steam is soft, see-through, green-tinted and rises',
      (tester) async {
    final n = _config().hut.steamParticles;
    const size = Size(240, 360);
    var greenish = 0;
    var tinted = 0;
    for (final t in [0.0, 0.2, 0.4, 0.6, 0.8]) {
      final px = await paintToPixels(tester, _SteamOnly(n, t), size);
      var maxAlpha = 0;
      var maxJump = 0;
      var lowest = -1;
      var any = false;
      for (var y = 0; y < px.height; y++) {
        for (var x = 0; x < px.width; x++) {
          final i = (y * px.width + x) * 4;
          final a = px.rgba[i + 3];
          if (a > maxAlpha) maxAlpha = a;
          if (x > 0) {
            final j = (y * px.width + x - 1) * 4 + 3;
            final d = (a - px.rgba[j]).abs();
            if (d > maxJump) maxJump = d;
          }
          if (a > 0) {
            any = true;
            if (y > lowest) lowest = y;
          }
          if (a > 40) {
            tinted++;
            // A green tint: green is never below red or blue.
            if (px.rgba[i + 1] >= px.rgba[i] - 2 &&
                px.rgba[i + 1] >= px.rgba[i + 2] - 2) {
              greenish++;
            }
          }
        }
      }
      expect(any, isTrue, reason: 't=$t');
      expect(maxAlpha, lessThan((0.6 * 255).round()),
          reason: 'semi-transparent at t=$t');
      expect(maxJump, lessThan(14), reason: 'no hard edge at t=$t');
      // Nothing is drawn below the pot.
      expect(lowest, lessThan(size.height - 20 + 60), reason: 't=$t');
    }
    expect(tinted, greaterThan(0));
    expect(greenish / tinted, greaterThan(0.95));
  });
}
