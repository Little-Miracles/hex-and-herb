import 'dart:math';
import 'package:flutter/widgets.dart';

/// Bright white-blue lightning bolt. The shape comes only from [seed], so the
/// same strike always looks the same. Drawn with [Canvas.drawPath] only.
class LightningPainter extends CustomPainter {
  const LightningPainter({
    required this.seed,
    required this.from,
    required this.to,
    this.opacity = 1,
  });

  final int seed;

  /// Where the bolt starts (the clouds) and where it ends, in pixels.
  final Offset from;
  final Offset to;

  /// 0..1, lets the bolt fade out at the end of the flash.
  final double opacity;

  /// Builds the bolt and its branches as one path.
  static Path buildPath(int seed, Offset from, Offset to) {
    final rnd = Random(seed);
    final path = Path();
    _bolt(path, rnd, from, to, 0);
    return path;
  }

  static void _bolt(Path path, Random rnd, Offset a, Offset b, int depth) {
    final points = <Offset>[a];
    final length = (b - a).distance;
    final steps = max(3, (length / (depth == 0 ? 28 : 22)).round());
    final dir = length == 0 ? const Offset(0, 1) : (b - a) / length;
    final normal = Offset(-dir.dy, dir.dx);
    for (var i = 1; i < steps; i++) {
      final base = Offset.lerp(a, b, i / steps)!;
      final jitter = (rnd.nextDouble() - 0.5) * length * 0.12;
      points.add(base + normal * jitter);
    }
    points.add(b);
    path.moveTo(a.dx, a.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    if (depth >= 2) return;
    // Side branches leave from some middle points and fall away sideways.
    for (var i = 1; i < points.length - 1; i++) {
      if (rnd.nextDouble() > (depth == 0 ? 0.3 : 0.18)) continue;
      final side = rnd.nextBool() ? 1.0 : -1.0;
      final reach = length * (0.18 + rnd.nextDouble() * 0.18);
      final end = points[i] +
          dir * reach * 0.8 +
          normal * side * reach * (0.5 + rnd.nextDouble() * 0.5);
      _bolt(path, rnd, points[i], end, depth + 1);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final o = opacity.clamp(0.0, 1.0);
    final path = buildPath(seed, from, to);
    Paint stroke(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;
    // Soft blue halo, then a thinner blue-white body, then a white core.
    canvas.drawPath(path, stroke(14, const Color(0xFF7FA8FF).withOpacity(0.22 * o)));
    canvas.drawPath(path, stroke(6, const Color(0xFFB8D0FF).withOpacity(0.55 * o)));
    canvas.drawPath(path, stroke(2.2, const Color(0xFFFFFFFF).withOpacity(o)));
  }

  @override
  bool shouldRepaint(LightningPainter oldDelegate) =>
      oldDelegate.seed != seed ||
      oldDelegate.from != from ||
      oldDelegate.to != to ||
      oldDelegate.opacity != opacity;
}
