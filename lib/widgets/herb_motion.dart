import 'package:flutter/material.dart' hide Text;

import '../data/yaga_kitchen_config.dart';
import '../game/hut_hit.dart';
import 'hanging_bundle.dart';

/// A piece of the hut picture: the part inside [rect] (picture pixels), drawn
/// from the same image, at the size it has on screen. Not a new picture.
class PictureClip extends StatelessWidget {
  const PictureClip({
    super.key,
    required this.map,
    required this.rect,
    required this.asset,
  });

  final PictureMap map;
  final Rect rect;
  final String asset;

  @override
  Widget build(BuildContext context) {
    final s = map.scale;
    final pic = Size(map.picture.width * s, map.picture.height * s);
    final box = map.rectToScreen(rect);
    return SizedBox(
      width: box.width,
      height: box.height,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: pic.width,
          maxWidth: pic.width,
          minHeight: pic.height,
          maxHeight: pic.height,
          child: Transform.translate(
            offset: Offset(-rect.left * s, -rect.top * s),
            child: Image.asset(asset,
                width: pic.width, height: pic.height, fit: BoxFit.fill),
          ),
        ),
      ),
    );
  }
}

/// The bundle itself: the part of the picture inside its rectangle, or the
/// code-drawn bundle where the picture has none.
Widget bundleBody(PictureMap map, HerbSpot spot, String asset, Size size) {
  if (spot.drawn != null) {
    return SizedBox(
        width: size.width,
        height: size.height,
        child: HangingBundle(kind: spot.drawn!));
  }
  return PictureClip(map: map, rect: spot.rect, asset: asset);
}

/// Dark gaps on the strings where bundles were taken (or sway just now).
class HerbGaps extends StatelessWidget {
  const HerbGaps({super.key, required this.map, required this.rects});

  final PictureMap map;

  /// Picture pixels.
  final List<Rect> rects;

  @override
  Widget build(BuildContext context) {
    if (rects.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _GapPainter([for (final r in rects) map.rectToScreen(r)]),
      ),
    );
  }
}

class _GapPainter extends CustomPainter {
  _GapPainter(this.rects);
  final List<Rect> rects;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = Paint()
      ..color = const Color(0xF20B0907)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final string = Paint()
      ..color = const Color(0xFF6B5A3A)
      ..strokeWidth = 1.2;
    for (final r in rects) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTRB(r.left, r.top + 10, r.right, r.bottom).inflate(3),
              const Radius.circular(6)),
          dark);
      // The string is still there.
      canvas.drawLine(Offset(r.center.dx, r.top - 2),
          Offset(r.center.dx, r.top + 12), string);
    }
  }

  @override
  bool shouldRepaint(_GapPainter old) {
    if (old.rects.length != rects.length) return true;
    for (var i = 0; i < rects.length; i++) {
      if (old.rects[i] != rects[i]) return true;
    }
    return false;
  }
}
