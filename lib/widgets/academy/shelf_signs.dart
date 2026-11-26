import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/academy_cards.dart' show ShelfSign;
import '../finale/draw_kit.dart';

const Color _brass = Color(0xFFB8893A);
const Color _engrave = Color(0xFF3B2810);

/// A small brass plate with a sign engraved on it, lit from the top left
/// (drawing.md): gradient body, one specular streak, a darker rim on the
/// shadow side and a contact shadow.
class ShelfPlate extends StatelessWidget {
  const ShelfPlate({super.key, required this.sign, required this.size});

  final ShelfSign sign;
  final Size size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: size,
        painter: _PlatePainter(sign),
      );
}

class _PlatePainter extends CustomPainter {
  _PlatePainter(this.sign);

  final ShelfSign sign;

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
        Offset.zero & size, Radius.circular(size.height * 0.22));
    final path = Path()..addRRect(body);
    canvas.drawShadow(path, Colors.black, size.height * 0.12, true);
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(_brass, Colors.white, 0.35)!,
            _brass,
            Color.lerp(_brass, Colors.black, 0.35)!,
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Offset.zero & size),
    );
    rim(canvas, path, _brass);
    specular(canvas, Offset.zero & size, 0.5);
    // The sign sits in the middle, as high as the plate.
    final box = Rect.fromCenter(
        center: size.center(Offset.zero),
        width: size.height * 0.78,
        height: size.height * 0.78);
    drawSign(canvas, sign, box, _engrave);
  }

  @override
  bool shouldRepaint(_PlatePainter old) => old.sign != sign;
}

/// Draws [sign] inside [box] with one flat [color] (an engraving).
void drawSign(Canvas canvas, ShelfSign sign, Rect box, Color color) {
  final paint = Paint()..color = color;
  switch (sign) {
    case ShelfSign.leaf:
      canvas.drawPath(leafPath(box), paint);
      canvas.drawLine(
        Offset(box.left + box.width * 0.2, box.bottom - box.height * 0.1),
        Offset(box.right - box.width * 0.22, box.top + box.height * 0.2),
        Paint()
          ..color = Colors.white.withOpacity(0.55)
          ..strokeWidth = box.width * 0.06
          ..strokeCap = StrokeCap.round,
      );
    case ShelfSign.moon:
      final outer = Path()..addOval(box);
      final bite = Path()
        ..addOval(Rect.fromCenter(
            center: box.center.translate(box.width * 0.26, -box.height * 0.08),
            width: box.width * 0.82,
            height: box.height * 0.82));
      canvas.drawPath(
          Path.combine(PathOperation.difference, outer, bite), paint);
    case ShelfSign.skull:
      final head = Rect.fromLTWH(box.left + box.width * 0.1, box.top,
          box.width * 0.8, box.height * 0.7);
      canvas.drawOval(head, paint);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(
                  box.left + box.width * 0.28,
                  box.top + box.height * 0.55,
                  box.width * 0.44,
                  box.height * 0.42),
              Radius.circular(box.width * 0.08)),
          paint);
      final hole = Paint()..color = _brass;
      for (final dx in [0.33, 0.67]) {
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset(
                    box.left + box.width * dx, box.top + box.height * 0.38),
                width: box.width * 0.2,
                height: box.height * 0.22),
            hole);
      }
    case ShelfSign.mushroom:
      final cap = Rect.fromLTWH(box.left, box.top, box.width, box.height * 0.7);
      canvas.drawArc(cap, math.pi, math.pi, true, paint);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(
                  box.left + box.width * 0.36,
                  box.top + box.height * 0.34,
                  box.width * 0.28,
                  box.height * 0.64),
              Radius.circular(box.width * 0.1)),
          paint);
      final dot = Paint()..color = _brass.withOpacity(0.8);
      canvas.drawCircle(
          Offset(box.left + box.width * 0.3, box.top + box.height * 0.2),
          box.width * 0.07,
          dot);
      canvas.drawCircle(
          Offset(box.left + box.width * 0.62, box.top + box.height * 0.14),
          box.width * 0.06,
          dot);
  }
}

/// A leaf with a pointed tip: lower left to upper right.
Path leafPath(Rect b) {
  final start = Offset(b.left + b.width * 0.1, b.bottom - b.height * 0.05);
  final tip = Offset(b.right - b.width * 0.08, b.top + b.height * 0.05);
  return Path()
    ..moveTo(start.dx, start.dy)
    ..quadraticBezierTo(
        b.left - b.width * 0.05, b.top + b.height * 0.1, tip.dx, tip.dy)
    ..quadraticBezierTo(b.right + b.width * 0.05, b.bottom + b.height * 0.02,
        start.dx, start.dy)
    ..close();
}
