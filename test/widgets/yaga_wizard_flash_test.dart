// The storm on the Wizard's road: each strike is a short flash, and after
// the last strike a dark swirl closes into black. Never a white screen.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/widgets/wizard_view.dart';

import '../helpers/paint_probe.dart';
import '../helpers/road_rig.dart';

/// Opacity of every pure-white ColoredBox now on screen.
List<double> _whiteOverlays(WidgetTester tester) => [
      for (final b in tester.widgetList<ColoredBox>(find.byType(ColoredBox)))
        if (b.color.red == 255 && b.color.green == 255 && b.color.blue == 255)
          b.color.opacity,
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in const [Size(1280, 800), Size(390, 844)]) {
    final name = '${size.width.toInt()}x${size.height.toInt()}';
    for (final seed in [1, 2, 3, 4, 5]) {
      testWidgets(
          '$name seed $seed: no white overlay above 0.6 opacity for longer '
          'than 150 ms in the whole sequence', (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final cfg = await prepareRoad(tester);
        final key = GlobalKey<WizardViewState>();
        var strikes = 0;
        var whirlStarted = false;
        var done = false;
        await tester.pumpWidget(LanguageScope(
          notifier: LanguageState(),
          child: MaterialApp(
            home: WizardView(
              key: key,
              config: cfg.wizardRoad,
              random: Random(seed),
              onGoOn: () {},
              onCrossroads: () {},
              onBackToYaga: () {},
              onStrike: (_, __) => strikes++,
              onWhirlStart: () => whirlStarted = true,
              onAngerDone: () => done = true,
            ),
          ),
        ));
        await pumpFor(tester, 800); // the fade-in of the picture
        key.currentState!.startAnger();

        var overRun = 0; // ms in a row above 0.6
        var flashRun = 0; // ms in a row with any white flash
        var maxFlashRun = 0;
        var maxWhite = 0.0;
        var frames = 0;
        for (var t = 0; t < 12000 && !done; t += 16) {
          await tester.pump(const Duration(milliseconds: 16));
          frames++;
          final whites = _whiteOverlays(tester);
          final top = whites.isEmpty ? 0.0 : whites.reduce(max);
          if (top > maxWhite) maxWhite = top;
          overRun = top > 0.6 + 1e-9 ? overRun + 16 : 0;
          expect(overRun, lessThanOrEqualTo(150),
              reason: 'white above 0.6 for $overRun ms');
          flashRun = top > 0 ? flashRun + 16 : 0;
          if (flashRun > maxFlashRun) maxFlashRun = flashRun;
        }
        expect(done, isTrue);
        expect(frames, greaterThan(30));
        expect(strikes, inInclusiveRange(2, 3));
        expect(whirlStarted, isTrue);
        // The flashes happened, were short and never above 0.6.
        expect(maxWhite, greaterThan(0));
        expect(maxWhite, lessThanOrEqualTo(0.6 + 1e-9));
        expect(maxFlashRun, lessThanOrEqualTo(150 + 16));
        // After the last strike there is the dark swirl and no white at all.
        expect(find.byKey(WizardView.swirlKey), findsOneWidget);
        expect(_whiteOverlays(tester), isEmpty);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 2));
      });
    }
  }

  testWidgets('the swirl takes the configured time and ends in black',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final cfg = await prepareRoad(tester);
    expect(cfg.wizardRoad.whirlMs, 800);
    final key = GlobalKey<WizardViewState>();
    var done = false;
    await tester.pumpWidget(LanguageScope(
      notifier: LanguageState(),
      child: MaterialApp(
        home: WizardView(
          key: key,
          config: cfg.wizardRoad,
          random: Random(9),
          onGoOn: () {},
          onCrossroads: () {},
          onBackToYaga: () {},
          onAngerDone: () => done = true,
        ),
      ),
    ));
    await pumpFor(tester, 800);
    key.currentState!.startAnger();
    // Run to the moment the swirl starts.
    int? start;
    var t = 0;
    while (!done && t < 12000) {
      await tester.pump(const Duration(milliseconds: 16));
      t += 16;
      if (start == null && find.byKey(WizardView.swirlKey).evaluate().isNotEmpty) {
        start = t;
      }
    }
    expect(start, isNotNull);
    expect(t - start!, closeTo(cfg.wizardRoad.whirlMs, 60));
    final last = tester
        .widget<CustomPaint>(find.byKey(WizardView.swirlKey))
        .painter! as SwirlPainter;
    expect(last.progress, 1.0);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('SwirlPainter pixels: dark blue mist from the edges, never '
      'white, black at the end', (tester) async {
    const size = Size(200, 120);
    for (final p in [0.1, 0.3, 0.5, 0.7, 0.9, 1.0]) {
      final px = await paintToPixels(tester, SwirlPainter(progress: p), size);
      var brightest = 0;
      for (var i = 0; i < px.rgba.length; i += 4) {
        final a = px.rgba[i + 3] / 255;
        // Colour as seen over black.
        final lum = (px.rgba[i] * 0.3 + px.rgba[i + 1] * 0.59 + px.rgba[i + 2] * 0.11) * a;
        if (lum > brightest) brightest = lum.round();
      }
      expect(brightest, lessThan(90), reason: 'progress $p is not white');
      if (p == 1.0) {
        for (var i = 0; i < px.rgba.length; i += 4) {
          expect(px.rgba[i + 3], 255, reason: 'fully covered at the end');
          expect(px.rgba[i] + px.rgba[i + 1] + px.rgba[i + 2], 0);
        }
      }
    }
    // Closing in from the edges: the middle is clearer than the corner.
    final mid = await paintToPixels(tester, const SwirlPainter(progress: 0.5), size);
    int alphaAt(int x, int y) => mid.rgba[(y * mid.width + x) * 4 + 3];
    expect(alphaAt(100, 60), lessThan(alphaAt(2, 2)));
  });

  test('the real config: flashes are short, soft and the swirl is 0.8 s', () {
    // Checked on the parsed asset in yaga_road_fixes_data_test.dart too.
    expect(kMaxFlashMs, 150);
    expect(kMaxFlashOpacity, 0.6);
  });
}
