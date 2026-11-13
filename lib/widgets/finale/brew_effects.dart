import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'draw_kit.dart';

/// The Dragon's thin golden flame from [from] (his snout) towards [to] (the
/// cauldron). [t] drives the flicker (0..1, repeating).
class DragonFlamePainter extends CustomPainter {
  DragonFlamePainter({required this.from, required this.to, Listenable? clock})
      : _clock = clock,
        super(repaint: clock);

  final Offset from, to;
  final Listenable? _clock;

  double get _t {
    final c = _clock;
    return c is Animation<double> ? c.value : 0.0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final dir = to - from;
    final len = dir.distance;
    if (len < 4) return;
    final unit = dir / len;
    final normal = Offset(-unit.dy, unit.dx);
    final t = _t;
    final wobble = math.sin(t * math.pi * 6) * len * 0.015;
    final tip = from + dir * (0.92 + 0.04 * math.sin(t * math.pi * 10));
    final width = (len * 0.035).clamp(4.0, 14.0);

    final path = Path()
      ..moveTo(from.dx + normal.dx * width * 0.5, from.dy + normal.dy * width * 0.5)
      ..quadraticBezierTo(
        (from.dx + tip.dx) / 2 + normal.dx * (width + wobble),
        (from.dy + tip.dy) / 2 + normal.dy * (width + wobble),
        tip.dx,
        tip.dy,
      )
      ..quadraticBezierTo(
        (from.dx + tip.dx) / 2 - normal.dx * (width - wobble),
        (from.dy + tip.dy) / 2 - normal.dy * (width - wobble),
        from.dx - normal.dx * width * 0.5,
        from.dy - normal.dy * width * 0.5,
      )
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.linear(from, tip, [
          const Color(0xFFFFF4C8).withOpacity(0.95),
          const Color(0xFFFFC23A).withOpacity(0.8),
          const Color(0xFFFF8A2A).withOpacity(0.0),
        ], const [
          0.0,
          0.5,
          1.0
        ]),
    );
    softGlow(canvas, from, width * 3, const Color(0xFFFFB347));
  }

  @override
  bool shouldRepaint(DragonFlamePainter oldDelegate) =>
      oldDelegate.from != from || oldDelegate.to != to;
}

/// A short steam burst above [origin]: at most [kMaxPuffs] soft circles that
/// rise and fade. [t] runs 0..1 over the burst.
const int kMaxPuffs = 8;

class SteamPainter extends CustomPainter {
  SteamPainter({required this.origin, required this.radius, required this.progress})
      : super(repaint: progress);

  final Offset origin;
  final double radius;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;
    for (var i = 0; i < kMaxPuffs; i++) {
      final k = i / kMaxPuffs;
      final local = ((t - k * 0.25) / 0.75).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final dx = math.sin(i * 2.1 + t * 3) * radius * 0.5;
      final c = origin + Offset(dx, -local * radius * 2.4);
      final r = radius * (0.35 + 0.5 * local);
      final alpha = (1 - local) * 0.5;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            Colors.white.withOpacity(alpha),
            Colors.white.withOpacity(0),
          ]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(SteamPainter oldDelegate) =>
      oldDelegate.origin != origin || oldDelegate.radius != radius;
}

/// Gold and violet sparks leaving [origin] (at most [kMaxSparks]), over
/// [progress] 0..1.
const int kMaxSparks = 24;

class SparksPainter extends CustomPainter {
  SparksPainter({required this.origin, required this.radius, required this.progress})
      : super(repaint: progress);

  final Offset origin;
  final double radius;
  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0 || t >= 1) return;
    for (var i = 0; i < kMaxSparks; i++) {
      final a = i * 2 * math.pi / kMaxSparks + i * 0.7;
      final speed = 0.6 + 0.8 * ((i * 37) % 10) / 10;
      final d = radius * 2.2 * speed * Curves.easeOut.transform(t);
      final c = origin + Offset(math.cos(a) * d, math.sin(a) * d - radius * 0.6 * t);
      final color = i.isEven ? const Color(0xFFFFD866) : const Color(0xFFB98CFF);
      final r = radius * 0.07 * (1 - t) + 1;
      canvas.drawCircle(
        c,
        r * 2.5,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(colors: [
            color.withOpacity(0.9 * (1 - t)),
            color.withOpacity(0),
          ]).createShader(Rect.fromCircle(center: c, radius: r * 2.5)),
      );
    }
  }

  @override
  bool shouldRepaint(SparksPainter oldDelegate) =>
      oldDelegate.origin != origin || oldDelegate.radius != radius;
}

/// A circular arrow that shows the player where to stir. [turns] rotates it.
class StirArrowPainter extends CustomPainter {
  StirArrowPainter({required this.clock}) : super(repaint: clock);

  final Animation<double> clock;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.38;
    final rect = Rect.fromCircle(center: c, radius: r);
    final start = clock.value * 2 * math.pi;
    const sweep = math.pi * 1.5;
    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5
        ..color = const Color(0xFFFFE9A8).withOpacity(0.85),
    );
    final endAngle = start + sweep;
    final tip = c + Offset(math.cos(endAngle), math.sin(endAngle)) * r;
    final tangent = Offset(-math.sin(endAngle), math.cos(endAngle));
    final side = Offset(math.cos(endAngle), math.sin(endAngle));
    final head = Path()
      ..moveTo(tip.dx + tangent.dx * 14, tip.dy + tangent.dy * 14)
      ..lineTo(tip.dx + side.dx * 9, tip.dy + side.dy * 9)
      ..lineTo(tip.dx - side.dx * 9, tip.dy - side.dy * 9)
      ..close();
    canvas.drawPath(head, Paint()..color = const Color(0xFFFFE9A8));
  }

  @override
  bool shouldRepaint(StirArrowPainter oldDelegate) => false;
}
