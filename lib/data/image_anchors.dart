import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A point measured on a picture, in the picture's own pixels.
@immutable
class PixelAnchor {
  const PixelAnchor({
    required this.width,
    required this.height,
    required this.x,
    required this.y,
  });

  final double width;
  final double height;
  final double x;
  final double y;

  /// Fractions of the picture (0..1).
  double get fx => x / width;
  double get fy => y / height;

  /// Where the point lands when the picture is drawn with `BoxFit.contain`
  /// (centred, scaled evenly) inside [box]. Not a fixed screen offset: it
  /// follows the real picture layout in the box.
  Offset placeIn(Rect box) {
    final scale = math.min(box.width / width, box.height / height);
    final left = box.left + (box.width - width * scale) / 2;
    final top = box.top + (box.height - height * scale) / 2;
    return Offset(left + x * scale, top + y * scale);
  }
}

/// Wick tips of the candle pictures, measured once by `tool/measure_wick.py`
/// and stored in `assets/data/image_anchors.json`. The defaults are the same
/// numbers, so widgets work before (or without) loading.
class ImageAnchors {
  ImageAnchors._();
  static final ImageAnchors instance = ImageAnchors._();

  Map<String, PixelAnchor> _wicks = {
    'hands_candle':
        const PixelAnchor(width: 1200, height: 1200, x: 594, y: 213),
    'candle': const PixelAnchor(width: 512, height: 512, x: 248.5, y: 10),
  };

  PixelAnchor wick(String image) => _wicks[image]!;

  Future<void> load() async {
    try {
      final json = jsonDecode(
              await rootBundle.loadString('assets/data/image_anchors.json'))
          as Map<String, dynamic>;
      final images = json['images'] as Map<String, dynamic>;
      _wicks = {
        for (final e in images.entries)
          e.key: PixelAnchor(
            width: (e.value['width'] as num).toDouble(),
            height: (e.value['height'] as num).toDouble(),
            x: (e.value['wick_x'] as num).toDouble(),
            y: (e.value['wick_y'] as num).toDouble(),
          ),
      };
    } catch (e) {
      debugPrint('[ImageAnchors] using built-in wick positions: $e');
    }
  }
}
