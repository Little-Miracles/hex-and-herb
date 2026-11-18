import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A small aloe in a clay pot, drawn in code (18 Nov: the recipe has aloe and
/// Baba Yaga gives it "from her own shelf", so it must be seen in the hut).
/// It fills its box: the pot at the bottom, thick spiky leaves above.
class AloePot extends StatelessWidget {
  const AloePot({super.key});

  static const Key potKey = Key('hut_aloe');

  @override
  Widget build(BuildContext context) => const IgnorePointer(
      child: CustomPaint(key: potKey, painter: _AloePainter()));
}

class _AloePainter extends CustomPainter {
  const _AloePainter();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final potTop = h * 0.66;
    // A soft shadow on the table under the pot.
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(w * 0.55, h * 0.985),
            width: w * 0.8,
            height: h * 0.06),
        Paint()
          ..color = const Color(0x88000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    // Leaves first: the pot's rim covers their feet.
    final base = Offset(w * 0.5, potTop + h * 0.03);
    const leaves = [
      // angle (deg from up), length (of h), width (of w)
      [-62.0, 0.42, 0.20],
      [58.0, 0.44, 0.20],
      [-35.0, 0.58, 0.22],
      [32.0, 0.60, 0.22],
      [-12.0, 0.66, 0.22],
      [10.0, 0.62, 0.21],
    ];
    for (final l in leaves) {
      _leaf(canvas, base, l[0] * math.pi / 180, h * l[1], w * l[2]);
    }
    // The pot: a clay trapezoid with a rim and a soft shadow.
    final pot = Path()
      ..moveTo(w * 0.18, potTop)
      ..lineTo(w * 0.82, potTop)
      ..lineTo(w * 0.72, h * 0.99)
      ..lineTo(w * 0.28, h * 0.99)
      ..close();
    canvas.drawPath(
        pot,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFF3E2213), Color(0xFF6A3A20), Color(0xFF2E180C)],
            stops: [0, 0.45, 1],
          ).createShader(Rect.fromLTWH(0, potTop, w, h - potTop)));
    final rim = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.12, potTop - h * 0.02, w * 0.76, h * 0.07),
        Radius.circular(h * 0.02));
    canvas.drawRRect(rim, Paint()..color = const Color(0xFF5C3119));
    canvas.drawRRect(
        rim,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.6, w * 0.015)
          ..color = const Color(0x55000000));
    // Warm candle light from the left, like the rest of the table.
    canvas.drawPath(
        pot,
        Paint()
          ..shader = const LinearGradient(colors: [
            Color(0x33FFC070),
            Colors.transparent,
          ]).createShader(Rect.fromLTWH(0, potTop, w, h - potTop)));
  }

  void _leaf(Canvas c, Offset base, double angle, double len, double wid) {
    c.save();
    c.translate(base.dx, base.dy);
    c.rotate(angle);
    final leaf = Path()
      ..moveTo(-wid / 2, 0)
      ..quadraticBezierTo(-wid * 0.45, -len * 0.55, 0, -len)
      ..quadraticBezierTo(wid * 0.45, -len * 0.55, wid / 2, 0)
      ..close();
    c.drawPath(
        leaf,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF243B22), Color(0xFF4E6B3E), Color(0xFF1E331C)],
          ).createShader(Rect.fromLTWH(-wid / 2, -len, wid, len)));
    // Little teeth on both edges.
    final teeth = Paint()..color = const Color(0xFF8F9A68);
    for (var i = 1; i <= 5; i++) {
      final t = i / 7;
      final y = -len * t;
      final half = wid / 2 * (1 - t * 0.85);
      final r = math.max(0.5, wid * 0.05);
      c.drawCircle(Offset(-half, y), r, teeth);
      c.drawCircle(Offset(half, y), r, teeth);
    }
    // Pale spots of a young aloe.
    final spot = Paint()..color = const Color(0x33D8E0B8);
    for (var i = 1; i <= 3; i++) {
      c.drawCircle(Offset(0, -len * i / 4.5), math.max(0.5, wid * 0.07), spot);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_AloePainter old) => false;
}
