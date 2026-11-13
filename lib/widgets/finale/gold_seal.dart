import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'draw_kit.dart';
import 'slot_art.dart';

/// The gold seal on a completed task. Drawn in code following the drawing
/// rules (gradient body lit from the top-left, one specular streak, a dark
/// rim on the shadow side, a contact shadow); a picture in the `seal` slot
/// replaces the drawing.
class GoldSeal extends StatelessWidget {
  const GoldSeal({super.key, this.size = 28});

  final double size;

  static const Key sealKey = Key('gold_seal');

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: sealKey,
      width: size,
      height: size,
      child: SlotArt(
        slot: 'seal',
        width: size,
        height: size,
        fallback:
            CustomPaint(painter: const SealPainter(), size: Size(size, size)),
      ),
    );
  }
}

/// The code drawing of the seal.
class SealPainter extends CustomPainter {
  const SealPainter();

  static const Color _gold = Color(0xFFD4A53A);

  /// A wax-like round edge with a gentle scallop.
  static Path edge(Rect body) {
    final path = Path();
    final c = body.center;
    final r = body.shortestSide / 2;
    const steps = 96;
    for (var i = 0; i <= steps; i++) {
      final a = 2 * math.pi * i / steps;
      final rr = r * (0.93 + 0.07 * math.cos(a * 12));
      final p = Offset(c.dx + rr * math.cos(a), c.dy + rr * math.sin(a));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  static Path star(Offset c, double r) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r : r * 0.45;
      final p = Offset(c.dx + rr * math.cos(a), c.dy + rr * math.sin(a));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Leave a little room below for the contact shadow.
    final side = math.min(size.width, size.height) * 0.88;
    final body =
        Rect.fromLTWH((size.width - side) / 2, size.height * 0.02, side, side);
    contactShadow(
        canvas,
        Rect.fromLTWH(body.left + side * 0.1, body.bottom - side * 0.08,
            side * 0.8, side * 0.1));

    final path = edge(body);
    canvas.drawPath(
        path,
        Paint()
          ..shader = bodyGradient(body, _gold, round: true).createShader(body));
    rim(canvas, path, _gold);

    // The embossed star: a dark copy shifted to the shadow side, then a lit
    // copy on top, so it looks pressed into the wax.
    final starR = side * 0.27;
    final shift = math.max(0.6, side * 0.02);
    canvas.drawPath(star(body.center + Offset(shift, shift), starR),
        Paint()..color = const Color(0xFF8A6418).withOpacity(0.7));
    final starRect = Rect.fromCircle(center: body.center, radius: starR);
    canvas.drawPath(
        star(body.center, starR),
        Paint()
          ..shader = bodyGradient(starRect, const Color(0xFFE8C45E))
              .createShader(starRect));

    // One specular streak on the lit side, kept inside the seal.
    canvas.save();
    canvas.clipPath(path);
    specular(canvas, body, 0.35);
    canvas.restore();
  }

  @override
  bool shouldRepaint(SealPainter oldDelegate) => false;
}
