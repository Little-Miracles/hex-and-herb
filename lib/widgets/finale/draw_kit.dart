import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Shared helpers for code-drawn objects. They follow
/// `.kiro/steering/drawing.md`: one light from the top-left, gradients, one
/// specular streak, rims, contact shadows, menisci and additive glows.
const Alignment lightDirection = Alignment.topLeft;

Color _shade(Color c, double amount) {
  final hsl = HSLColor.fromColor(c);
  return hsl
      .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
      .toColor();
}

/// A body gradient lit from the top-left: lighter on the lit side, darker on
/// the opposite side. [round] gives a radial gradient, else a linear one.
Gradient bodyGradient(Rect rect, Color base, {bool round = false}) {
  final lit = _shade(base, 0.16);
  final dark = _shade(base, -0.16);
  if (round) {
    return RadialGradient(
      center: const Alignment(-0.4, -0.4),
      radius: 1.0,
      colors: [lit, base, dark],
      stops: const [0.0, 0.5, 1.0],
    );
  }
  return LinearGradient(
    begin: lightDirection,
    end: Alignment.bottomRight,
    colors: [lit, base, dark],
    stops: const [0.0, 0.5, 1.0],
  );
}

/// One specular streak on the lit (upper-left) side of [rect].
/// [strength] is the opacity: 0.5 to 0.8 for glass and metal, 0.15 to 0.3 for
/// wood and cloth.
void specular(Canvas canvas, Rect rect, double strength) {
  final streak = RRect.fromRectAndRadius(
    Rect.fromLTWH(
      rect.left + rect.width * 0.14,
      rect.top + rect.height * 0.12,
      rect.width * 0.12,
      rect.height * 0.38,
    ),
    Radius.circular(rect.width * 0.06),
  );
  canvas.drawRRect(
    streak,
    Paint()..color = Colors.white.withOpacity(strength.clamp(0.0, 1.0)),
  );
}

/// A thin rim around [path]: dark on the shadow side (lower right). When
/// [lit] is true (glass) a light rim is also drawn on the lit side.
void rim(Canvas canvas, Path path, Color base, {bool lit = false}) {
  final bounds = path.getBounds();
  canvas.save();
  canvas.clipPath(path);
  final width = (bounds.shortestSide * 0.04).clamp(1.0, 6.0);
  final darkRim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width * 2
    ..shader = LinearGradient(
      begin: lightDirection,
      end: Alignment.bottomRight,
      colors: [Colors.transparent, Colors.transparent, _shade(base, -0.3)],
      stops: const [0.0, 0.55, 1.0],
    ).createShader(bounds);
  canvas.drawPath(path, darkRim);
  if (lit) {
    final lightRim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 2
      ..shader = LinearGradient(
        begin: lightDirection,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withOpacity(0.55),
          Colors.transparent,
          Colors.transparent,
        ],
        stops: const [0.0, 0.4, 1.0],
      ).createShader(bounds);
    canvas.drawPath(path, lightRim);
  }
  canvas.restore();
}

/// A soft dark ellipse under [footprint] plus a darker strip at the contact.
void contactShadow(Canvas canvas, Rect footprint) {
  final ellipse = Rect.fromCenter(
    center: footprint.bottomCenter,
    width: footprint.width * 1.1,
    // Never thinner than a soft pool: a fraction of the width, so a flat
    // footprint still gives a visible ellipse.
    height: math.max(footprint.height * 0.35, footprint.width * 0.16),
  );
  // A radial gradient is a circle of the shorter side, so draw a unit circle
  // stretched to the ellipse.
  canvas.save();
  canvas.translate(ellipse.center.dx, ellipse.center.dy);
  canvas.scale(ellipse.width / 2, ellipse.height / 2);
  final unit = Rect.fromCircle(center: Offset.zero, radius: 1);
  canvas.drawCircle(
    Offset.zero,
    1,
    Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.black.withOpacity(0.45),
          Colors.black.withOpacity(0.0),
        ],
      ).createShader(unit),
  );
  canvas.restore();
  final strip = Rect.fromCenter(
    center: footprint.bottomCenter,
    width: footprint.width * 0.7,
    height: (footprint.height * 0.03).clamp(1.0, 4.0),
  );
  canvas.drawRect(strip, Paint()..color = Colors.black.withOpacity(0.55));
}

/// The thin bright line at the top surface of a liquid. [surface] is the
/// liquid's top edge as a rect (its top line is used).
void meniscus(Canvas canvas, Rect surface, {Color color = Colors.white}) {
  canvas.drawLine(
    surface.topLeft,
    surface.topRight,
    Paint()
      ..color = color.withOpacity(0.8)
      ..strokeWidth = (surface.height * 0.12).clamp(1.0, 3.0)
      ..strokeCap = StrokeCap.round,
  );
}

/// An additive soft glow: a radial gradient fading to fully transparent.
void softGlow(Canvas canvas, Offset center, double radius, Color color) {
  final rect = Rect.fromCircle(center: center, radius: radius);
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(
        colors: [
          color.withOpacity(0.7),
          color.withOpacity(0.25),
          color.withOpacity(0.0),
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(rect),
  );
}
