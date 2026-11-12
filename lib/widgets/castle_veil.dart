import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A slowly turning starry whirl of violet-blue magic clouds that hides the
/// castle. Drawn in code, a fixed number of shapes, no blur.
///
/// The widget is a box of the ellipse's size; the parent places it. The
/// middle is fully opaque (nothing of the tower shows through) and only the
/// outer rim fades into the night.
///
/// - [spin] is a looping 0..1 clock (the whirl).
/// - [pull] 0..1: the veil swells while it pulls the player in.
/// - [blow] 0..1: the veil spreads out and fades, the castle shows.
class CastleVeil extends StatelessWidget {
  const CastleVeil({
    super.key,
    required this.spin,
    required this.pull,
    required this.blow,
    this.sparkles = 36,
  });

  final Animation<double> spin;
  final Animation<double> pull;
  final Animation<double> blow;
  final int sparkles;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: CastleVeilPainter(
              spin: spin, pull: pull, blow: blow, sparkles: sparkles),
        ),
      ),
    );
  }
}

/// Paints the veil. Public so a test can read the pixels.
class CastleVeilPainter extends CustomPainter {
  CastleVeilPainter({
    required this.spin,
    required this.pull,
    required this.blow,
    this.sparkles = 36,
  }) : super(repaint: Listenable.merge([spin, pull, blow]));

  final Animation<double> spin;
  final Animation<double> pull;
  final Animation<double> blow;
  final int sparkles;

  static const Color deep = Color(0xFF1E1650);
  static const Color mid = Color(0xFF4A3FC0);
  static const Color light = Color(0xFF8FA6FF);

  /// Share of the radius that is fully opaque.
  static const double solid = 0.86;
  static const int _puffs = 8;

  /// How big the veil is at [pull] and [blow] (1 = the size it is given).
  static double scaleAt(double pull, double blow) =>
      (1 + 4 * pull.clamp(0.0, 1.0)) * (1 + 0.7 * blow.clamp(0.0, 1.0));

  /// How strong the veil is at [blow] (1 = fully there).
  static double strengthAt(double blow) => 1 - blow.clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final strength = strengthAt(blow.value);
    if (strength <= 0 || size.isEmpty) return;
    final t = spin.value * 2 * math.pi;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    final s = scaleAt(pull.value, blow.value);
    // Unit circle -> the ellipse the box describes.
    canvas.scale(size.width / 2 * s, size.height / 2 * s);

    if (strength < 1) {
      canvas.saveLayer(const Rect.fromLTWH(-3, -3, 6, 6),
          Paint()..color = Color.fromRGBO(0, 0, 0, strength));
    }
    final unit = Rect.fromCircle(center: Offset.zero, radius: 1);
    // Opaque body.
    canvas.drawCircle(
      Offset.zero,
      1,
      Paint()
        ..shader = RadialGradient(
          colors: [mid, deep, deep, deep.withOpacity(0)],
          stops: const [0, 0.35, solid, 1],
        ).createShader(unit),
    );
    // Clouds orbiting the rim, in both directions.
    for (var i = 0; i < _puffs; i++) {
      final dir = i.isEven ? 1 : -1;
      final a = t * dir + i * 2 * math.pi / _puffs;
      final orbit = 0.62 + 0.12 * math.sin(t * 2 + i);
      final p = Offset(math.cos(a), math.sin(a)) * orbit;
      final r = 0.34 + 0.05 * math.sin(t + i * 1.7);
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            mid.withOpacity(0.75),
            light.withOpacity(0.25),
            light.withOpacity(0),
          ], stops: const [0, 0.6, 1])
              .createShader(Rect.fromCircle(center: p, radius: r)),
      );
    }
    // Stars on spiral arms, turning with the whirl.
    final star = Paint();
    for (var k = 0; k < sparkles; k++) {
      final f = k / sparkles;
      final arm = k % 3;
      final rad = 0.08 + 0.85 * f;
      final a = t + arm * 2 * math.pi / 3 + rad * 3.2;
      final at = Offset(math.cos(a), math.sin(a)) * rad;
      final tw = 0.5 + 0.5 * math.sin(t * 3 + k * 1.9);
      star.color = Color.lerp(light, Colors.white, 0.4)!
          .withOpacity((0.35 + 0.6 * tw).clamp(0.0, 1.0));
      final q = 0.025 + 0.02 * ((k * 7) % 5) / 5;
      final path = Path()
        ..moveTo(at.dx, at.dy - q)
        ..quadraticBezierTo(at.dx, at.dy, at.dx + q, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + q)
        ..quadraticBezierTo(at.dx, at.dy, at.dx - q, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - q);
      canvas.drawPath(path, star);
    }
    if (strength < 1) canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(CastleVeilPainter oldDelegate) =>
      oldDelegate.sparkles != sparkles;
}
