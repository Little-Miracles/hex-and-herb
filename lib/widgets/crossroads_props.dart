import 'package:flutter/material.dart' hide Text;

import '../theme.dart';
import 'tr_text.dart';

/// A simple wooden signpost drawn in code: a post and a plank with the label.
/// [pointsLeft] decides which way the plank's pointed end faces.
class Signpost extends StatelessWidget {
  const Signpost({
    super.key,
    required this.label,
    required this.pointsLeft,
    required this.onTap,
    required this.height,
  });

  final String label;
  final bool pointsLeft;
  final VoidCallback onTap;

  /// Total height in logical pixels (width is 1.6x).
  final double height;

  @override
  Widget build(BuildContext context) {
    final h = height < 70 ? 70.0 : height; // keep it tappable and readable
    final w = h * 1.6;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _SignpostPainter(pointsLeft)),
              ),
              Positioned(
                left: w * (pointsLeft ? 0.17 : 0.07),
                right: w * (pointsLeft ? 0.07 : 0.17),
                top: h * 0.06,
                height: h * 0.42,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: HexColors.buttonLabel(fontSize: 18, color: HexColors.parchment),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SignpostPainter extends CustomPainter {
  const _SignpostPainter(this.pointsLeft);
  final bool pointsLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final wood = Paint()..color = const Color(0xFF5A3C20);
    final woodLight = Paint()..color = const Color(0xFF7A5230);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF2A1A0A);

    // Post.
    final post = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.46, h * 0.20, w * 0.08, h * 0.80),
      const Radius.circular(3),
    );
    canvas.drawRRect(post, wood);
    canvas.drawRRect(post, edge);

    // Plank with a pointed end.
    final l = w * 0.02, r = w * 0.98, t = h * 0.04, b = h * 0.50;
    final tip = h * 0.22;
    final plank = Path();
    if (pointsLeft) {
      plank
        ..moveTo(l, (t + b) / 2)
        ..lineTo(l + tip, t)
        ..lineTo(r, t)
        ..lineTo(r, b)
        ..lineTo(l + tip, b)
        ..close();
    } else {
      plank
        ..moveTo(r, (t + b) / 2)
        ..lineTo(r - tip, t)
        ..lineTo(l, t)
        ..lineTo(l, b)
        ..lineTo(r - tip, b)
        ..close();
    }
    canvas.drawShadow(plank, Colors.black, 4, true);
    canvas.drawPath(plank, woodLight);
    canvas.drawPath(plank, edge);
    // Wood grain.
    final grain = Paint()
      ..color = const Color(0x332A1A0A)
      ..strokeWidth = 1.2;
    for (final f in [0.3, 0.55, 0.78]) {
      final y = t + (b - t) * f;
      canvas.drawLine(Offset(l + tip, y), Offset(r - tip * 0.3, y), grain);
    }
  }

  @override
  bool shouldRepaint(_SignpostPainter old) => old.pointsLeft != pointsLeft;
}

/// A softly glowing pumpkin drawn in code; the far, wrong path. At least a
/// 44 px tap target.
class GlowingPumpkin extends StatelessWidget {
  const GlowingPumpkin({
    super.key,
    required this.glow,
    required this.onTap,
    required this.size,
  });

  final Animation<double> glow;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = size < 44 ? 44.0 : size;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: s,
        height: s,
        child: AnimatedBuilder(
          animation: glow,
          builder: (_, __) => CustomPaint(painter: PumpkinPainter(glow.value)),
        ),
      ),
    );
  }
}

/// The same pumpkin, small and without a tap target (the stump's jack-o'-
/// lanterns). Fills the box it is given.
class SmallPumpkin extends StatelessWidget {
  const SmallPumpkin({super.key, required this.glow});
  final Animation<double> glow;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: glow,
        builder: (_, __) => CustomPaint(painter: PumpkinPainter(glow.value)),
      );
}

/// Face of the painted jack-o'-lantern.
enum PumpkinFace { normal, winkLeft, grin }

class PumpkinPainter extends CustomPainter {
  const PumpkinPainter(this.t, {this.face = PumpkinFace.normal});
  final double t; // 0..1 pulse
  final PumpkinFace face;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.58);
    final r = size.width * 0.30;
    final pulse = 0.55 + 0.45 * t;
    canvas.drawCircle(
      c,
      r * 2.1,
      Paint()
        ..color = const Color(0xFFFF8C00).withOpacity(0.38 * pulse)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.9),
    );
    // Body: three overlapping ribs.
    final body = Paint()..color = const Color(0xFFE8730C);
    canvas.drawOval(Rect.fromCenter(center: c, width: r * 2, height: r * 1.7), body);
    canvas.drawOval(
        Rect.fromCenter(center: c.translate(-r * 0.55, 0), width: r * 1.2, height: r * 1.7),
        Paint()..color = const Color(0xFFF58A1F));
    canvas.drawOval(
        Rect.fromCenter(center: c.translate(r * 0.55, 0), width: r * 1.2, height: r * 1.7),
        Paint()..color = const Color(0xFFF58A1F));
    // Stem.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(c.dx, c.dy - r * 0.95), width: r * 0.28, height: r * 0.45),
        Radius.circular(r * 0.1),
      ),
      Paint()..color = const Color(0xFF3F5A1E),
    );
    // Glowing face.
    final facePaint = Paint()..color = const Color(0xFFFFE08A).withOpacity(0.6 + 0.4 * pulse);
    final eyeL = Path()
      ..moveTo(c.dx - r * 0.55, c.dy - r * 0.1)
      ..lineTo(c.dx - r * 0.2, c.dy - r * 0.1)
      ..lineTo(c.dx - r * 0.38, c.dy - r * 0.42)
      ..close();
    final eyeR = Path()
      ..moveTo(c.dx + r * 0.55, c.dy - r * 0.1)
      ..lineTo(c.dx + r * 0.2, c.dy - r * 0.1)
      ..lineTo(c.dx + r * 0.38, c.dy - r * 0.42)
      ..close();
    if (face == PumpkinFace.winkLeft) {
      // The left eye is closed: a thin line instead of the triangle.
      canvas.drawLine(
        Offset(c.dx - r * 0.55, c.dy - r * 0.2),
        Offset(c.dx - r * 0.2, c.dy - r * 0.2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.12
          ..strokeCap = StrokeCap.round
          ..color = facePaint.color,
      );
    } else {
      canvas.drawPath(eyeL, facePaint);
    }
    canvas.drawPath(eyeR, facePaint);
    final grin = face == PumpkinFace.grin;
    canvas.drawArc(
      Rect.fromCenter(
          center: c.translate(0, r * 0.25),
          width: grin ? r * 1.5 : r * 1.1,
          height: grin ? r * 0.8 : r * 0.6),
      0.15,
      2.8,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.14
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFE08A).withOpacity(0.6 + 0.4 * pulse),
    );
  }

  @override
  bool shouldRepaint(PumpkinPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.face != face;
}
