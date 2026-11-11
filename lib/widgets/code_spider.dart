import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A spider drawn in code: an oval body and eight legs that never stop
/// moving (they follow a sine of a looping clock), whether the spider
/// climbs, hangs or is dragged. The picture is square and scales uniformly.
class CodeSpider extends StatefulWidget {
  const CodeSpider({
    super.key,
    this.size = 64,
    this.color = const Color(0xFF1B1626),
    this.eyeColor = const Color(0xFFE8D9FF),
  });

  /// Width and height in logical pixels.
  final double size;
  final Color color;
  final Color eyeColor;

  @override
  State<CodeSpider> createState() => _CodeSpiderState();
}

class _CodeSpiderState extends State<CodeSpider>
    with SingleTickerProviderStateMixin {
  // One loop; the painter uses a whole number of sine cycles per loop, so
  // the restart is seamless.
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _clock,
          builder: (context, _) => CustomPaint(
            painter: SpiderPainter(
              phase: _clock.value * math.pi * 2,
              color: widget.color,
              eyeColor: widget.eyeColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints the spider. [phase] is the leg clock in radians (0..2π per loop).
class SpiderPainter extends CustomPainter {
  const SpiderPainter({
    required this.phase,
    required this.color,
    required this.eyeColor,
  });

  final double phase;
  final Color color;
  final Color eyeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(size.width / 2, size.height / 2);

    final leg = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.045
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Four legs per side: base angles fan out from the body; each swings by
    // its own offset, so the legs ripple instead of moving as one.
    for (var side = -1; side <= 1; side += 2) {
      for (var i = 0; i < 4; i++) {
        final base = (-0.55 + i * 0.5) * math.pi / 2 + (i < 2 ? -0.1 : 0.1);
        final swing = math.sin(phase * 2 + i * 1.3 + (side > 0 ? 0.8 : 0)) * 0.28;
        final lift = math.sin(phase * 2 + i * 1.3 + (side > 0 ? 0.8 : 0)) * 0.06;
        final a1 = base + swing;
        final root = c + Offset(side * s * 0.10, (i - 1.5) * s * 0.04);
        final knee = root +
            Offset(side * math.cos(a1) * s * 0.26,
                math.sin(a1) * s * 0.26 - s * 0.14 - lift * s);
        final foot = knee +
            Offset(side * math.cos(a1 + 0.5) * s * 0.20,
                math.sin(a1 + 0.5) * s * 0.20 + s * 0.20);
        canvas.drawPath(
          Path()
            ..moveTo(root.dx, root.dy)
            ..lineTo(knee.dx, knee.dy)
            ..lineTo(foot.dx, foot.dy),
          leg,
        );
      }
    }

    final body = Paint()..color = color;
    // Abdomen and head.
    canvas.drawOval(
        Rect.fromCenter(
            center: c + Offset(0, s * 0.07), width: s * 0.34, height: s * 0.40),
        body);
    canvas.drawOval(
        Rect.fromCenter(
            center: c - Offset(0, s * 0.15), width: s * 0.22, height: s * 0.20),
        body);

    final eye = Paint()..color = eyeColor;
    for (var side = -1; side <= 1; side += 2) {
      canvas.drawCircle(
          c + Offset(side * s * 0.045, -s * 0.17), s * 0.025, eye);
    }
  }

  @override
  bool shouldRepaint(SpiderPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.color != color ||
      oldDelegate.eyeColor != eyeColor;
}
