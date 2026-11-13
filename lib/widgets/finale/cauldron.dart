import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/slot_config.dart';
import 'draw_kit.dart';
import 'slot_art.dart';

/// The cauldron on a small tripod in the `cauldron` picture slot. The iron
/// body is drawn in code (drawing rules: light from the top-left, gradients,
/// specular, rim, contact shadow, soft fire glow). The water, the ladle and
/// the finishing glow are always drawn in code over it, so they work over a
/// picture too.
class CauldronArt extends StatelessWidget {
  const CauldronArt({
    super.key,
    required this.size,
    required this.liquid,
    required this.fill,
    required this.glow,
    required this.ladleTurns,
    this.flicker,
    this.slots,
  });

  /// Tests pass the slot data; the app reads the shared file.
  final SlotConfig? slots;

  /// Width and height of the slot box (the cauldron is square).
  final double size;

  /// The water ellipse, as fractions of the box (`cauldron_liquid`).
  final Rect liquid;

  /// 0 = cold grey water, 1 = emerald.
  final double fill;

  /// 0..1 finishing glow.
  final double glow;

  /// The ladle's angle in full turns; null = no ladle in the pot.
  final double? ladleTurns;

  /// Drives the fire flicker; null = still.
  final Listenable? flicker;

  static const Key liquidKey = Key('cauldron_liquid');

  @override
  Widget build(BuildContext context) {
    return SlotArt(
      slot: 'cauldron',
      config: slots,
      width: size,
      height: size,
      fallback: CustomPaint(painter: CodeCauldronPainter(repaint: flicker)),
      overlay: CustomPaint(
        key: liquidKey,
        painter: CauldronLiquidPainter(
          liquid: liquid,
          fill: fill,
          glow: glow,
          ladleTurns: ladleTurns,
        ),
      ),
    );
  }
}

const Color _iron = Color(0xFF3B3B46);

/// The tripod, the iron pot, its rim and the fire under it.
class CodeCauldronPainter extends CustomPainter {
  CodeCauldronPainter({Listenable? repaint}) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset p(double x, double y) => Offset(x * w, y * h);

    // Contact shadow on the ground, with the darker strip where the feet
    // touch.
    contactShadow(canvas, Rect.fromLTWH(w * 0.2, h * 0.9, w * 0.6, h * 0.06));

    // Tripod legs (dark iron, lit edge on the left).
    final leg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.035
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Color(0xFF55555F), Color(0xFF22222A)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawLine(p(0.24, 0.66), p(0.16, 0.95), leg);
    canvas.drawLine(p(0.76, 0.66), p(0.84, 0.95), leg);
    canvas.drawLine(p(0.5, 0.74), p(0.5, 0.96), leg);

    // Fire under the pot: a soft additive glow, never a hard circle.
    final t = (math.sin(DateTime.now().millisecondsSinceEpoch / 140.0) + 1) / 2;
    softGlow(canvas, p(0.5, 0.86), w * (0.26 + 0.03 * t),
        const Color(0xFFFF8A2A));
    softGlow(canvas, p(0.5, 0.88), w * 0.12, const Color(0xFFFFD27A));

    // The pot body.
    final body = Path()
      ..moveTo(w * 0.12, h * 0.34)
      ..cubicTo(w * 0.02, h * 0.50, w * 0.12, h * 0.80, w * 0.5, h * 0.84)
      ..cubicTo(w * 0.88, h * 0.80, w * 0.98, h * 0.50, w * 0.88, h * 0.34)
      ..close();
    final bounds = body.getBounds();
    canvas.drawPath(
      body,
      Paint()..shader = bodyGradient(bounds, _iron, round: true).createShader(bounds),
    );
    rim(canvas, body, _iron);
    // Iron is dull metal: a medium streak on the lit side.
    specular(canvas, bounds, 0.5);

    // The mouth: a dark inside and a lighter lip.
    final mouth = Rect.fromLTWH(w * 0.12, h * 0.24, w * 0.76, h * 0.20);
    canvas.drawOval(
      mouth,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF17171C), Color(0xFF0B0B0E)],
        ).createShader(mouth),
    );
    canvas.drawOval(
      mouth,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.03
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8A8A96), Color(0xFF4B4B56), Color(0xFF2A2A31)],
        ).createShader(mouth),
    );
  }

  @override
  bool shouldRepaint(CodeCauldronPainter oldDelegate) => false;
}

/// The water, the ladle and the finishing glow over the cauldron's mouth.
class CauldronLiquidPainter extends CustomPainter {
  const CauldronLiquidPainter({
    required this.liquid,
    required this.fill,
    required this.glow,
    required this.ladleTurns,
  });

  final Rect liquid;
  final double fill, glow;
  final double? ladleTurns;

  static const Color cold = Color(0xFF55707F);
  static const Color emerald = Color(0xFF1FA86F);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(
      liquid.left * size.width,
      liquid.top * size.height,
      liquid.width * size.width,
      liquid.height * size.height,
    );
    final base = Color.lerp(cold, emerald, fill.clamp(0.0, 1.0))!;
    // Lighter at the surface, darker toward the edge on the shadow side.
    canvas.drawOval(
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.5),
          radius: 1.0,
          colors: [
            Color.lerp(base, Colors.white, 0.35)!,
            base,
            Color.lerp(base, Colors.black, 0.35)!,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(r),
    );
    // The thin bright meniscus along the far edge of the surface.
    canvas.drawArc(
      r.deflate(r.height * 0.04),
      math.pi * 1.08,
      math.pi * 0.84,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = (r.height * 0.06).clamp(1.0, 3.0)
        ..color = Colors.white.withOpacity(0.75),
    );

    // The ladle: a handle turning around the middle of the surface.
    final turns = ladleTurns;
    if (turns != null) {
      final a = turns * 2 * math.pi;
      final c = r.center;
      final tip = Offset(
        c.dx + math.cos(a) * r.width * 0.3,
        c.dy + math.sin(a) * r.height * 0.3,
      );
      final end = Offset(
        c.dx + math.cos(a) * r.width * 0.62,
        c.dy + math.sin(a) * r.height * 0.62 - r.height * 0.9,
      );
      canvas.drawLine(
        tip,
        end,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = (size.width * 0.03).clamp(2.0, 8.0)
          ..shader = const LinearGradient(
            colors: [Color(0xFFB07A45), Color(0xFF6B4423)],
          ).createShader(Rect.fromPoints(tip, end).inflate(2)),
      );
      canvas.drawCircle(
        tip,
        size.width * 0.03,
        Paint()
          ..shader = bodyGradient(
                  Rect.fromCircle(center: tip, radius: size.width * 0.03),
                  const Color(0xFF8A5A2E),
                  round: true)
              .createShader(
                  Rect.fromCircle(center: tip, radius: size.width * 0.03)),
      );
    }

    if (glow > 0) {
      // The layer carries the fade; the glows inside stay additive.
      canvas.saveLayer(Offset.zero & size,
          Paint()..color = Colors.white.withOpacity(glow.clamp(0.0, 1.0)));
      softGlow(canvas, r.center, size.width * 0.5, const Color(0xFFD9B8FF));
      softGlow(canvas, r.center, size.width * 0.25, const Color(0xFFFFD866));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(CauldronLiquidPainter oldDelegate) =>
      oldDelegate.fill != fill ||
      oldDelegate.glow != glow ||
      oldDelegate.ladleTurns != ladleTurns ||
      oldDelegate.liquid != liquid;
}
