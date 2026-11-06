import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The spell timer: a candle drawn in code. The wax body shrinks as
/// [fraction] goes from 1 to 0 and the flame flickers with [flicker] (a
/// repeating 0..1 animation). When [lit] is false the flame is gone.
class CandleTimer extends StatelessWidget {
  const CandleTimer({
    super.key,
    required this.fraction,
    required this.flicker,
    this.lit = true,
    this.height = 110,
  });

  final double fraction;
  final Animation<double> flicker;
  final bool lit;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: height * 0.5,
      height: height,
      child: AnimatedBuilder(
        animation: flicker,
        builder: (_, __) => CustomPaint(
          painter: _CandlePainter(
            fraction: fraction.clamp(0.0, 1.0),
            t: flicker.value,
            lit: lit,
          ),
        ),
      ),
    );
  }
}

class _CandlePainter extends CustomPainter {
  const _CandlePainter({
    required this.fraction,
    required this.t,
    required this.lit,
  });

  final double fraction;
  final double t;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final plateY = h - 6;

    // Dish.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, plateY), width: w, height: 12),
      Paint()..color = const Color(0xFF3A2A16),
    );

    // Wax body: at most 55% of the height, shrinking to a stub.
    final bodyMax = h * 0.55;
    final bodyH = math.max(6.0, bodyMax * fraction);
    final bodyW = w * 0.46;
    final body = Rect.fromLTWH(cx - bodyW / 2, plateY - bodyH, bodyW, bodyH);
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, const Radius.circular(4)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF2E2C2), Color(0xFFFFF6DC), Color(0xFFD9C79C)],
        ).createShader(body),
    );
    // A wax drip.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(body.left + 2, body.top, 5, math.min(bodyH, 14)),
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFFFFF6DC),
    );

    // Wick.
    final wickTop = body.top - 7;
    canvas.drawLine(
      Offset(cx, body.top),
      Offset(cx, wickTop),
      Paint()
        ..color = const Color(0xFF2A1A0A)
        ..strokeWidth = 2,
    );

    if (!lit) return;

    // Flame: a teardrop that sways and changes size a little.
    final sway = math.sin(t * math.pi * 2 * 3) * 2.2;
    final pulse = 1 + 0.10 * math.sin(t * math.pi * 2 * 5);
    final fh = 22.0 * pulse;
    const fw = 10.0;
    final base = Offset(cx, wickTop + 2);
    final tip = Offset(cx + sway, base.dy - fh);

    canvas.drawCircle(
      Offset(cx + sway * 0.4, base.dy - fh * 0.45),
      26,
      Paint()
        ..color = const Color(0x44FFB347)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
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
      Offset(cx + sway * 0.3, base.dy - fh * 0.28),
      3.4,
      Paint()..color = const Color(0xFFFFF2B0),
    );
  }

  @override
  bool shouldRepaint(_CandlePainter old) =>
      old.fraction != fraction || old.t != t || old.lit != lit;
}
