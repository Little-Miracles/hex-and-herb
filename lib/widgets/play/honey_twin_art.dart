import 'package:flutter/material.dart';

import '../../data/slot_config.dart';
import '../finale/draw_kit.dart';
import '../finale/slot_art.dart';
import '../ingredient_image.dart';

/// The twin of the honey jar: the very same picture as the real honey, plus a
/// tiny dark skull sticker on the lid. The sticker is the only difference, so
/// it is visible only to a player who looks.
class HoneyTwinArt extends StatelessWidget {
  const HoneyTwinArt({super.key, required this.side, this.glow = true, this.slots});

  final double side;
  final bool glow;

  /// Tests pass a slot config; the app reads the shared file.
  final SlotConfig? slots;

  /// Where the lid is in the honey picture (fractions of its square) and the
  /// sticker's width as a fraction of the square.
  static const Offset lidCentre = Offset(0.5, 0.275);
  static const double stickerFraction = 0.15;

  static const Key stickerKey = Key('honey_twin_sticker');

  @override
  Widget build(BuildContext context) {
    final s = side * stickerFraction;
    return SizedBox(
      width: side,
      height: side,
      child: Stack(children: [
        IngredientImage('honey', size: side, glow: glow),
        Positioned(
          left: side * lidCentre.dx - s / 2,
          top: side * lidCentre.dy - s / 2,
          width: s,
          height: s,
          child: SlotArt(
            key: stickerKey,
            slot: 'honey_twin_skull',
            width: s,
            height: s,
            config: slots,
            fallback: const CustomPaint(painter: SkullStickerPainter()),
          ),
        ),
      ]),
    );
  }
}

/// A round dark sticker with a small bone-coloured skull. Lit from the
/// top-left like everything else: the sticker is lighter at the top-left and
/// has a thin dark rim at the bottom-right; the skull has its own soft light.
class SkullStickerPainter extends CustomPainter {
  const SkullStickerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final disc = Rect.fromCircle(center: c, radius: s / 2);
    canvas.drawCircle(
        c, s / 2, Paint()..shader = bodyGradient(disc, const Color(0xFF241D18), round: true).createShader(disc));
    rim(canvas, Path()..addOval(disc), const Color(0xFF241D18));
    specular(canvas, Rect.fromLTWH(disc.left, disc.top, s * 0.6, s * 0.4), 0.2);

    // The skull: a cranium, a jaw, two eye holes and a nose.
    final cranium = Rect.fromCenter(
        center: c + Offset(0, -s * 0.05), width: s * 0.56, height: s * 0.5);
    final bone = Paint()
      ..shader = bodyGradient(cranium, const Color(0xFFE6DCC4), round: true)
          .createShader(cranium);
    canvas.drawOval(cranium, bone);
    final jaw = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: c + Offset(0, s * 0.19), width: s * 0.32, height: s * 0.16),
        Radius.circular(s * 0.04));
    canvas.drawRRect(jaw, bone);
    final hole = Paint()..color = const Color(0xFF120E0B);
    canvas.drawCircle(c + Offset(-s * 0.11, -s * 0.06), s * 0.08, hole);
    canvas.drawCircle(c + Offset(s * 0.11, -s * 0.06), s * 0.08, hole);
    final nose = Path()
      ..moveTo(c.dx, c.dy + s * 0.04)
      ..lineTo(c.dx - s * 0.035, c.dy + s * 0.12)
      ..lineTo(c.dx + s * 0.035, c.dy + s * 0.12)
      ..close();
    canvas.drawPath(nose, hole);
  }

  @override
  bool shouldRepaint(SkullStickerPainter oldDelegate) => false;
}
