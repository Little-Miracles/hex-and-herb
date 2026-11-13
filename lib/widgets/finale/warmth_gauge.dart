import 'package:flutter/material.dart';

import '../../game/finale/warmth_game.dart';
import 'draw_kit.dart';
import 'slot_art.dart';

/// The vertical warmth gauge beside the cauldron, in the `gauge` picture
/// slot. The glass tube and brass caps are a picture or a code drawing; the
/// green and red zones and the needle are always drawn in code over it, at
/// the `gauge_zones` box (fractions of the slot box).
class WarmthGauge extends StatelessWidget {
  const WarmthGauge({
    super.key,
    required this.width,
    required this.height,
    required this.game,
    required this.zones,
  });

  final double width, height;
  final WarmthGame game;
  final Rect zones;

  static const Key needleKey = Key('warmth_gauge_needle');

  @override
  Widget build(BuildContext context) {
    return SlotArt(
      slot: 'gauge',
      width: width,
      height: height,
      fallback: const CustomPaint(painter: CodeGaugePainter()),
      overlay: CustomPaint(
        key: needleKey,
        painter: GaugeOverlayPainter(game: game, zones: zones),
      ),
    );
  }
}

const Color _brass = Color(0xFFB08A3E);

/// A glass tube with a brass cap on each end, lit from the top-left.
class CodeGaugePainter extends CustomPainter {
  const CodeGaugePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    contactShadow(canvas, Rect.fromLTWH(w * 0.15, h * 0.955, w * 0.7, h * 0.03));

    final tube = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.25, h * 0.03, w * 0.5, h * 0.93),
        Radius.circular(w * 0.25));
    final tubePath = Path()..addRRect(tube);
    // Glass: a pale body, light rim on the lit side, dark rim opposite.
    canvas.drawRRect(
      tube,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x66DDEEFF), Color(0x33223344), Color(0x66101822)],
        ).createShader(tube.outerRect),
    );
    rim(canvas, tubePath, const Color(0xFF8AA0B0), lit: true);
    specular(canvas, tube.outerRect, 0.6);

    // Brass caps: metal, so a stronger streak.
    for (final top in [true, false]) {
      final cap = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.2, top ? 0 : h * 0.93, w * 0.6, h * 0.06),
        Radius.circular(w * 0.08),
      );
      canvas.drawRRect(
        cap,
        Paint()
          ..shader = bodyGradient(cap.outerRect, _brass).createShader(cap.outerRect),
      );
      rim(canvas, Path()..addRRect(cap), _brass);
      specular(canvas, cap.outerRect, 0.5);
    }
  }

  @override
  bool shouldRepaint(CodeGaugePainter oldDelegate) => false;
}

/// The zones and the needle, repainted whenever the game changes.
class GaugeOverlayPainter extends CustomPainter {
  GaugeOverlayPainter({required this.game, required this.zones})
      : super(repaint: game);

  final WarmthGame game;
  final Rect zones;

  @override
  void paint(Canvas canvas, Size size) {
    final g = game.gauge;
    final box = Rect.fromLTWH(zones.left * size.width, zones.top * size.height,
        zones.width * size.width, zones.height * size.height);
    double y(double v) => box.bottom - box.height * (v / g.max).clamp(0.0, 1.0);

    void band(double lo, double hi, Color c) {
      final r = Rect.fromLTRB(box.left, y(hi), box.right, y(lo));
      canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Color.lerp(c, Colors.white, 0.3)!.withOpacity(0.8),
              c.withOpacity(0.8),
              Color.lerp(c, Colors.black, 0.3)!.withOpacity(0.8),
            ],
          ).createShader(r),
      );
    }

    band(g.greenLo, g.greenHi, const Color(0xFF3FBF6A));
    band(g.redLo, g.redHi, const Color(0xFFD94848));

    // The needle: a bright bar across the tube and a pointer on the right.
    final ny = y(game.needle);
    canvas.drawLine(
      Offset(box.left - box.width * 0.2, ny),
      Offset(box.right, ny),
      Paint()
        ..color = const Color(0xFFFFF2C2)
        ..strokeWidth = (box.width * 0.18).clamp(2.0, 5.0)
        ..strokeCap = StrokeCap.round,
    );
    final tri = Path()
      ..moveTo(box.right + box.width * 0.05, ny)
      ..lineTo(box.right + box.width * 0.55, ny - box.width * 0.3)
      ..lineTo(box.right + box.width * 0.55, ny + box.width * 0.3)
      ..close();
    canvas.drawPath(tri, Paint()..color = const Color(0xFFFFD866));
  }

  @override
  bool shouldRepaint(GaugeOverlayPainter oldDelegate) =>
      oldDelegate.game != game || oldDelegate.zones != zones;
}
