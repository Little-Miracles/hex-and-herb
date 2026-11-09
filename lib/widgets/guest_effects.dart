import 'dart:math' as math;

import 'package:flutter/material.dart';

const Color kTealGlow = Color(0xFF4FD1C5);

/// A soft teal mist spot far down the centre road: a radial glow that sways
/// gently. [t] is a repeating 0..1 clock (one cycle is ~2.5 s). Code only.
class MistSpotPainter extends CustomPainter {
  const MistSpotPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final a = t * math.pi * 2;
    final r = size.width / 2;
    final c = Offset(
      size.width / 2 + math.sin(a) * r * 0.18,
      size.height / 2 + math.sin(a * 2) * r * 0.06,
    );
    final breathe = 0.85 + 0.15 * math.sin(a + 1.2);
    final radius = r * breathe;
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..shader = RadialGradient(colors: [
          kTealGlow.withOpacity(0.55),
          kTealGlow.withOpacity(0.22),
          kTealGlow.withOpacity(0.0),
        ], stops: const [
          0.0,
          0.45,
          1.0
        ]).createShader(Rect.fromCircle(center: c, radius: radius)),
    );
    // A second, smaller wisp drifting the other way.
    final c2 = Offset(
      size.width / 2 - math.sin(a + 0.8) * r * 0.22,
      size.height / 2 - r * 0.12 + math.cos(a) * r * 0.05,
    );
    canvas.drawCircle(
      c2,
      radius * 0.55,
      Paint()
        ..shader = RadialGradient(colors: [
          Colors.white.withOpacity(0.28),
          kTealGlow.withOpacity(0.0),
        ]).createShader(Rect.fromCircle(center: c2, radius: radius * 0.55)),
    );
  }

  @override
  bool shouldRepaint(MistSpotPainter oldDelegate) => oldDelegate.t != t;
}

/// The soft glow laid over a path while the rules name it. [pulse] 0..1.
class PathGlowPainter extends CustomPainter {
  const PathGlowPainter(this.pulse, this.color);
  final double pulse;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final a = 0.45 + 0.25 * pulse;
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(colors: [
          color.withOpacity(a),
          color.withOpacity(a * 0.45),
          color.withOpacity(0),
        ], stops: const [
          0.0,
          0.5,
          1.0
        ]).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(PathGlowPainter oldDelegate) =>
      oldDelegate.pulse != pulse || oldDelegate.color != color;
}

/// A small swirling whirlpool seen from the side: flat rings that turn and
/// shrink inward, plus a few splashes. [t] is a repeating 0..1 clock;
/// [strength] 0..1 fades the whole thing in and out.
class WhirlpoolPainter extends CustomPainter {
  const WhirlpoolPainter(this.t, this.strength);
  final double t;
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0) return;
    final c = Offset(size.width / 2, size.height / 2);
    for (var i = 0; i < 4; i++) {
      final p = (t + i / 4) % 1.0; // ring age
      final scale = 1.0 - p * 0.8;
      final rect = Rect.fromCenter(
        center: c,
        width: size.width * scale,
        height: size.height * scale,
      );
      final o = (math.sin(p * math.pi)) * 0.8 * strength;
      canvas.drawArc(
        rect,
        t * math.pi * 2 + i,
        math.pi * 1.5,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = kTealGlow.withOpacity(o),
      );
    }
    // Splashes: short arcs of drops jumping up and falling back.
    for (var i = 0; i < 6; i++) {
      final ph = (t * 2 + i / 6) % 1.0;
      final side = i.isEven ? -1.0 : 1.0;
      final x = c.dx + side * size.width * (0.18 + 0.05 * i) * (0.4 + ph);
      final y =
          c.dy - math.sin(ph * math.pi) * size.height * (0.7 + 0.15 * (i % 3));
      canvas.drawCircle(
        Offset(x, y),
        2.5,
        Paint()..color = Colors.white.withOpacity(0.75 * strength * (1 - ph)),
      );
    }
  }

  @override
  bool shouldRepaint(WhirlpoolPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.strength != strength;
}

/// Droplets flying off him while he turns. [t] is 0..1 over the turn.
/// At most [count] circles; positions are fixed by the index, no randomness.
class SplashDropsPainter extends CustomPainter {
  const SplashDropsPainter(this.t, {this.count = 12});
  final double t;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = Offset(size.width / 2, size.height * 0.45);
    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2 + 0.3;
      final speed = size.width * (0.35 + 0.25 * ((i * 7) % 5) / 4);
      final age = (t * 1.4 - (i % 4) * 0.08).clamp(0.0, 1.0);
      if (age <= 0) continue;
      final x = c.dx + math.cos(angle) * speed * age;
      final y = c.dy +
          math.sin(angle) * speed * age * 0.6 +
          size.height * 0.5 * age * age;
      canvas.drawCircle(
        Offset(x, y),
        3.0 - age,
        Paint()..color = kTealGlow.withOpacity(0.85 * (1 - age)),
      );
    }
  }

  @override
  bool shouldRepaint(SplashDropsPainter oldDelegate) => oldDelegate.t != t;
}

/// Drops that fall from him now and then while he waits. [t] repeats 0..1.
class FallingDropsPainter extends CustomPainter {
  const FallingDropsPainter(this.t, {this.count = 5, this.occasional = false});
  final double t;
  final int count;

  /// True: only a few drops are visible at a time ("occasional drops").
  final bool occasional;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < count; i++) {
      final ph = (t + i * 0.2 + (i % 2) * 0.07) % 1.0;
      if (occasional && ph > 0.5) continue;
      final p = occasional ? ph * 2 : ph;
      final x = size.width * (0.25 + 0.12 * i);
      final y = size.height * (0.45 + 0.5 * p * p);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 3.2, height: 5.0),
        Paint()..color = kTealGlow.withOpacity(0.8 * (1 - p)),
      );
    }
  }

  @override
  bool shouldRepaint(FallingDropsPainter oldDelegate) => oldDelegate.t != t;
}
