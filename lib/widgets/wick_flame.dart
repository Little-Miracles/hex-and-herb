import 'package:flutter/material.dart';

import '../data/image_anchors.dart';
import 'flame.dart';

/// A flame whose bottom-centre sits on a point given as FRACTIONS of the box
/// it fills (the wick of a picture). Put it with the picture in ONE box that
/// has the picture's exact aspect ratio, so the flame can never drift from the
/// wick, whatever transform the whole widget gets.
///
/// Fill the box with it: `Positioned.fill(child: WickFlame(...))`.
class WickFlame extends StatelessWidget {
  const WickFlame({
    super.key,
    required this.fx,
    required this.fy,
    required this.flicker,
    this.heightFraction = 0.09,
    this.scale = 1,
  });

  /// Wick point as fractions of the box (0..1).
  final double fx;
  final double fy;
  final Animation<double> flicker;

  /// Flame height as a fraction of the box width.
  final double heightFraction;

  /// Grows the flame about the wick (ignition). 1 = full size.
  final double scale;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, c) {
        final h = c.maxWidth * heightFraction;
        // Align puts the (zero-size) anchor exactly at the fraction; the flame
        // then hangs up from that point, bottom-centre on it.
        return Align(
          alignment: Alignment(fx * 2 - 1, fy * 2 - 1),
          child: SizedBox.shrink(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: -h * 0.9,
                  top: -h * 1.6,
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.bottomCenter,
                    child: Flame(key: const ValueKey('wick-flame'), flicker: flicker, height: h),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

/// A picture with its wick flame in one box of the picture's exact aspect
/// ratio. [overlays] are drawn in the same box (taps, sparks), and get the
/// box size and the wick point in it.
class ImageWithFlame extends StatelessWidget {
  const ImageWithFlame({
    super.key,
    required this.asset,
    required this.anchor,
    required this.flicker,
    this.lit = true,
    this.flameScale = 1,
    this.heightFraction = 0.09,
    this.overlays,
  });

  final String asset;
  final PixelAnchor anchor;
  final Animation<double> flicker;
  final bool lit;
  final double flameScale;
  final double heightFraction;
  final Widget Function(BuildContext context, Size size, Offset wick)? overlays;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: anchor.width / anchor.height,
      child: LayoutBuilder(builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        final wick = Offset(size.width * anchor.fx, size.height * anchor.fy);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Image.asset(
                  asset,
                  fit: BoxFit.fill, // the box already has the picture's ratio
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
            if (overlays != null) overlays!(context, size, wick),
            if (lit)
              Positioned.fill(
                child: WickFlame(
                  fx: anchor.fx,
                  fy: anchor.fy,
                  flicker: flicker,
                  heightFraction: heightFraction,
                  scale: flameScale,
                ),
              ),
          ],
        );
      }),
    );
  }
}
