// CatEyes: the three looks, the change within 300 ms, the place on the
// picture under the cover transform, and the pixels of each look.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/hut_hit.dart' show PictureMap;
import 'package:hex_and_herb/game/hut_steps.dart' show CatEyesCfg;
import 'package:hex_and_herb/widgets/dark_life.dart' show kEyesGreen, kEyesYellow;
import 'package:hex_and_herb/widgets/play/cat_eyes.dart';

import '../../helpers/paint_probe.dart';

typedef _Px = ({Uint8List rgba, int width, int height});

const _pic = Size(1536, 719);
const _cfg = CatEyesCfg();

Widget _app(CatEyesState s, {Size screen = const Size(1280, 800)}) {
  final map = PictureMap(screen, Alignment.center, _pic);
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(size: screen),
      child: Stack(children: [
        Positioned.fill(child: CatEyes(map: map, cfg: _cfg, state: s)),
      ]),
    ),
  );
}

CatEyesPainter _painter(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((c) => c.painter)
    .whereType<CatEyesPainter>()
    .single;

void main() {
  testWidgets('a pointer over a new bundle changes the look within 300 ms',
      (tester) async {
    await tester.pumpWidget(_app(CatEyesState.normal));
    expect(_painter(tester).look().color, kEyesYellow);
    await tester.pumpWidget(_app(CatEyesState.pleased));
    await tester.pump(const Duration(milliseconds: 300));
    final l = _painter(tester).look();
    expect(l.color, kEyesGreen);
    expect(l.glow, greaterThan(CatLook.normal.glow));
    await tester.pumpWidget(_app(CatEyesState.wary));
    await tester.pump(const Duration(milliseconds: 300));
    final w = _painter(tester).look();
    expect(w.height, lessThan(CatLook.normal.height));
    expect(w.away, greaterThan(0));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the normal look is back within 300 ms', (tester) async {
    await tester.pumpWidget(_app(CatEyesState.pleased));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(_app(CatEyesState.normal));
    await tester.pump(const Duration(milliseconds: 300));
    final l = _painter(tester).look();
    expect(l.color, CatLook.normal.color);
    expect(l.glow, closeTo(CatLook.normal.glow, 1e-9));
    expect(l.height, closeTo(CatLook.normal.height, 1e-9));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the change is a blend, not a jump', (tester) async {
    await tester.pumpWidget(_app(CatEyesState.normal));
    await tester.pumpWidget(_app(CatEyesState.pleased));
    await tester.pump(const Duration(milliseconds: 100));
    final g = _painter(tester).look().glow;
    expect(g, greaterThan(CatLook.normal.glow));
    expect(g, lessThan(CatLook.pleased.glow));
    await tester.pumpWidget(const SizedBox());
  });

  test('the eyes sit on the painted ones under the cover transform', () {
    for (final screen in const [Size(1280, 800), Size(390, 844)]) {
      final map = PictureMap(screen, Alignment.center, _pic);
      final (l, r) = CatEyes.eyeCentres(map, _cfg);
      final s = screen.width / _pic.width > screen.height / _pic.height
          ? screen.width / _pic.width
          : screen.height / _pic.height;
      final ox = (screen.width - _pic.width * s) / 2;
      final oy = (screen.height - _pic.height * s) / 2;
      expect(l.dx, closeTo(ox + 1079 * s, 1e-6));
      expect(l.dy, closeTo(oy + 160 * s, 1e-6));
      expect(r.dx - l.dx, closeTo(10 * s, 1e-6));
      expect(r.dy, l.dy);
    }
    // The picture glides: the eyes move with it.
    final a = CatEyes.eyeCentres(
        PictureMap(const Size(390, 844), const Alignment(-1, 0), _pic), _cfg);
    final b = CatEyes.eyeCentres(
        PictureMap(const Size(390, 844), const Alignment(1, 0), _pic), _cfg);
    expect(a.$1.dx, greaterThan(b.$1.dx));
  });

  testWidgets('eyes blink on the EyePair curve while calm, stay open otherwise',
      (tester) async {
    await tester.pumpWidget(_app(CatEyesState.normal));
    final p = _painter(tester);
    // At the start of the cycle the curve has the eyes closed (a sliver).
    expect(p.openness(), closeTo(0.15, 1e-6));
    await tester.pump(const Duration(milliseconds: 3000));
    expect(p.openness(), closeTo(1.0, 1e-6));
    await tester.pumpWidget(_app(CatEyesState.wary));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(_painter(tester).openness(), 1.0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('it never takes taps', (tester) async {
    var taps = 0;
    final map = PictureMap(const Size(800, 600), Alignment.center, _pic);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: [
        Positioned.fill(
          child: GestureDetector(
              behavior: HitTestBehavior.opaque, onTap: () => taps++),
        ),
        Positioned.fill(
            child: CatEyes(map: map, cfg: _cfg, state: CatEyesState.pleased)),
      ]),
    ));
    final (left, _) = CatEyes.eyeCentres(map, _cfg);
    await tester.tapAt(left);
    expect(taps, 1);
    await tester.pumpWidget(const SizedBox());
  });

  group('pixels', () {
    // A small picture so the eyes are big on the canvas (scale 4, radius 12).
    const cfg = CatEyesCfg(
        x: 20, y: 20, gap: 10, radius: 3, imageW: 100, imageH: 50);
    final map =
        PictureMap(const Size(400, 200), Alignment.center, const Size(100, 50));

    CatEyesPainter painter(CatLook look, {double away = 1}) => CatEyesPainter(
          map: map,
          cfg: cfg,
          look: () => look,
          calm: () => 0,
          cycle: const AlwaysStoppedAnimation<double>(0.5),
          cycleMs: 8000,
          awayDir: away,
          repaint: const AlwaysStoppedAnimation<double>(0),
        );

    Future<_Px> shot(
            WidgetTester t, CatEyesPainter p) async =>
        paintToPixels(t, p, const Size(400, 200));

    List<int> at(_Px px, int x, int y) {
      final i = (y * px.width + x) * 4;
      return px.rgba.sublist(i, i + 4);
    }

    // Left eye centre on the canvas, and a point inside the eye off the slit.
    const cx = 80, cy = 80, off = 10;

    testWidgets('pleased is green, normal is yellow', (tester) async {
      final green = at(await shot(tester, painter(CatLook.pleased)), cx + off, cy);
      expect(green[1], greaterThan(green[0]));
      final yellow = at(await shot(tester, painter(CatLook.normal)), cx + off, cy);
      expect(yellow[0], greaterThan(yellow[1]));
    });

    testWidgets('wary is narrower than normal, pleased is wider', (tester) async {
      Future<int> rows(CatLook look) async {
        final px = await shot(tester, painter(look));
        var n = 0;
        for (var y = 0; y < 200; y++) {
          if (at(px, cx + off, y)[3] > 200) n++;
        }
        return n;
      }

      final normal = await rows(CatLook.normal);
      final wary = await rows(CatLook.wary);
      final pleased = await rows(CatLook.pleased);
      expect(wary, lessThan(normal * 0.6));
      expect(pleased, greaterThan(normal));
    });

    testWidgets('wary slides the pupil away from the pointer', (tester) async {
      // Normal: the dark slit is at the centre.
      final n = at(await shot(tester, painter(CatLook.normal)), cx, cy);
      expect(n[0], lessThan(80));
      // Wary: the slit moved to the right (away = 1), the centre is lit.
      final right = await shot(tester, painter(CatLook.wary, away: 1));
      expect(at(right, cx, cy)[0], greaterThan(200));
      // The other direction moves it to the left.
      final left = await shot(tester, painter(CatLook.wary, away: -1));
      expect(at(left, cx, cy)[0], greaterThan(200));
      expect(at(right, cx + 8, cy)[0], lessThan(at(left, cx + 8, cy)[0]));
    });
  });
}
