import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/road_plans.dart' show Strike;
import 'finale/draw_kit.dart' show softGlow;
import 'wizard_view.dart' show wizardShakeOffset;

/// Timings of the twin-jar explosion, in milliseconds.
abstract class LabBlastTiming {
  static const int flashMs = 250;
  static const int shakeMs = 450;
  static const int smokeMs = 1600;
  static const int totalMs = smokeMs;
  static const double shakePx = 9;
}

/// The same short shake the Wizard's road uses, as a plan for [ms] after the
/// bang. Zero once it is over.
Offset labBlastShake(int ms) => wizardShakeOffset(
    const Strike(
        startMs: 0,
        flashMs: LabBlastTiming.flashMs,
        shakeMs: LabBlastTiming.shakeMs,
        shakeAmplitudePx: LabBlastTiming.shakePx,
        seed: 1),
    ms);

/// Opacity of the white-green flash [ms] after the bang: a quick peak, gone at
/// [LabBlastTiming.flashMs].
double labBlastFlash(int ms) {
  if (ms < 0 || ms >= LabBlastTiming.flashMs) return 0;
  final p = ms / LabBlastTiming.flashMs;
  return p < 0.2 ? p / 0.2 * 0.85 : 0.85 * (1 - (p - 0.2) / 0.8);
}

/// A flat veil over the whole scene, white with a green tint. Ignores taps.
class BlastFlash extends StatelessWidget {
  const BlastFlash({super.key, required this.t});

  /// 0..1 over [LabBlastTiming.totalMs].
  final Animation<double> t;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: t,
          builder: (_, __) {
            final o = labBlastFlash((t.value * LabBlastTiming.totalMs).round());
            if (o <= 0) return const SizedBox.shrink();
            return SizedBox.expand(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(colors: [
                    Color.fromRGBO(255, 255, 255, o),
                    Color.fromRGBO(190, 255, 200, o),
                  ]),
                ),
              ),
            );
          },
        ),
      );
}

/// A puff of dark smoke that grows and drifts up from [at] (the Wizard),
/// fading out. A handful of soft blobs, so it is cheap on an old laptop.
class BlastSmoke extends StatelessWidget {
  const BlastSmoke({super.key, required this.t, required this.at, required this.size});

  final Animation<double> t;
  final Offset at;

  /// About the Wizard's height in pixels; the puff scales with it.
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: t,
          builder: (_, __) => CustomPaint(
            size: Size.infinite,
            painter: _SmokePainter(t.value, at, size),
          ),
        ),
      );
}

class _SmokePainter extends CustomPainter {
  _SmokePainter(this.t, this.at, this.unit);
  final double t, unit;
  final Offset at;

  // Fixed blobs: angle (rad), distance, size and delay, so nothing flickers.
  static const List<List<double>> _blobs = [
    [-1.9, 0.10, 0.22, 0.00],
    [-1.3, 0.16, 0.28, 0.04],
    [-0.8, 0.08, 0.20, 0.08],
    [-1.6, 0.20, 0.32, 0.02],
    [-2.3, 0.14, 0.24, 0.06],
    [-1.1, 0.22, 0.26, 0.10],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    for (final b in _blobs) {
      final p = ((t - b[3]) / (1 - b[3])).clamp(0.0, 1.0);
      if (p <= 0) continue;
      final ease = Curves.easeOut.transform(p);
      final dir = Offset(math.cos(b[0]), math.sin(b[0]));
      final c = at + dir * (unit * b[1] * (0.4 + ease * 1.6)) +
          Offset(0, -unit * 0.25 * ease);
      final r = unit * b[2] * (0.5 + ease);
      final alpha = (1 - p) * 0.8;
      final rect = Rect.fromCircle(center: c, radius: r);
      // Dark, lighter at the top-left (the one light of the game).
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.35, -0.4),
              colors: [
                const Color(0xFF4A4540).withOpacity(alpha),
                const Color(0xFF16130F).withOpacity(alpha),
                const Color(0xFF16130F).withOpacity(0),
              ],
              stops: const [0.0, 0.55, 1.0],
            ).createShader(rect));
    }
    // A short ember glow at the start of the bang.
    if (t < 0.25) {
      softGlow(canvas, at, unit * 0.5,
          const Color(0xFFB8FFB0).withOpacity((1 - t / 0.25) * 0.6));
    }
  }

  @override
  bool shouldRepaint(_SmokePainter old) => old.t != t || old.at != at || old.unit != unit;
}
