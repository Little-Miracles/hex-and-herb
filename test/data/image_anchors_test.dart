import 'dart:convert';
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/image_anchors.dart';
import 'package:hex_and_herb/widgets/spell_help.dart';

import '../helpers/prop_test.dart';

void main() {
  propTest('the wick follows the picture layout in any box', (random) {
    final gen = Gen(random);
    const a = PixelAnchor(width: 512, height: 512, x: 248.5, y: 10);
    final box = Rect.fromLTWH(gen.doubleInRange(0, 50), gen.doubleInRange(0, 50),
        gen.doubleInRange(40, 600), gen.doubleInRange(40, 600));
    final p = a.placeIn(box);
    final side = box.width < box.height ? box.width : box.height;
    // The picture is centred in the box and scaled evenly.
    final left = box.left + (box.width - side) / 2;
    final top = box.top + (box.height - side) / 2;
    expect(p.dx, closeTo(left + side * a.fx, 1e-6));
    expect(p.dy, closeTo(top + side * a.fy, 1e-6));
  });

  test('the data file matches the built-in wick positions', () {
    final json = jsonDecode(File('assets/data/image_anchors.json').readAsStringSync())
        as Map<String, dynamic>;
    final images = json['images'] as Map<String, dynamic>;
    for (final name in ['hands_candle', 'candle']) {
      final built = ImageAnchors.instance.wick(name);
      final file = images[name] as Map<String, dynamic>;
      expect(built.x, (file['wick_x'] as num).toDouble());
      expect(built.y, (file['wick_y'] as num).toDouble());
      expect(built.width, (file['width'] as num).toDouble());
    }
  });

  group('spell reminder strip', () {
    test('it sits at the very top, under the top bar, above the plaques', () {
      for (final size in const [Size(1280, 800), Size(390, 844), Size(844, 390)]) {
        final r = scrollPanelArea(size, 66);
        expect(r.top, 66);
        expect(r.bottom, lessThanOrEqualTo(size.height * 0.5));
      }
    });

    propTest('it never reaches the plaque area (lower half)', (random) {
      final gen = Gen(random);
      final size = Size(gen.doubleInRange(320, 1920), gen.doubleInRange(320, 1200));
      final r = scrollPanelArea(size, 66);
      // A minimum height of 60 may pass the middle only on tiny screens.
      expect(r.bottom, lessThanOrEqualTo(size.height * 0.5 > 126 ? size.height * 0.5 : 126));
      expect(r.right, lessThanOrEqualTo(size.width));
    });
  });
}
