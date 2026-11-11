import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Glowing violet-blue mist, drawn in code (no picture). Used for the tower
/// mist and the laboratory mist.
///
/// The widget is a square of [diameter]; the parent places it. [progress] is
/// a looping 0..1 clock (the swirl), [opacity] fades the whole cloud. About
/// eight soft radial gradients orbit slowly around the centre. Never takes
/// taps.
class GlowMist extends StatelessWidget {
  const GlowMist({
    super.key,
    required this.progress,
    required this.diameter,
    this.opacity = 1,
  });

  final Animation<double> progress;
  final double diameter;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          width: diameter,
          height: diameter,
          child: CustomPaint(
            painter: GlowMistPainter(progress, opacity),
          ),
        ),
      ),
    );
  }
}

/// Paints the mist cloud inside the box it is given.
class GlowMistPainter extends CustomPainter {
  GlowMistPainter(this.progress, this.opacity) : super(repaint: progress);

  final Animation<double> progress;
  final double opacity;

  static const int puffs = 7;
  static const Color core = Color(0xFF7B6BFF);
  static const Color rim = Color(0xFFBFD4FF);

  @override
  void paint(Canvas canvas, Size size) {
    final o = opacity.clamp(0.0, 1.0);
    if (o <= 0 || size.isEmpty) return;
    final t = progress.value * 2 * math.pi;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;

    // One big soft body so the middle is thick and glowing.
    _blob(canvas, c, r * 0.95, o * 0.85);
    for (var i = 0; i < puffs; i++) {
      final dir = i.isEven ? 1 : -1;
      final a = t * dir + i * 2 * math.pi / puffs;
      final orbit = r * (0.28 + 0.1 * math.sin(t * 2 + i));
      final p = c + Offset(math.cos(a), math.sin(a)) * orbit;
      _blob(canvas, p, r * (0.5 + 0.08 * math.sin(t + i * 1.7)), o * 0.7);
    }
  }

  void _blob(Canvas canvas, Offset p, double radius, double alpha) {
    final rect = Rect.fromCircle(center: p, radius: radius);
    final shader = RadialGradient(
      colors: [
        Color.lerp(core, rim, 0.35)!.withOpacity(0.9 * alpha),
        core.withOpacity(0.55 * alpha),
        rim.withOpacity(0),
      ],
      stops: const [0.0, 0.55, 1.0],
    ).createShader(rect);
    canvas.drawCircle(p, radius, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(GlowMistPainter oldDelegate) =>
      oldDelegate.opacity != opacity || oldDelegate.progress != progress;
}

/// A bright blue-white radial burst (the flash in the tower window).
///
/// [progress] runs 0..1 once: the light jumps up quickly and then fades.
/// The widget is a square of [diameter]; the parent places it.
class WindowFlash extends StatelessWidget {
  const WindowFlash({
    super.key,
    required this.progress,
    required this.diameter,
  });

  final Animation<double> progress;
  final double diameter;

  /// Brightness for a flash time [t] (0..1): quick rise, slower fall.
  static double brightness(double t) {
    final x = t.clamp(0.0, 1.0);
    return x < 0.25 ? x / 0.25 : 1 - (x - 0.25) / 0.75;
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          width: diameter,
          height: diameter,
          child: CustomPaint(painter: _FlashPainter(progress)),
        ),
      ),
    );
  }
}

class _FlashPainter extends CustomPainter {
  _FlashPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    final b = WindowFlash.brightness(progress.value);
    if (b <= 0 || size.isEmpty) return;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 * (0.6 + 0.4 * b);
    final rect = Rect.fromCircle(center: c, radius: r);
    final shader = RadialGradient(
      colors: [
        Colors.white.withOpacity(b),
        const Color(0xFFBFD8FF).withOpacity(0.8 * b),
        const Color(0xFF5B8CFF).withOpacity(0),
      ],
      stops: const [0.0, 0.4, 1.0],
    ).createShader(rect);
    canvas.drawCircle(c, r, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_FlashPainter oldDelegate) => oldDelegate.progress != progress;
}
