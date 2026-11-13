import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/slot_config.dart';
import '../finale/draw_kit.dart';
import '../finale/slot_art.dart';

/// The two table items that have no picture yet, drawn in code after
/// `.kiro/steering/drawing.md` and wrapped in picture slots: a golden bottle
/// of flaxseed oil and an amber jar of maple syrup. Both fill the same square
/// box as the picture items beside them.
class FlaxseedOilBottleArt extends StatelessWidget {
  const FlaxseedOilBottleArt({super.key, required this.side, this.slots});

  final double side;

  /// Tests pass a slot config; the app reads the shared file.
  final SlotConfig? slots;

  @override
  Widget build(BuildContext context) => SlotArt(
        slot: 'flaxseed_oil_bottle',
        width: side,
        height: side,
        config: slots,
        fallback: const CustomPaint(painter: FlaxseedBottlePainter()),
      );
}

class MapleSyrupJarArt extends StatelessWidget {
  const MapleSyrupJarArt({super.key, required this.side, this.slots});

  final double side;
  final SlotConfig? slots;

  @override
  Widget build(BuildContext context) => SlotArt(
        slot: 'maple_syrup_jar',
        width: side,
        height: side,
        config: slots,
        fallback: const CustomPaint(painter: MapleSyrupJarPainter()),
      );
}

const Color _oilGold = Color(0xFFE0A526);
const Color _glassTint = Color(0xFFE9F3F0);
const Color _corkWood = Color(0xFFA9783E);
const Color _syrupAmber = Color(0xFFC77A1C);
const Color _lidWood = Color(0xFF6B4A2B);
const Color _paper = Color(0xFFF1E3C0);

Paint _fillPaint(Rect bounds, Gradient g) =>
    Paint()..shader = g.createShader(bounds);

/// A slim glass bottle of flaxseed oil: corked, with a label and a flax
/// flower. Lit from the top-left.
class FlaxseedBottlePainter extends CustomPainter {
  const FlaxseedBottlePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final bw = w * 0.46;
    final left = (w - bw) / 2;
    final top = h * 0.04, bottom = h * 0.96;
    final bh = bottom - top;
    Offset p(double fx, double fy) => Offset(left + fx * bw, top + fy * bh);
    final box = Rect.fromLTRB(left, top, left + bw, bottom);

    contactShadow(canvas, Rect.fromLTRB(left, bottom - 2, left + bw, bottom));

    final glass = Path()
      ..moveTo(p(0.34, 0.12).dx, p(0.34, 0.12).dy)
      ..lineTo(p(0.34, 0.27).dx, p(0.34, 0.27).dy)
      ..cubicTo(p(0.34, 0.34).dx, p(0.34, 0.34).dy, p(0.06, 0.33).dx,
          p(0.33, 0.33).dy, p(0.06, 0.43).dx, p(0.06, 0.43).dy)
      ..lineTo(p(0.06, 0.93).dx, p(0.06, 0.93).dy)
      ..quadraticBezierTo(p(0.06, 1.0).dx, p(0.06, 1.0).dy, p(0.16, 1.0).dx,
          p(0.16, 1.0).dy)
      ..lineTo(p(0.84, 1.0).dx, p(0.84, 1.0).dy)
      ..quadraticBezierTo(p(0.94, 1.0).dx, p(0.94, 1.0).dy, p(0.94, 0.93).dx,
          p(0.94, 0.93).dy)
      ..lineTo(p(0.94, 0.43).dx, p(0.94, 0.43).dy)
      ..cubicTo(p(0.94, 0.33).dx, p(0.94, 0.33).dy, p(0.66, 0.34).dx,
          p(0.66, 0.34).dy, p(0.66, 0.27).dx, p(0.66, 0.27).dy)
      ..lineTo(p(0.66, 0.12).dx, p(0.66, 0.12).dy)
      ..close();

    // Empty glass: pale and see-through, lighter on the lit side.
    canvas.drawPath(
      glass,
      _fillPaint(
        box,
        LinearGradient(
          begin: lightDirection,
          end: Alignment.bottomRight,
          colors: [
            _glassTint.withOpacity(0.38),
            _glassTint.withOpacity(0.16),
            _glassTint.withOpacity(0.08),
          ],
        ),
      ),
    );

    // The oil: lighter at its top surface than in its body.
    final level = top + bh * 0.5;
    canvas.save();
    canvas.clipPath(glass);
    final oilRect = Rect.fromLTRB(left, level, left + bw, bottom);
    canvas.drawRect(
      oilRect,
      _fillPaint(
        oilRect,
        LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(_oilGold, Colors.white, 0.4)!,
            _oilGold,
            Color.lerp(_oilGold, const Color(0xFF5A3A08), 0.45)!,
          ],
          stops: const [0.0, 0.45, 1.0],
        ),
      ),
    );
    canvas.restore();
    meniscus(canvas, Rect.fromLTWH(left + bw * 0.07, level, bw * 0.86, 3));

    // Label with a flax flower, on the body below the oil line.
    final label = RRect.fromRectAndRadius(
        Rect.fromLTRB(p(0.14, 0.62).dx, p(0.14, 0.62).dy, p(0.86, 0.9).dx,
            p(0.86, 0.9).dy),
        Radius.circular(bw * 0.06));
    final lb = label.outerRect;
    canvas.drawRRect(
      label,
      _fillPaint(
        lb,
        bodyGradient(lb, _paper),
      ),
    );
    final lp = Path()..addRRect(label);
    rim(canvas, lp, _paper);
    final c = lb.center;
    final petal = bw * 0.1;
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      final pc = c + Offset(math.cos(a), math.sin(a)) * petal;
      final r = Rect.fromCircle(center: pc, radius: petal * 0.8);
      canvas.drawOval(
        r,
        _fillPaint(
            r, bodyGradient(r, const Color(0xFF9CC3F2), round: true)),
      );
    }
    final heart = Rect.fromCircle(center: c, radius: petal * 0.5);
    canvas.drawOval(
        heart,
        _fillPaint(
            heart, bodyGradient(heart, const Color(0xFFF2CC3A), round: true)));

    // Glass finish: light rim on the lit side, dark on the shadow side, and
    // one bright streak down the body.
    rim(canvas, glass, const Color(0xFF8A5E10), lit: true);
    specular(canvas, Rect.fromLTRB(left, p(0, 0.44).dy, left + bw, p(0, 0.96).dy),
        0.6);

    // The cork (wood: a faint streak only).
    final cork = RRect.fromRectAndRadius(
        Rect.fromLTRB(p(0.3, 0).dx, top - h * 0.02, p(0.7, 0).dx, p(0, 0.14).dy),
        Radius.circular(bw * 0.07));
    final cb = cork.outerRect;
    canvas.drawRRect(cork, _fillPaint(cb, bodyGradient(cb, _corkWood)));
    final cp = Path()..addRRect(cork);
    rim(canvas, cp, _corkWood);
    specular(canvas, cb, 0.25);
  }

  @override
  bool shouldRepaint(FlaxseedBottlePainter oldDelegate) => false;
}

/// A pot-bellied jar of amber maple syrup with a wooden lid and a maple leaf
/// label. Lit from the top-left.
class MapleSyrupJarPainter extends CustomPainter {
  const MapleSyrupJarPainter();

  /// Right half of a maple leaf, top to stem, as fractions of the leaf size.
  static const List<Offset> _half = [
    Offset(0.0, -1.0),
    Offset(0.15, -0.68),
    Offset(0.36, -0.78),
    Offset(0.30, -0.40),
    Offset(0.66, -0.55),
    Offset(0.56, -0.25),
    Offset(0.90, -0.15),
    Offset(0.60, 0.12),
    Offset(0.68, 0.32),
    Offset(0.30, 0.26),
    Offset(0.05, 0.42),
  ];

  static Path _leaf(Offset c, double r) {
    final p = Path()..moveTo(c.dx, c.dy + _half.first.dy * r);
    for (final o in _half.skip(1)) {
      p.lineTo(c.dx + o.dx * r, c.dy + o.dy * r);
    }
    for (final o in _half.reversed.skip(1)) {
      p.lineTo(c.dx - o.dx * r, c.dy + o.dy * r);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final bw = w * 0.84;
    final left = (w - bw) / 2;
    final top = h * 0.1, bottom = h * 0.95;
    final bh = bottom - top;
    Offset p(double fx, double fy) => Offset(left + fx * bw, top + fy * bh);
    final box = Rect.fromLTRB(left, top, left + bw, bottom);

    contactShadow(canvas, Rect.fromLTRB(left + bw * 0.1, bottom - 2,
        left + bw * 0.9, bottom));

    final body = Path()
      ..moveTo(p(0.3, 0.1).dx, p(0.3, 0.1).dy)
      ..lineTo(p(0.3, 0.2).dx, p(0.3, 0.2).dy)
      ..cubicTo(p(0.3, 0.3).dx, p(0.3, 0.3).dy, p(0.04, 0.3).dx,
          p(0.04, 0.3).dy, p(0.04, 0.62).dx, p(0.04, 0.62).dy)
      ..cubicTo(p(0.04, 0.94).dx, p(0.04, 0.94).dy, p(0.2, 1.0).dx,
          p(0.2, 1.0).dy, p(0.5, 1.0).dx, p(0.5, 1.0).dy)
      ..cubicTo(p(0.8, 1.0).dx, p(0.8, 1.0).dy, p(0.96, 0.94).dx,
          p(0.96, 0.94).dy, p(0.96, 0.62).dx, p(0.96, 0.62).dy)
      ..cubicTo(p(0.96, 0.3).dx, p(0.96, 0.3).dy, p(0.7, 0.3).dx, p(0.7, 0.3).dy,
          p(0.7, 0.2).dx, p(0.7, 0.2).dy)
      ..lineTo(p(0.7, 0.1).dx, p(0.7, 0.1).dy)
      ..close();

    // Syrup seen through the glass: radial, light on the upper left.
    canvas.drawPath(
      body,
      _fillPaint(
        box,
        RadialGradient(
          center: const Alignment(-0.45, -0.3),
          radius: 1.05,
          colors: [
            Color.lerp(_syrupAmber, Colors.white, 0.38)!,
            _syrupAmber,
            Color.lerp(_syrupAmber, const Color(0xFF3D1E04), 0.5)!,
          ],
          stops: const [0.0, 0.5, 1.0],
        ),
      ),
    );

    // The syrup's top surface in the neck: lighter, with a bright line.
    final surface = Rect.fromLTRB(
        p(0.3, 0.17).dx, p(0.3, 0.17).dy, p(0.7, 0.2).dx, p(0.7, 0.2).dy);
    meniscus(canvas, surface);

    // Label with a maple leaf.
    final label = RRect.fromRectAndRadius(
        Rect.fromLTRB(p(0.24, 0.5).dx, p(0.24, 0.5).dy, p(0.76, 0.86).dx,
            p(0.76, 0.86).dy),
        Radius.circular(bw * 0.05));
    final lb = label.outerRect;
    canvas.drawRRect(label, _fillPaint(lb, bodyGradient(lb, _paper)));
    rim(canvas, Path()..addRRect(label), _paper);
    final leafC = lb.center.translate(0, -lb.height * 0.04);
    final leaf = _leaf(leafC, bw * 0.15);
    final leafB = leaf.getBounds();
    canvas.drawPath(
        leaf,
        _fillPaint(
            leafB, bodyGradient(leafB, const Color(0xFFC4381A))));
    rim(canvas, leaf, const Color(0xFFC4381A));

    // Glass finish and the one streak on the lit side.
    rim(canvas, body, _syrupAmber, lit: true);
    specular(
        canvas,
        Rect.fromLTRB(left, p(0, 0.34).dy, left + bw * 0.5, p(0, 0.9).dy),
        0.6);

    // Wooden lid: faint streak only.
    final lid = RRect.fromRectAndRadius(
        Rect.fromLTRB(p(0.26, 0).dx, top - h * 0.06, p(0.74, 0).dx, p(0, 0.13).dy),
        Radius.circular(bw * 0.05));
    final lidB = lid.outerRect;
    canvas.drawRRect(lid, _fillPaint(lidB, bodyGradient(lidB, _lidWood)));
    rim(canvas, Path()..addRRect(lid), _lidWood);
    specular(canvas, lidB, 0.25);
  }

  @override
  bool shouldRepaint(MapleSyrupJarPainter oldDelegate) => false;
}
