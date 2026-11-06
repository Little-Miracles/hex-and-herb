import 'package:flutter/material.dart';

import '../data/image_anchors.dart';
import 'wick_flame.dart';

/// The spell timer: the candle picture (brass holder, wax) melting as
/// [fraction] goes from 1 to 0, with a flickering code-drawn flame on the wick.
/// The wax part of the picture is squashed toward the holder; the holder never
/// changes. When [lit] is false the flame is gone (time is up).
///
/// Picture and flame live in ONE box with the picture's exact aspect ratio;
/// the flame is placed by the wick FRACTION and moves down with the top of
/// the wax.
class CandleTimer extends StatelessWidget {
  const CandleTimer({
    super.key,
    required this.fraction,
    required this.flicker,
    this.lit = true,
    this.size = 170,
  });

  final double fraction;
  final Animation<double> flicker;
  final bool lit;

  /// Width of the candle picture.
  final double size;

  // Measured on assets/images/items/candle.webp: the wax part is the upper
  // half; the wick tip comes from image_anchors.json (not a fixed offset).
  static const double waxBottom = 0.50;
  static const String asset = 'assets/images/items/candle.webp';

  /// Wick height (fraction of the picture) when the wax is at [f] (0..1).
  static double wickFractionY(double wickFy, double f) =>
      waxBottom - (waxBottom - wickFy) * f;

  @override
  Widget build(BuildContext context) {
    final f = fraction.clamp(0.10, 1.0);
    final anchor = ImageAnchors.instance.wick('candle');
    return SizedBox(
      width: size,
      child: AspectRatio(
        aspectRatio: anchor.width / anchor.height,
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          final h = c.maxHeight;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              // Holder (lower half), never changes.
              Positioned(
                left: 0,
                top: h * waxBottom,
                width: w,
                height: h * (1 - waxBottom),
                child: ClipRect(child: _slice(w, h, Alignment.bottomCenter)),
              ),
              // Wax (upper half), squashed toward the holder as it melts.
              Positioned(
                left: 0,
                top: 0,
                width: w,
                height: h * waxBottom,
                child: Transform(
                  alignment: Alignment.bottomCenter,
                  transform: Matrix4.diagonal3Values(1.0, f, 1.0),
                  child: ClipRect(child: _slice(w, h, Alignment.topCenter)),
                ),
              ),
              if (lit)
                Positioned.fill(
                  child: WickFlame(
                    fx: anchor.fx,
                    fy: wickFractionY(anchor.fy, f),
                    flicker: flicker,
                    heightFraction: 0.26,
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }

  /// The full picture, aligned so only one half shows inside a clipped box.
  Widget _slice(double w, double h, Alignment alignment) => OverflowBox(
        alignment: alignment,
        minWidth: w,
        maxWidth: w,
        minHeight: h,
        maxHeight: h,
        child: Image.asset(asset, width: w, height: h, fit: BoxFit.fill),
      );
}
