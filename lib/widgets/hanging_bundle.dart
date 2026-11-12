import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A dried herb bundle hanging from a string, drawn in code (the hut picture
/// has no bundle in these spots). [kind] is the `drawn` name in
/// `yaga_kitchen.json`: mint, dill, st_johns_wort, nettle, wild_garlic,
/// hop_cones. It fills its box; the string starts at the top centre, which is
/// also where it sways from.
class HangingBundle extends StatelessWidget {
  const HangingBundle({super.key, required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.infinite, painter: HangingBundlePainter(kind));
}

class HangingBundlePainter extends CustomPainter {
  const HangingBundlePainter(this.kind);

  final String kind;

  static const Color _twine = Color(0xFF8A7448);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rnd = math.Random(kind.hashCode & 0xFFFF);
    final tie = Offset(w * .5, h * .2);
    final line = Paint()
      ..color = _twine
      ..strokeWidth = math.max(1.0, w * .035)
      ..strokeCap = StrokeCap.round;
    // The string and the knot.
    canvas.drawLine(Offset(w * .5, 0), tie, line);
    final stems = kind == 'hop_cones' ? 4 : 7;
    for (var i = 0; i < stems; i++) {
      final k = i - (stems - 1) / 2;
      final tip = Offset(w * (.5 + k * .13), h * (.80 + rnd.nextDouble() * .16));
      final stem = Path()
        ..moveTo(tie.dx, tie.dy)
        ..quadraticBezierTo(tie.dx + k * w * .05, (tie.dy + tip.dy) / 2, tip.dx, tip.dy);
      canvas.drawPath(
          stem,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, w * .03)
            ..color = const Color(0xFF6C6240));
      _decorate(canvas, tie, tip, k, w, h, rnd);
    }
    // The twine wrap on top.
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: tie, width: w * .26, height: h * .06),
            Radius.circular(h * .03)),
        Paint()..color = _twine);
  }

  void _decorate(Canvas canvas, Offset tie, Offset tip, double k, double w,
      double h, math.Random rnd) {
    final p = Paint();
    Offset at(double f) => Offset.lerp(tie, tip, f)!;
    void oval(Offset c, double rw, double rh, double ang, Color col) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(ang);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: rw, height: rh),
          p..color = col);
      canvas.restore();
    }

    switch (kind) {
      case 'mint':
        for (var f = .35; f <= 1.0; f += .2) {
          final c = at(f);
          oval(c + Offset(w * .05, 0), w * .13, h * .07, .5, const Color(0xFF4F8A4A));
          oval(c - Offset(w * .05, 0), w * .13, h * .07, -.5, const Color(0xFF63A05A));
        }
      case 'dill':
        for (var f = .3; f <= 1.0; f += .1) {
          final c = at(f);
          for (var s = -1; s <= 1; s += 2) {
            canvas.drawLine(
                c,
                c + Offset(s * w * .08, h * .035),
                p
                  ..color = const Color(0xFF9DAA55)
                  ..strokeWidth = math.max(.8, w * .018));
          }
        }
        // Dry yellow flower heads at the tips.
        oval(tip, w * .14, h * .05, 0, const Color(0xFFD9C45A));
      case 'st_johns_wort':
        for (var f = .4; f <= 1.0; f += .2) {
          oval(at(f), w * .08, h * .045, .4 * (f > .6 ? 1 : -1), const Color(0xFF6E8A3C));
        }
        for (var d = 0; d < 3; d++) {
          canvas.drawCircle(tip + Offset((d - 1) * w * .05, -h * .03 * d),
              w * .035, p..color = const Color(0xFFE6BE2E));
        }
      case 'nettle':
        for (var f = .35; f <= 1.0; f += .17) {
          final c = at(f);
          for (var s = -1; s <= 1; s += 2) {
            final leaf = Path()
              ..moveTo(c.dx, c.dy)
              ..lineTo(c.dx + s * w * .10, c.dy + h * .02)
              ..lineTo(c.dx + s * w * .06, c.dy + h * .035)
              ..lineTo(c.dx + s * w * .12, c.dy + h * .05)
              ..lineTo(c.dx, c.dy + h * .05)
              ..close();
            canvas.drawPath(leaf, p..color = const Color(0xFF2F5E32));
          }
        }
      case 'wild_garlic':
        for (var s = -1; s <= 1; s += 2) {
          final c = at(.6);
          final leaf = Path()
            ..moveTo(c.dx, c.dy - h * .12)
            ..quadraticBezierTo(c.dx + s * w * .26, c.dy, c.dx + s * w * .04, c.dy + h * .24)
            ..quadraticBezierTo(c.dx + s * w * .06, c.dy, c.dx, c.dy - h * .12);
          canvas.drawPath(leaf, p..color = const Color(0xFF5C8F46));
        }
        for (var d = 0; d < 4; d++) {
          canvas.drawCircle(tip + Offset((d - 1.5) * w * .06, -h * .04 * (d % 2)),
              w * .03, p..color = const Color(0xFFEDEBDD));
        }
      case 'hop_cones':
        for (var d = 0; d < 3; d++) {
          final c = at(.55 + d * .2);
          oval(c, w * .16, h * .11, k * .2, const Color(0xFF9DB561));
          canvas.drawLine(
              c - Offset(w * .05, 0),
              c + Offset(w * .05, 0),
              p
                ..color = const Color(0xFF6F8744)
                ..strokeWidth = 1);
        }
      default:
        oval(tip, w * .1, h * .06, 0, const Color(0xFF6E8A3C));
    }
  }

  @override
  bool shouldRepaint(HangingBundlePainter oldDelegate) => oldDelegate.kind != kind;
}

/// A small cloth sack tied at the neck, drawn in code.
class SackPainter extends CustomPainter {
  const SackPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final body = Path()
      ..moveTo(w * .38, h * .22)
      ..cubicTo(w * .02, h * .45, w * .0, h * .98, w * .5, h * .98)
      ..cubicTo(w * 1.0, h * .98, w * .98, h * .45, w * .62, h * .22)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFA8895A));
    canvas.drawPath(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFF5B4526));
    // Highlight and the folds of the cloth.
    canvas.drawOval(
        Rect.fromLTWH(w * .2, h * .45, w * .18, h * .3),
        Paint()..color = const Color(0x22FFFFFF));
    // The neck: a frill above the string.
    final frill = Path()
      ..moveTo(w * .36, h * .24)
      ..lineTo(w * .30, h * .02)
      ..quadraticBezierTo(w * .5, h * .12, w * .70, h * .02)
      ..lineTo(w * .64, h * .24)
      ..close();
    canvas.drawPath(frill, Paint()..color = const Color(0xFF9A7B4E));
    canvas.drawLine(Offset(w * .36, h * .24), Offset(w * .64, h * .24),
        Paint()
          ..color = const Color(0xFF3F2F18)
          ..strokeWidth = math.max(1.5, w * .05)
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(SackPainter oldDelegate) => false;
}
