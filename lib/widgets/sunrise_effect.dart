import 'dart:math' as math;

import 'package:flutter/material.dart';

/// How bright each part of the farewell sunrise is at a moment of it.
/// All values are 0..1.
class SunriseLevels {
  const SunriseLevels({
    required this.rise,
    required this.disc,
    required this.rays,
    required this.glow,
    required this.bloom,
  });

  /// Rise of the disc (position and size), 0 below the moon, 1 at the peak.
  final double rise;

  /// Opacity of the disc and its halo.
  final double disc;

  /// Opacity of the turning rays.
  final double rays;

  /// The warm sky around the sun (and a light tint below).
  final double glow;

  /// The bright bloom that hides the swap to the empty crossroads.
  final double bloom;
}

/// The sunrise of the farewell (26 Nov): a disc rises from just under the
/// moon, rays turn around it, the sky warms from the sun outward; at the
/// peak the bloom is bright enough to hide the swap, then everything fades,
/// the disc last. Drawn in code, every size a fraction of the screen height.
class Sunrise {
  const Sunrise._();

  static const int upMs = 1500;
  static const int holdMs = 700;
  static const int downMs = 1000;
  static const int totalMs = upMs + holdMs + downMs;

  /// Controller values at the end of the rise and at the end of the hold.
  static const double peak = upMs / totalMs;
  static const double holdEnd = (upMs + holdMs) / totalMs;

  static double _ramp(double ms, double from, double to) =>
      ((ms - from) / (to - from)).clamp(0.0, 1.0);

  /// The levels at [t] in 0..1 of the whole sunrise.
  static SunriseLevels levels(double t) {
    final ms = t * totalMs;
    const down = upMs + holdMs;
    return SunriseLevels(
      rise: Curves.easeOut.transform(_ramp(ms, 0, upMs.toDouble())),
      disc: _ramp(ms, 0, 500) * (1 - _ramp(ms, down + 200, totalMs.toDouble())),
      rays: _ramp(ms, 500, upMs.toDouble()) *
          (1 - _ramp(ms, down.toDouble(), down + 600)),
      glow: Curves.easeIn.transform(_ramp(ms, 0, upMs.toDouble())) *
          (1 - _ramp(ms, down.toDouble(), down + 800)),
      bloom:
          _ramp(ms, 1000, 1350) * (1 - _ramp(ms, down.toDouble(), down + 600)),
    );
  }
}

/// Paints the sunrise over the whole screen. [sun] is where the moon is on
/// the screen.
class SunriseLayer extends StatelessWidget {
  const SunriseLayer({super.key, required this.t, required this.sun});

  final Animation<double> t;
  final Offset sun;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _SunrisePainter(t, sun), size: Size.infinite);
}

class _SunrisePainter extends CustomPainter {
  _SunrisePainter(this.t, this.sun) : super(repaint: t);

  final Animation<double> t;
  final Offset sun;

  static const Color _white = Color(0xFFFFFDF0);
  static const Color _gold = Color(0xFFFFD36B);
  static const Color _peach = Color(0xFFFFB38A);
  static const Color _pink = Color(0xFFF59AA8);

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final lv = Sunrise.levels(t.value);
    if (lv.glow <= 0 && lv.disc <= 0 && lv.bloom <= 0) return;
    final full = Offset.zero & size;

    // The disc starts just under the moon and rises a little as it grows.
    final centre = Offset(sun.dx, sun.dy + h * 0.12 * (1 - lv.rise));
    final radius = h * (0.035 + 0.04 * lv.rise);

    // The sky warms from the sun outward: gold near it, pink-peach far out.
    if (lv.glow > 0) {
      canvas.drawRect(
        full,
        Paint()
          ..shader = RadialGradient(colors: [
            _gold.withOpacity(0.80 * lv.glow),
            _peach.withOpacity(0.45 * lv.glow),
            _pink.withOpacity(0.18 * lv.glow),
            _pink.withOpacity(0),
          ], stops: const [
            0.0,
            0.35,
            0.7,
            1.0
          ]).createShader(Rect.fromCircle(center: centre, radius: h * 1.0)),
      );
      // The path and the pumpkins only get a light warm tint.
      canvas.drawRect(
        full,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _peach.withOpacity(0),
              _peach.withOpacity(0.14 * lv.glow),
            ],
          ).createShader(full),
      );
    }

    // Thin soft beams, slowly turning.
    if (lv.rays > 0) {
      final beam = Paint()
        ..shader = RadialGradient(colors: [
          _white.withOpacity(0.5 * lv.rays),
          _gold.withOpacity(0.18 * lv.rays),
          _gold.withOpacity(0),
        ], stops: const [
          0.0,
          0.5,
          1.0
        ]).createShader(Rect.fromCircle(center: centre, radius: h * 1.3))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, h * 0.004);
      final turn = t.value * Sunrise.totalMs / 1000 * 0.12; // rad per second
      const n = 14;
      for (var i = 0; i < n; i++) {
        final a = turn + i * 2 * math.pi / n;
        final len = h * (i.isEven ? 1.3 : 0.95);
        final half = i.isEven ? 0.030 : 0.020;
        final path = Path()
          ..moveTo(centre.dx + math.cos(a) * radius,
              centre.dy + math.sin(a) * radius)
          ..lineTo(centre.dx + math.cos(a - half) * len,
              centre.dy + math.sin(a - half) * len)
          ..lineTo(centre.dx + math.cos(a + half) * len,
              centre.dy + math.sin(a + half) * len)
          ..close();
        canvas.drawPath(path, beam);
      }
    }

    // The bloom: bright near the sun, still bright at the edges, so the swap
    // under it is not seen.
    if (lv.bloom > 0) {
      canvas.drawRect(
        full,
        Paint()
          ..shader = RadialGradient(colors: [
            _white.withOpacity(lv.bloom),
            _gold.withOpacity(0.97 * lv.bloom),
            _peach.withOpacity(0.93 * lv.bloom),
          ], stops: const [
            0.0,
            0.45,
            1.0
          ]).createShader(Rect.fromCircle(center: centre, radius: h * 1.2)),
      );
    }

    // The disc: white-gold core, soft warm halo.
    if (lv.disc > 0) {
      canvas.drawCircle(
        centre,
        radius * 4.2,
        Paint()
          ..shader = RadialGradient(colors: [
            _gold.withOpacity(0.55 * lv.disc),
            _gold.withOpacity(0),
          ]).createShader(
              Rect.fromCircle(center: centre, radius: radius * 4.2)),
      );
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [
            _white.withOpacity(lv.disc),
            const Color(0xFFFFEBA6).withOpacity(lv.disc),
            _gold.withOpacity(lv.disc),
          ], stops: const [
            0.0,
            0.65,
            1.0
          ]).createShader(Rect.fromCircle(center: centre, radius: radius)),
      );
    }
  }

  @override
  bool shouldRepaint(_SunrisePainter old) => old.sun != sun || old.t != t;
}
