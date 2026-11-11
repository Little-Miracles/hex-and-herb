import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Draws one boot print (rounded sole + a smaller separate heel) centred on
/// [center], [height] tall, rotated by [rotation] radians, as a soft blue-teal
/// glow (the same [HexColors.ghostGlow] used by the book).
void paintGlowBoot(
  Canvas canvas, {
  required Offset center,
  required double height,
  required double rotation,
  required double opacity,
}) {
  final width = height * 0.42;

  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(rotation);

  // Blurred halo behind the print.
  final halo = Paint()
    ..color = HexColors.ghostGlow.withOpacity(0.35 * opacity)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, height * 0.18);
  // Brighter core.
  final core = Paint()
    ..color = HexColors.ghostGlow.withOpacity(0.85 * opacity)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, height * 0.04);

  // Sole: a rounded capsule covering the top ~62% of the print.
  final soleRect = Rect.fromLTWH(
    -width / 2,
    -height / 2,
    width,
    height * 0.62,
  );
  final sole = RRect.fromRectAndCorners(
    soleRect,
    topLeft: Radius.circular(width * 0.5),
    topRight: Radius.circular(width * 0.5),
    bottomLeft: Radius.circular(width * 0.3),
    bottomRight: Radius.circular(width * 0.3),
  );

  // Heel: a smaller rounded block near the bottom, slightly narrower.
  final heelWidth = width * 0.8;
  final heelRect = Rect.fromLTWH(
    -heelWidth / 2,
    height * 0.22,
    heelWidth,
    height * 0.28,
  );
  final heel =
      RRect.fromRectAndRadius(heelRect, Radius.circular(heelWidth * 0.4));

  for (final paint in [halo, core]) {
    canvas.drawRRect(sole, paint);
    canvas.drawRRect(heel, paint);
  }

  canvas.restore();
}

/// Draws one hand print (a palm and four fingers plus a thumb) centred on
/// [center], [height] tall, rotated by [rotation] radians, in the same glow
/// style as [paintGlowBoot]. With [mirror] the thumb is on the other side.
void paintGlowHand(
  Canvas canvas, {
  required Offset center,
  required double height,
  required double rotation,
  required double opacity,
  bool mirror = false,
}) {
  final width = height * 0.8;

  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(rotation);
  if (mirror) canvas.scale(-1.0, 1.0);

  final halo = Paint()
    ..color = HexColors.ghostGlow.withOpacity(0.35 * opacity)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, height * 0.14);
  final core = Paint()
    ..color = HexColors.ghostGlow.withOpacity(0.85 * opacity)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, height * 0.03);

  // Palm: a rounded block in the lower part.
  final palm = RRect.fromRectAndRadius(
    Rect.fromLTWH(-width * 0.3, height * 0.0, width * 0.6, height * 0.45),
    Radius.circular(width * 0.2),
  );

  // Four fingers, side by side; the middle ones are longer.
  const lengths = [0.34, 0.44, 0.40, 0.30];
  final fingerW = width * 0.13;
  final fingers = <RRect>[];
  for (var i = 0; i < lengths.length; i++) {
    final x = -width * 0.27 + i * width * 0.18;
    final len = height * lengths[i];
    fingers.add(RRect.fromRectAndRadius(
      Rect.fromLTWH(x, -len + height * 0.04, fingerW, len),
      Radius.circular(fingerW / 2),
    ));
  }

  // Thumb: short, angled out from the side of the palm.
  final thumbW = fingerW * 1.1;
  final thumbLen = height * 0.26;
  final thumb = RRect.fromRectAndRadius(
    Rect.fromLTWH(0, 0, thumbW, thumbLen),
    Radius.circular(thumbW / 2),
  );

  for (final paint in [halo, core]) {
    canvas.drawRRect(palm, paint);
    for (final f in fingers) {
      canvas.drawRRect(f, paint);
    }
    canvas.save();
    canvas.translate(-width * 0.3, height * 0.22);
    canvas.rotate(math.pi * 0.62);
    canvas.drawRRect(thumb, paint);
    canvas.restore();
  }

  canvas.restore();
}

/// One glowing print to draw: where (fractions of the painted area), how big
/// (fraction of the area height), and how visible.
@immutable
class GlowPrint {
  const GlowPrint({
    required this.at,
    this.heightFraction = 0.08,
    this.rotation = 0.0,
    this.opacity = 1.0,
    this.hand = false,
    this.mirror = false,
  });

  final Offset at;
  final double heightFraction;
  final double rotation;
  final double opacity;

  /// A hand print instead of a boot print.
  final bool hand;
  final bool mirror;

  @override
  bool operator ==(Object other) =>
      other is GlowPrint &&
      other.at == at &&
      other.heightFraction == heightFraction &&
      other.rotation == rotation &&
      other.opacity == opacity &&
      other.hand == hand &&
      other.mirror == mirror;

  @override
  int get hashCode =>
      Object.hash(at, heightFraction, rotation, opacity, hand, mirror);
}

/// Paints a list of [GlowPrint]s at fractional positions of its area.
class GlowPrintsPainter extends CustomPainter {
  const GlowPrintsPainter({required this.prints});

  final List<GlowPrint> prints;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in prints) {
      if (p.opacity <= 0.0) continue;
      final center = Offset(p.at.dx * size.width, p.at.dy * size.height);
      final height = p.heightFraction * size.height;
      if (p.hand) {
        paintGlowHand(
          canvas,
          center: center,
          height: height,
          rotation: p.rotation,
          opacity: p.opacity,
          mirror: p.mirror,
        );
      } else {
        paintGlowBoot(
          canvas,
          center: center,
          height: height,
          rotation: p.rotation,
          opacity: p.opacity,
        );
      }
    }
  }

  @override
  bool shouldRepaint(GlowPrintsPainter oldDelegate) {
    final old = oldDelegate;
    if (old.prints.length != prints.length) return true;
    for (var i = 0; i < prints.length; i++) {
      if (old.prints[i] != prints[i]) return true;
    }
    return false;
  }
}
