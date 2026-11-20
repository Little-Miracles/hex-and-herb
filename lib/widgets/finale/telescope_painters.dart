import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'draw_kit.dart';

/// Proportions of the telescope close-up, as fractions of the square side.
abstract class TelescopeGeometry {
  static const double sky = 0.30; // radius of the night sky in the lens
  static const double innerIn = 0.30, innerOut = 0.36;
  static const double outerIn = 0.36, outerOut = 0.42;
  static const double rimIn = 0.42, rimOut = 0.48;

  /// Which ring a touch at [distance] from the centre (fraction of the side)
  /// turns: 0 inner (nearer the centre), 1 outer.
  static int ringAt(double distance) =>
      distance < (innerOut + outerOut) / 2 ? 0 : 1;
}

const Color _brass = Color(0xFFB8893A);
const Color _night = Color(0xFF141B3A);
const Color _silverBlue = Color(0xFFBFD8FF);

Path _annulus(Offset c, double rIn, double rOut) => Path()
  ..fillType = PathFillType.evenOdd
  ..addOval(Rect.fromCircle(center: c, radius: rOut))
  ..addOval(Rect.fromCircle(center: c, radius: rIn));

/// The fixed body of the close-up: the brass rim, the night sky and the lens
/// glass. The rings and the stars are drawn over it ([TelescopeRingsPainter],
/// [ConstellationPainter]) so they stay alive over a picture too.
class TelescopeBodyPainter extends CustomPainter {
  const TelescopeBodyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final rimOut = s * TelescopeGeometry.rimOut;
    final rimIn = s * TelescopeGeometry.rimIn;
    final sky = s * TelescopeGeometry.sky;

    // A soft shadow under the whole tube, offset to the lower right (light
    // from the top-left).
    canvas.drawCircle(
      c + Offset(s * 0.02, s * 0.03),
      rimOut * 1.02,
      Paint()
        ..color = Colors.black.withOpacity(0.5)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.02),
    );

    // Brass rim: a radial body lit from the top-left, a dark rim on the
    // shadow side, one strong specular streak (metal).
    final rimPath = _annulus(c, rimIn, rimOut);
    final rimRect = Rect.fromCircle(center: c, radius: rimOut);
    canvas.drawPath(
        rimPath, Paint()..shader = bodyGradient(rimRect, _brass, round: true).createShader(rimRect));
    rim(canvas, rimPath, _brass);
    _arcStreak(canvas, c, (rimIn + rimOut) / 2, (rimOut - rimIn) * 0.35, 0.65);

    // The night sky: lighter towards the upper left, a vignette at the edge.
    final skyRect = Rect.fromCircle(center: c, radius: sky);
    canvas.drawCircle(
      c,
      sky,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.4),
          radius: 1.05,
          colors: [Color(0xFF2B3A73), _night, Color(0xFF070A1C)],
          stops: [0.0, 0.6, 1.0],
        ).createShader(skyRect),
    );
    // A few faint background stars (fixed, so it does not flicker).
    final rnd = math.Random(7);
    final dot = Paint()..color = Colors.white.withOpacity(0.35);
    for (var i = 0; i < 40; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final r = math.sqrt(rnd.nextDouble()) * sky * 0.95;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * r,
          s * (0.0015 + rnd.nextDouble() * 0.002), dot);
    }
    // Lens glass: light rim on the lit side, dark on the shadow side, one
    // specular streak.
    final lens = Path()..addOval(skyRect);
    rim(canvas, lens, _night, lit: true);
    _arcStreak(canvas, c, sky * 0.82, sky * 0.06, 0.5);
  }

  /// A short curved highlight on the upper-left of a circle of radius [r].
  static void _arcStreak(
      Canvas canvas, Offset c, double r, double width, double strength) {
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(
      rect,
      math.pi * 1.08,
      math.pi * 0.32,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width
        ..color = Colors.white.withOpacity(strength),
    );
  }

  @override
  bool shouldRepaint(TelescopeBodyPainter oldDelegate) => false;
}

/// The two brass rings around the lens, each with a gem-like mark, and a
/// small fixed notch at the top that shows where the marks belong.
class TelescopeRingsPainter extends CustomPainter {
  const TelescopeRingsPainter({required this.inner, required this.outer});

  /// Angles in degrees, 0 = top, clockwise.
  final double inner, outer;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    _ring(canvas, c, s * TelescopeGeometry.innerIn, s * TelescopeGeometry.innerOut,
        inner, const Color(0xFFA47A32));
    _ring(canvas, c, s * TelescopeGeometry.outerIn, s * TelescopeGeometry.outerOut,
        outer, const Color(0xFFC29845));
    // The notch at the top of the brass rim.
    final top = c + Offset(0, -s * TelescopeGeometry.rimIn);
    final notch = Path()
      ..moveTo(top.dx - s * 0.018, top.dy - s * 0.03)
      ..lineTo(top.dx + s * 0.018, top.dy - s * 0.03)
      ..lineTo(top.dx, top.dy + s * 0.004)
      ..close();
    canvas.drawPath(
        notch,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF1C2), Color(0xFFE7C66A), Color(0xFF8C6420)],
          ).createShader(notch.getBounds()));
    rim(canvas, notch, const Color(0xFFE7C66A));
  }

  void _ring(Canvas canvas, Offset c, double rIn, double rOut, double deg,
      Color base) {
    final path = _annulus(c, rIn, rOut);
    final rect = Rect.fromCircle(center: c, radius: rOut);
    canvas.drawPath(path,
        Paint()..shader = bodyGradient(rect, base, round: true).createShader(rect));
    // Engraved ticks turn with the ring, so the turn is visible.
    final tick = Paint()
      ..color = Colors.black.withOpacity(0.28)
      ..strokeWidth = (rOut - rIn) * 0.06;
    final a0 = deg * math.pi / 180;
    for (var i = 0; i < 24; i++) {
      final a = a0 + i * math.pi / 12;
      final d = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(c + d * (rIn + (rOut - rIn) * 0.3),
          c + d * (rIn + (rOut - rIn) * 0.7), tick);
    }
    rim(canvas, path, base);
    // The mark: a small glowing silver-blue gem on the ring.
    final m = c + Offset(math.sin(a0), -math.cos(a0)) * ((rIn + rOut) / 2);
    final gemR = (rOut - rIn) * 0.36;
    softGlow(canvas, m, gemR * 2.6, _silverBlue.withOpacity(0.7));
    final gemRect = Rect.fromCircle(center: m, radius: gemR);
    canvas.drawCircle(
        m,
        gemR,
        Paint()
          ..shader = bodyGradient(gemRect, const Color(0xFF7FA8F0), round: true)
              .createShader(gemRect));
    rim(canvas, Path()..addOval(gemRect), const Color(0xFF7FA8F0), lit: true);
    canvas.drawCircle(m + Offset(-gemR * 0.35, -gemR * 0.35), gemR * 0.28,
        Paint()..color = Colors.white.withOpacity(0.75));
  }

  @override
  bool shouldRepaint(TelescopeRingsPainter oldDelegate) =>
      oldDelegate.inner != inner || oldDelegate.outer != outer;
}

/// The Water Bearer in the lens: [stars] are fractions of the square (from
/// data), joined in order. [light] 0 is faint, 1 is fully lit.
class ConstellationPainter extends CustomPainter {
  const ConstellationPainter({required this.stars, required this.light});

  final List<Offset> stars;
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    if (stars.isEmpty) return;
    final s = size.shortestSide;
    final o = Offset((size.width - s) / 2, (size.height - s) / 2);
    final pts = [for (final p in stars) o + Offset(p.dx * s, p.dy * s)];
    final alpha = 0.25 + 0.75 * light.clamp(0.0, 1.0);
    final line = Paint()
      ..color = _silverBlue.withOpacity(alpha * 0.6)
      ..strokeWidth = s * 0.004
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i + 1 < pts.length; i++) {
      canvas.drawLine(pts[i], pts[i + 1], line);
    }
    for (final p in pts) {
      softGlow(canvas, p, s * (0.02 + 0.03 * light), _silverBlue.withOpacity(alpha));
      canvas.drawCircle(p, s * 0.006, Paint()..color = Colors.white.withOpacity(alpha));
    }
  }

  @override
  bool shouldRepaint(ConstellationPainter oldDelegate) =>
      oldDelegate.light != light || oldDelegate.stars != stars;
}

/// The silver-blue beam from the lens centre to [to] (fractions of the box).
/// [t] 0..1 is how far it has grown.
class StarBeamPainter extends CustomPainter {
  const StarBeamPainter({required this.to, required this.t});

  final Offset to;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final from = size.center(Offset.zero);
    final end = Offset(to.dx * size.width, to.dy * size.height);
    final tip = Offset.lerp(from, end, t.clamp(0.0, 1.0))!;
    final w = size.shortestSide * 0.03;
    final shader = LinearGradient(colors: [
      _silverBlue.withOpacity(0.0),
      _silverBlue.withOpacity(0.85),
    ]).createShader(Rect.fromPoints(from, tip));
    canvas.drawLine(
        from,
        tip,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = shader
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.6));
    canvas.drawLine(
        from,
        tip,
        Paint()
          ..shader = shader
          ..strokeWidth = w * 0.25
          ..strokeCap = StrokeCap.round);
    softGlow(canvas, tip, w * 2.2, _silverBlue);
  }

  @override
  bool shouldRepaint(StarBeamPainter oldDelegate) => oldDelegate.t != t || oldDelegate.to != to;
}

/// The crystal vial: glass with light and dark rims, a cork, one strong
/// specular streak and a contact shadow. The starlight inside is drawn by
/// [VialFillPainter] so it stays alive over a picture too.
class VialPainter extends CustomPainter {
  const VialPainter();

  /// The glass outline in a box of [size] (also used by the fill).
  static Path glass(Size size) {
    final w = size.width, h = size.height;
    return Path()
      ..moveTo(w * 0.38, h * 0.16)
      ..lineTo(w * 0.38, h * 0.38)
      ..cubicTo(w * 0.10, h * 0.46, w * 0.06, h * 0.62, w * 0.08, h * 0.74)
      ..cubicTo(w * 0.12, h * 0.92, w * 0.30, h * 0.95, w * 0.5, h * 0.95)
      ..cubicTo(w * 0.70, h * 0.95, w * 0.88, h * 0.92, w * 0.92, h * 0.74)
      ..cubicTo(w * 0.94, h * 0.62, w * 0.90, h * 0.46, w * 0.62, h * 0.38)
      ..lineTo(w * 0.62, h * 0.16)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    contactShadow(canvas, Rect.fromLTRB(w * 0.12, h * 0.90, w * 0.88, h * 0.955));
    final path = glass(size);
    final bounds = path.getBounds();
    // Clear glass: mostly see-through, a little lighter on the lit side.
    canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withOpacity(0.32),
              const Color(0xFFB9CBE8).withOpacity(0.16),
              const Color(0xFF39486B).withOpacity(0.32),
            ],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(bounds));
    rim(canvas, path, const Color(0xFF9FB4D8), lit: true);
    specular(canvas, Rect.fromLTRB(w * 0.08, h * 0.42, w * 0.6, h * 0.92), 0.6);
    // Cork (wood: a weak highlight).
    final cork = RRect.fromRectAndRadius(
        Rect.fromLTRB(w * 0.34, h * 0.04, w * 0.66, h * 0.19),
        Radius.circular(w * 0.05));
    canvas.drawRRect(
        cork,
        Paint()
          ..shader = bodyGradient(cork.outerRect, const Color(0xFFA9794A))
              .createShader(cork.outerRect));
    rim(canvas, Path()..addRRect(cork), const Color(0xFFA9794A));
    specular(canvas, cork.outerRect, 0.2);
  }

  @override
  bool shouldRepaint(VialPainter oldDelegate) => false;
}

/// The starlight in the vial: [fill] 0 (empty) to 1 (full). Lighter at the
/// top surface, a bright meniscus line, and an additive glow.
class VialFillPainter extends CustomPainter {
  const VialFillPainter({required this.fill});

  final double fill;

  @override
  void paint(Canvas canvas, Size size) {
    final f = fill.clamp(0.0, 1.0);
    if (f <= 0) return;
    final w = size.width, h = size.height;
    final bottom = h * 0.94;
    final topFull = h * 0.46;
    final level = bottom - (bottom - topFull) * f;
    final glass = VialPainter.glass(size);
    final body = Rect.fromLTRB(0, level, w, bottom);
    canvas.save();
    canvas.clipPath(glass);
    canvas.drawRect(
        body,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFCFE0FF), Color(0xFF7FA3E8), Color(0xFF3F5DB0)],
            stops: [0.0, 0.35, 1.0],
          ).createShader(body));
    canvas.restore();
    // The meniscus: a bright line across the glass at the level.
    final half = _halfWidthAt(level / h) * w;
    meniscus(
        canvas,
        Rect.fromLTRB(w / 2 - half, level, w / 2 + half, level + h * 0.03),
        color: Colors.white);
    softGlow(canvas, Offset(w / 2, (level + bottom) / 2), w * 0.7 * (0.4 + 0.6 * f),
        _silverBlue.withOpacity(0.28));
    // The glass highlight stays on top of the liquid.
    specular(canvas, Rect.fromLTRB(w * 0.08, h * 0.42, w * 0.6, h * 0.92), 0.6);
  }

  /// Rough inner half width of the glass at height fraction [y].
  static double _halfWidthAt(double y) {
    if (y < 0.38) return 0.10;
    if (y < 0.5) return 0.10 + (y - 0.38) / 0.12 * 0.26;
    if (y < 0.82) return 0.38;
    return 0.38 - (y - 0.82) / 0.12 * 0.2;
  }

  @override
  bool shouldRepaint(VialFillPainter oldDelegate) => oldDelegate.fill != fill;
}

/// A curved hint arrow on each ring that is not at the top yet: it starts at
/// the ring's mark and points the short way to the top, so the player sees
/// which way to drag (or that a tap turns it that way).
class RingHintPainter extends CustomPainter {
  const RingHintPainter({required this.inner, required this.outer, this.only});
  final double inner, outer;

  /// Draw only this ring's arrow (0 inner, 1 outer); null draws both.
  final int? only;

  /// The longest arrow, in degrees of the ring.
  static const double maxSweepDeg = 40;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final c = size.center(Offset.zero);
    if (only == null || only == 0) {
      _arrow(canvas, c,
          side * (TelescopeGeometry.innerIn + TelescopeGeometry.innerOut) / 2,
          inner, side);
    }
    if (only == null || only == 1) {
      _arrow(canvas, c,
          side * (TelescopeGeometry.outerIn + TelescopeGeometry.outerOut) / 2,
          outer, side);
    }
  }

  void _arrow(Canvas canvas, Offset c, double r, double angleDeg, double side) {
    if (angleDeg.abs() <= 8) return; // already at the top
    final sweepDeg = math.min(angleDeg.abs() - 4, maxSweepDeg);
    if (sweepDeg <= 2) return;
    final dir = angleDeg > 0 ? -1.0 : 1.0; // towards the top
    final start = (angleDeg - 90) * math.pi / 180;
    final sweep = dir * sweepDeg * math.pi / 180;
    final rect = Rect.fromCircle(center: c, radius: r);
    final w = math.max(2.0, side * 0.012);
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 3
      ..color = _silverBlue.withOpacity(0.25)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w
      ..color = _silverBlue.withOpacity(0.9);
    canvas.drawArc(rect, start, sweep, false, glow);
    canvas.drawArc(rect, start, sweep, false, line);
    // The head at the end of the arc, along the direction of travel.
    final end = start + sweep;
    final tip = c + Offset(math.cos(end), math.sin(end)) * r;
    final tangent = Offset(-math.sin(end), math.cos(end)) * dir;
    final normal = Offset(math.cos(end), math.sin(end));
    final head = side * 0.03;
    final path = Path()
      ..moveTo(tip.dx + tangent.dx * head, tip.dy + tangent.dy * head)
      ..lineTo(tip.dx + normal.dx * head * 0.7, tip.dy + normal.dy * head * 0.7)
      ..lineTo(tip.dx - normal.dx * head * 0.7, tip.dy - normal.dy * head * 0.7)
      ..close();
    canvas.drawPath(path, Paint()..color = _silverBlue.withOpacity(0.95));
  }

  @override
  bool shouldRepaint(RingHintPainter oldDelegate) =>
      oldDelegate.inner != inner ||
      oldDelegate.outer != outer ||
      oldDelegate.only != only;
}

/// The sand-gold timer ring around the brass rim: a faint track and an arc
/// that shrinks clockwise from the top as the time runs out ([fraction] 1 is
/// full, 0 is empty). Metallic gradient lit from the top-left, a thin dark
/// rim, a soft additive glow; the last fifth turns amber.
class TelescopeTimerPainter extends CustomPainter {
  const TelescopeTimerPainter({required this.fraction});
  final double fraction;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final w = math.max(3.0, s * 0.012);
    final r = s * 0.5 - w * 0.5 - 1;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..color = const Color(0xFF3A2E14).withOpacity(0.55));
    final f = fraction.clamp(0.0, 1.0);
    if (f <= 0) return;
    final late = f < 0.2;
    final light = late ? const Color(0xFFFFC27A) : const Color(0xFFF6E3A6);
    final mid = late ? const Color(0xFFE08A3C) : const Color(0xFFD8B25A);
    final dark = late ? const Color(0xFF8A4A18) : const Color(0xFF8C6A25);
    final sweep = 2 * math.pi * f;
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 2.6
      ..blendMode = BlendMode.plus
      ..color = mid.withOpacity(0.28)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, glow);
    // Dark edge first (the rim on the shadow side), then the lit body.
    canvas.drawArc(
        rect.translate(0.6, 0.6),
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w
          ..color = dark.withOpacity(0.9));
    canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w * 0.85
          ..shader = SweepGradient(
            // The lit side is the upper left: light there, dark opposite.
            colors: [mid, dark, mid, light, light, mid],
            stops: const [0.0, 0.2, 0.45, 0.7, 0.85, 1.0],
            transform: const GradientRotation(-math.pi / 2),
          ).createShader(rect));
  }

  @override
  bool shouldRepaint(TelescopeTimerPainter oldDelegate) =>
      oldDelegate.fraction != fraction;
}
