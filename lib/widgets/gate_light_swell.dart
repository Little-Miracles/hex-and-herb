import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The light inside the chosen gate swells and spreads out from the gate in
/// the gate's own colour until it fills the screen, with soft glowing edges
/// and a few sparkles. It is never plain white or grey: the strongest it gets
/// is [peak] (at most 0.7) of the colour, so the picture below still shows.
///
/// [progress] is 0..1 (0 = nothing, 1 = the screen is filled). It stays at 1
/// while the laboratory fades in through it. Never takes taps.
class GateLightSwell extends StatelessWidget {
  const GateLightSwell({
    super.key,
    required this.progress,
    required this.origin,
    required this.color,
    required this.peak,
    required this.softEdge,
    required this.sparkles,
  });

  final Animation<double> progress;

  /// Centre of the gate, in the widget's own coordinates.
  final Offset origin;
  final Color color;

  /// Strongest opacity of the colour (clamped to 0.7).
  final double peak;

  /// Share of the radius over which the edge fades out (0.1 .. 0.6).
  final double softEdge;
  final int sparkles;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: GateLightPainter(
            progress: progress,
            origin: origin,
            color: color,
            peak: peak,
            softEdge: softEdge,
            sparkles: sparkles,
          ),
        ),
      ),
    );
  }
}

/// Draws the swell; public so a test can read what it paints.
class GateLightPainter extends CustomPainter {
  GateLightPainter({
    required this.progress,
    required this.origin,
    required this.color,
    required this.peak,
    required this.softEdge,
    required this.sparkles,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Offset origin;
  final Color color;
  final double peak;
  final double softEdge;
  final int sparkles;

  /// The light never gets stronger than this.
  static const double maxOpacity = 0.7;

  /// Strength of the colour at progress [p] (0..1), before the edge.
  static double strengthAt(double p, double peak) =>
      Curves.easeOut.transform(p.clamp(0.0, 1.0)) * peak.clamp(0.0, maxOpacity);

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.value.clamp(0.0, 1.0);
    if (p <= 0 || size.isEmpty) return;
    final reach = _farthestCorner(size);
    final e = Curves.easeOut.transform(p);
    // Wide enough that the soft edge has left the screen when p is 1.
    final radius = math.max(8.0, reach * 1.3 * e);
    final strength = strengthAt(p, peak);
    final edge = softEdge.clamp(0.1, 0.6);
    // The core is the gate's light: a little paler than the colour, but
    // never white.
    final core = Color.lerp(color, Colors.white, 0.2)!;
    final rect = Rect.fromCircle(center: origin, radius: radius);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            core.withOpacity(strength),
            color.withOpacity(strength * 0.9),
            color.withOpacity(strength * 0.75),
            color.withOpacity(0),
          ],
          stops: [0, 0.25, 1 - edge, 1],
        ).createShader(rect),
    );
    _sparkles(canvas, radius, e, strength);
  }

  double _farthestCorner(Size s) {
    double d(Offset c) => (c - origin).distance;
    return math.max(
      math.max(d(Offset.zero), d(Offset(s.width, 0))),
      math.max(d(Offset(0, s.height)), d(Offset(s.width, s.height))),
    );
  }

  /// A few small stars carried out by the swell; each one twinkles.
  void _sparkles(Canvas canvas, double radius, double e, double strength) {
    if (sparkles <= 0) return;
    final paint = Paint();
    final tint = Color.lerp(color, Colors.white, 0.45)!;
    for (var k = 0; k < sparkles; k++) {
      final r = math.Random(k * 7919 + 13);
      final angle = r.nextDouble() * 2 * math.pi;
      final dist = (0.25 + 0.7 * r.nextDouble()) * radius * 0.85;
      final at = origin + Offset(math.cos(angle), math.sin(angle)) * dist;
      final twinkle = 0.5 + 0.5 * math.sin(progress.value * 14 + k * 1.7);
      final s = (3 + 5 * r.nextDouble()) * (0.6 + 0.4 * twinkle);
      paint.color = tint.withOpacity(
          (0.9 * twinkle * math.min(1.0, strength / 0.2)).clamp(0.0, 0.9));
      final path = Path()
        ..moveTo(at.dx, at.dy - s)
        ..quadraticBezierTo(at.dx, at.dy, at.dx + s, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + s)
        ..quadraticBezierTo(at.dx, at.dy, at.dx - s, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - s);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(GateLightPainter oldDelegate) =>
      oldDelegate.origin != origin ||
      oldDelegate.color != color ||
      oldDelegate.peak != peak ||
      oldDelegate.softEdge != softEdge ||
      oldDelegate.sparkles != sparkles;
}
