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
    final sway = math.sin(t * math.pi * 2 * 3) * h * 0.1;
    final pulse = 1 + 0.10 * math.sin(t * math.pi * 2 * 5);
    final fh = h * pulse;
    final fw = h * 0.46;
    final base = Offset(size.width / 2, size.height);
    final tip = Offset(base.dx + sway, base.dy - fh);

    canvas.drawCircle(
      Offset(base.dx + sway * 0.4, base.dy - fh * 0.45),
      h * 1.1,
      Paint()
        ..color = const Color(0x44FFB347)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * 0.6),
    );
    final flame = Path()
      ..moveTo(base.dx, base.dy)
      ..cubicTo(base.dx - fw, base.dy - fh * 0.25, base.dx - fw * 0.5,
          base.dy - fh * 0.7, tip.dx, tip.dy)
      ..cubicTo(base.dx + fw * 0.5, base.dy - fh * 0.7, base.dx + fw,
          base.dy - fh * 0.25, base.dx, base.dy)
      ..close();
    canvas.drawPath(flame, Paint()..color = const Color(0xFFFF9A1F));
    canvas.drawCircle(
      Offset(base.dx + sway * 0.3, base.dy - fh * 0.28),
      h * 0.16,
      Paint()..color = const Color(0xFFFFF2B0),
    );
  }

  @override
  bool shouldRepaint(_FlamePainter old) => old.t != t || old.h != h;
}
