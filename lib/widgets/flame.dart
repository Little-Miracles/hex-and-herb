import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A candle flame drawn in code. The widget's bottom-centre is the wick tip;
/// [flicker] is a repeating 0..1 animation. [height] is the flame height.
class Flame extends StatelessWidget {
  const Flame({super.key, required this.flicker, required this.height});

  final Animation<double> flicker;
  final double height;

  @override
  Widget build(BuildContext context) {
    final w = height * 1.8;
    return SizedBox(
      width: w,
      height: height * 1.6,
      child: AnimatedBuilder(
        animation: flicker,
        builder: (_, __) =>
            CustomPaint(painter: _FlamePainter(flicker.value, height)),
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  const _FlamePainter(this.t, this.h);
  final double t;
  final double h;

  @override
  void paint(Canvas canvas, Size size) {
    // Two uneven waves make the flicker look alive rather than regular.
    final wave = math.sin(t * math.pi * 2 * 3) * 0.6 +
        math.sin(t * math.pi * 2 * 7 + 1.3) * 0.4;
    final sway = wave * h * 0.12;
    final pulse = 1 + 0.12 * math.sin(t * math.pi * 2 * 5) +
        0.06 * math.sin(t * math.pi * 2 * 11);
    final fh = h * pulse;
    final fw = h * 0.5;
    final base = Offset(size.width / 2, size.height);
    final glowCentre = Offset(base.dx + sway * 0.4, base.dy - fh * 0.45);
    final breathe = 0.85 + 0.15 * math.sin(t * math.pi * 2 * 4);

    // Soft warm halo: a wide faint layer and a tighter brighter one.
    canvas.drawCircle(
      glowCentre,
      h * 2.4,
      Paint()
        ..color = Color.fromRGBO(255, 170, 60, 0.22 * breathe)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * 1.2),
    );
    canvas.drawCircle(
      glowCentre,
      h * 1.3,
      Paint()
        ..color = Color.fromRGBO(255, 200, 90, 0.45 * breathe)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * 0.6),
    );

    Path shape(double k) => Path()
      ..moveTo(base.dx, base.dy)
      ..cubicTo(base.dx - fw * k, base.dy - fh * k * 0.25, base.dx - fw * k * 0.5,
          base.dy - fh * k * 0.7, base.dx + sway * k, base.dy - fh * k)
      ..cubicTo(base.dx + fw * k * 0.5, base.dy - fh * k * 0.7, base.dx + fw * k,
          base.dy - fh * k * 0.25, base.dx, base.dy)
      ..close();
    // Outer orange body, yellow middle, pale core: bright from a distance.
    canvas.drawPath(shape(1.0), Paint()..color = const Color(0xFFFF8A00));
    canvas.drawPath(shape(0.78), Paint()..color = const Color(0xFFFFC21A));
    canvas.drawPath(shape(0.5), Paint()..color = const Color(0xFFFFF0A0));
    canvas.drawCircle(
      Offset(base.dx + sway * 0.2, base.dy - fh * 0.2),
      h * 0.14,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_FlamePainter old) => old.t != t || old.h != h;
}
