// HerbCutout: uniform scale from the source rectangle, the same pixels as
// that rectangle, and a labelled placeholder when the picture fails.
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/widgets/play/herb_cutout.dart';

import '../../helpers/paint_probe.dart';
import '../../helpers/quiet_fonts.dart';

/// A 100 x 50 picture: left half red, right half blue.
Future<ui.Image> _twoColours() async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(const Rect.fromLTWH(0, 0, 50, 50), Paint()..color = const Color(0xFFFF0000));
  c.drawRect(const Rect.fromLTWH(50, 0, 50, 50), Paint()..color = const Color(0xFF0000FF));
  return rec.endRecording().toImage(100, 50);
}

Widget _app(Widget child) => LanguageScope(
      notifier: LanguageState(),
      child: MaterialApp(home: Scaffold(body: Center(child: child))),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  const src = Rect.fromLTWH(10, 5, 20, 40);

  test('fitted keeps the aspect ratio of the source rectangle', () {
    final a = HerbCutout.fitted(src, 100, null);
    expect(a.width / a.height, closeTo(src.width / src.height, 1e-9));
    expect(a.width, 100);
    // Inside a square box the longer side limits it.
    final b = HerbCutout.fitted(src, 48, 48);
    expect(b.height, 48);
    expect(b.width / b.height, closeTo(src.width / src.height, 1e-9));
    // A wide box limits by the height, never stretches.
    final c = HerbCutout.fitted(src, 500, 80);
    expect(c.height, 80);
    expect(c.width, 40);
  });

  testWidgets('the painter shows exactly the source rectangle',
      (tester) async {
    final image = (await tester.runAsync(_twoColours))!;
    // The right half of the picture is blue only.
    final px = await paintToPixels(
        tester,
        HerbCutoutPainter(
            image: image, source: const Rect.fromLTWH(50, 0, 50, 50)),
        const Size(20, 20));
    // The middle is the lightened blue half; no red from the left half.
    final c = (10 * px.width + 10) * 4;
    expect(px.rgba[c], lessThan(40), reason: 'no red in the middle');
    expect(px.rgba[c + 2], 255, reason: 'blue in the middle');
    // The edges fade softly into the paper.
    expect(px.rgba[3], lessThan(px.rgba[c + 3]), reason: 'corner fades');
  });

  testWidgets('the widget takes the fitted size and shows the picture',
      (tester) async {
    await quietFonts(() async {
      final bytes = (await tester.runAsync(() async {
        final img = await _twoColours();
        final d = await img.toByteData(format: ui.ImageByteFormat.png);
        return Uint8List.view(d!.buffer);
      }))!;
      await tester.pumpWidget(_app(HerbCutout(
        imagePath: 'unused',
        provider: MemoryImage(bytes),
        source: src,
        name: 'Thyme',
        width: 80,
      )));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      final r = tester.getSize(find.byType(HerbCutout));
      expect(r.width, 80);
      expect(r.width / r.height, closeTo(0.5, 1e-9));
      final paint = find.descendant(
          of: find.byType(HerbCutout), matching: find.byType(CustomPaint));
      expect(
          tester.widget<CustomPaint>(paint.first).painter, isA<HerbCutoutPainter>());
      expect(find.text('Thyme'), findsNothing);
    });
  });

  testWidgets('a picture that cannot be decoded shows a labelled placeholder '
      'of the same size', (tester) async {
    await quietFonts(() async {
      await tester.pumpWidget(_app(HerbCutout(
        imagePath: 'unused',
        provider: MemoryImage(Uint8List.fromList([1, 2, 3])),
        source: src,
        name: 'Rosemary',
        width: 80,
      )));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      tester.takeException();
      expect(find.text('Rosemary'), findsOneWidget);
      final r = tester.getSize(find.byType(HerbCutout));
      expect(r.width, 80);
      expect(r.width / r.height, closeTo(0.5, 1e-9));
    });
  });
}
