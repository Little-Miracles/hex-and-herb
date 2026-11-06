import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// A short code-drawn sparkle: a soft flash and a ring of small stars that fly
/// outward and fade. [t] runs 0..1; [radius] is the final spread in pixels.
class SparkleBurst extends StatelessWidget {
  const SparkleBurst({
    super.key,
    required this.t,
    required this.radius,
    this.color = HexColors.goldenGlow,
  });

  final double t;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(
          size: Size.square(radius * 2),
          painter: _BurstPainter(t, radius, color),
        ),
      );
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter(this.t, this.radius, this.color);
  final double t;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = size.center(Offset.zero);
    final fade = 1 - t;
    canvas.drawCircle(
      c,
      radius * 0.5 * (0.4 + t),
      Paint()
        ..color = color.withOpacity(0.45 * fade * fade)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.25),
    );
    const n = 10;
    for (var i = 0; i < n; i++) {
      final a = i / n * math.pi * 2 + (i.isEven ? 0.2 : 0);
      final d = radius * (0.25 + 0.75 * Curves.easeOut.transform(t)) * (i.isEven ? 1 : 0.7);
      canvas.drawCircle(
        c + Offset(math.cos(a), math.sin(a)) * d,
        (i.isEven ? 3.0 : 2.0) * (1 - t * 0.6),
        Paint()..color = (i.isEven ? Colors.white : color).withOpacity(fade),
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
