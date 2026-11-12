// The vessels, jars, board, marjoram and vial paint without errors; the two
// bottles of the Magician's lab too; the ingredient picture has a glow option.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/widgets/ingredient_image.dart';
import 'package:hex_and_herb/widgets/kitchen_vessels.dart';

/// Paints [painter] on a canvas of [size]; any exception fails the test.
void _paint(CustomPainter painter, Size size) {
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder), size);
  recorder.endRecording().dispose();
}

Future<void> _show(WidgetTester tester, Widget w) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: w))));
}

void main() {
  testWidgets('all eight jar shapes, with a cork or a cloth, paint',
      (tester) async {
    for (final shape in JarShape.values) {
      for (final lid in JarLid.values) {
        await _show(
          tester,
          GlassJar(
            shape: shape,
            lid: lid,
            cobweb: shape.index.isEven,
            child: const SizedBox(width: 20, height: 20),
          ),
        );
        expect(tester.takeException(), isNull, reason: '$shape $lid');
        expect(find.byType(GlassJar), findsOneWidget);
        _paint(JarPainter(shape, lid, const Color(0xFFBCD6C4), true),
            Size(80, GlassJar.heightFor(shape, 80)));
      }
    }
  });

  testWidgets('clay pot, wooden bowl and carved box paint', (tester) async {
    await _show(
        tester,
        const Row(mainAxisSize: MainAxisSize.min, children: [
          ClayPot(),
          WoodenBowl(),
          CarvedBox(),
        ]));
    expect(tester.takeException(), isNull);
    _paint(const ClayPotPainter(), const Size(120, 100));
    _paint(const WoodenBowlPainter(), const Size(120, 72));
    // Every state of the box: shut, glowing, open, and the limits.
    for (final open in [0.0, 0.4, 1.0, 2.0, -1.0]) {
      for (final glow in [0.0, 0.5, 1.0]) {
        _paint(CarvedBoxPainter(lidOpen: open, glow: glow), const Size(120, 108));
      }
    }
  });

  testWidgets('the box shows the lid and the glow it is given',
      (tester) async {
    await _show(tester, const CarvedBox(lidOpen: .5, glow: .7));
    final painter = tester
        .widget<CustomPaint>(find
            .descendant(of: find.byType(CarvedBox), matching: find.byType(CustomPaint))
            .first)
        .painter! as CarvedBoxPainter;
    expect(painter.lidOpen, .5);
    expect(painter.glow, .7);
  });

  testWidgets('cutting board, knife, marjoram bundle and vial paint',
      (tester) async {
    await _show(
        tester,
        const Column(mainAxisSize: MainAxisSize.min, children: [
          CuttingBoard(),
          Knife(),
          MarjoramBundle(),
          HerbVial(),
        ]));
    expect(tester.takeException(), isNull);
    _paint(const CuttingBoardPainter(), const Size(300, 168));
    _paint(const KnifePainter(), const Size(120, 36));
    _paint(const MarjoramPainter(), const Size(64, 64));
    _paint(const HerbVialPainter(), const Size(64, 64));
  });

  testWidgets('flaxseed oil bottle paints', (tester) async {
    await _show(tester, const FlaxseedOilBottle());
    expect(tester.takeException(), isNull);
    expect(find.byType(FlaxseedOilBottle), findsOneWidget);
    expect(tester.getSize(find.byType(FlaxseedOilBottle)).height,
        greaterThan(tester.getSize(find.byType(FlaxseedOilBottle)).width * 2),
        reason: 'a slim bottle');
    _paint(const FlaxBottlePainter(), const Size(56, 157));
    _paint(const FlaxBottlePainter(), const Size(20, 56));
  });

  testWidgets('maple syrup jar paints', (tester) async {
    await _show(tester, const MapleSyrupJar());
    expect(tester.takeException(), isNull);
    expect(find.byType(MapleSyrupJar), findsOneWidget);
    _paint(const MapleJarPainter(), const Size(90, 104));
    _paint(const MapleJarPainter(), const Size(30, 35));
    // The leaf is a closed shape that is symmetric around its middle.
    final leaf = MapleJarPainter.leaf(const Offset(50, 50), 20);
    final b = leaf.getBounds();
    expect((b.center.dx - 50).abs(), lessThan(0.01));
  });

  testWidgets('ingredient picture: no glow by default, glow when asked',
      (tester) async {
    await _show(tester, const IngredientImage('thyme'));
    expect(find.byType(ColorFiltered), findsNothing);
    expect(find.byType(ImageFiltered), findsNothing);

    await _show(tester, const IngredientImage('thyme', glow: true));
    expect(find.byType(ColorFiltered), findsOneWidget);
    expect(find.byType(ImageFiltered), findsOneWidget);
    final filter = tester.widget<ColorFiltered>(find.byType(ColorFiltered));
    expect(filter.colorFilter, const ColorFilter.mode(kMagicianGlow, BlendMode.srcIn));
  });

  testWidgets('marjoram has no picture: it is drawn in code', (tester) async {
    await _show(tester, const IngredientImage('marjoram'));
    expect(find.byType(MarjoramBundle), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    await _show(tester, const IngredientImage('rosemary'));
    expect(find.byType(MarjoramBundle), findsNothing);
    expect(IngredientImage.assetOf('rosemary'),
        'assets/images/ingredients/rosemary.webp');
    expect(IngredientImage.assetOf('aloe_gel'),
        'assets/images/ingredients/aloe_gel_cubes.webp');
  });
}
