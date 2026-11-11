import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../game/kick_plan.dart' show burstRayLengths, popScale;
import 'tr_text.dart';

/// The comic "BAM!" burst: a spiky star with rays of different lengths,
/// bright yellow with a white middle, a thick red-orange outline and a dark
/// outer edge, the word in big bold letters in the centre. Small sparks fly
/// off the tips.
///
/// Pure function of its inputs: [msSinceHit] drives the pop-in and the
/// flicker, [seed] shapes the rays. Drawn with paths only, so it is light.
class BamBurst extends StatelessWidget {
  const BamBurst({
    super.key,
    required this.text,
    required this.radius,
    required this.msSinceHit,
    required this.popMs,
    required this.flickerMs,
    required this.rays,
    required this.sparks,
    required this.seed,
  });

  /// English source of the word; translated on the fly.
  final String text;

  /// Full radius of the burst in pixels.
  final double radius;
  final int msSinceHit;
  final int popMs;

  /// While [msSinceHit] is below this, the burst jitters and crackles.
  final int flickerMs;
  final int rays;
  final int sparks;
  final int seed;

  /// Which 45 ms step of the flicker we are in (changes the jitter).
  static int stepOf(int ms) => ms ~/ 45;

  @override
  Widget build(BuildContext context) {
    final scale = popScale(msSinceHit, popMs);
    if (scale <= 0) return const SizedBox.shrink();
    final lively = msSinceHit < flickerMs;
    final step = lively ? stepOf(msSinceHit) : 0;
    final crackle = lively && (step * 7 + seed) % 3 == 0 ? 0.8 : 1.0;
    final fontSize = radius * 0.62;
    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      letterSpacing: 2,
      height: 1,
    );
    return IgnorePointer(
      child: Opacity(
        opacity: crackle,
        child: SizedBox(
          width: radius * 2.6,
          height: radius * 2.6,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(radius * 2.6),
                painter: BamBurstPainter(
                  radius: radius * scale,
                  rays: rays,
                  sparks: sparks,
                  seed: seed,
                  step: step,
                  sparkProgress:
                      (msSinceHit / math.max(1, flickerMs)).clamp(0.0, 1.0),
                  lively: lively,
                ),
              ),
              Transform.scale(
                scale: scale,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(
                      text,
                      style: base.copyWith(
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = fontSize * 0.2
                          ..strokeJoin = StrokeJoin.round
                          ..color = const Color(0xFF2B1209),
                      ),
                    ),
                    Text(text,
                        style: base.copyWith(color: const Color(0xFFE5301B))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BamBurstPainter extends CustomPainter {
  const BamBurstPainter({
    required this.radius,
    required this.rays,
    required this.sparks,
    required this.seed,
    required this.step,
    required this.sparkProgress,
    required this.lively,
  });

  final double radius;
  final int rays;
  final int sparks;
  final int seed;

  /// Flicker step; a new step re-rolls the small jitter of the rays.
  final int step;
  final double sparkProgress;
  final bool lively;

  /// The star outline: [rays] tips (different lengths) with a notch between
  /// each pair. Jitter moves the tips a little in length and angle.
  Path star(Offset c, double r, double innerRatio,
      {double jitter = 0, int salt = 0}) {
    final lengths = burstRayLengths(seed, rays);
    final j = math.Random(seed * 31 + step * 977 + salt);
    final path = Path();
    for (var i = 0; i < rays; i++) {
      final a0 = 2 * math.pi * i / rays;
      final tipLen = lengths[i] * (1 + jitter * (j.nextDouble() - 0.5) * 0.3);
      final tipA = a0 + jitter * (j.nextDouble() - 0.5) * 0.12;
      final notchA = a0 + math.pi / rays;
      final tip = c + Offset(math.cos(tipA), math.sin(tipA)) * (r * tipLen);
      final notch = c +
          Offset(math.cos(notchA), math.sin(notchA)) *
              (r * innerRatio * (0.9 + 0.2 * lengths[(i + 1) % rays]));
      if (i == 0) {
        path.moveTo(tip.dx, tip.dy);
      } else {
        path.lineTo(tip.dx, tip.dy);
      }
      path.lineTo(notch.dx, notch.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (radius <= 0) return;
    final c = size.center(Offset.zero);
    final jitter = lively ? 1.0 : 0.0;
    final outer = star(c, radius, 0.5, jitter: jitter);

    // Dark outer edge, red-orange outline, yellow fill, white inner part.
    canvas.drawPath(
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = radius * 0.14
          ..strokeJoin = StrokeJoin.miter
          ..color = const Color(0xFF2B1209));
    canvas.drawPath(
        outer,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = radius * 0.08
          ..strokeJoin = StrokeJoin.miter
          ..color = const Color(0xFFE8501A));
    canvas.drawPath(outer, Paint()..color = const Color(0xFFFFD21F));
    canvas.drawPath(star(c, radius * 0.62, 0.62, jitter: jitter, salt: 5),
        Paint()..color = const Color(0xFFFFF7DC));

    // Sparks fly off the tips and fade.
    final r = math.Random(seed);
    final lengths = burstRayLengths(seed, rays);
    final fade = (1 - sparkProgress).clamp(0.0, 1.0);
    for (var i = 0; i < sparks; i++) {
      final tipIndex = r.nextInt(rays);
      final a = 2 * math.pi * tipIndex / rays + (r.nextDouble() - 0.5) * 0.3;
      final speed = 0.25 + 0.5 * r.nextDouble();
      final dist = radius * (lengths[tipIndex] + speed * sparkProgress);
      final p = c + Offset(math.cos(a), math.sin(a)) * dist;
      canvas.drawCircle(
          p,
          radius * 0.035 * (0.6 + r.nextDouble()),
          Paint()
            ..color = (i.isEven
                    ? const Color(0xFFFFF7DC)
                    : const Color(0xFFFFB02E))
                .withOpacity(fade));
    }
  }

  @override
  bool shouldRepaint(BamBurstPainter oldDelegate) =>
      oldDelegate.radius != radius ||
      oldDelegate.step != step ||
      oldDelegate.sparkProgress != sparkProgress ||
      oldDelegate.seed != seed ||
      oldDelegate.rays != rays;
}
