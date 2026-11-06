import 'package:flutter/material.dart';

import 'flame.dart';

/// The spell timer: the candle picture (brass holder, wax) melting as
/// [fraction] goes from 1 to 0, with a flickering code-drawn flame on the wick.
/// The wax part of the picture is squashed toward the holder; the holder never
/// changes. When [lit] is false the flame is gone (time is up).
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

  /// Side of the (square) candle picture.
  final double size;

  // Measured on assets/images/items/candle.webp (512 px): the wax runs from
  // 6% to 50% of the height, the wick is at 47% of the width.
  static const double _waxBottom = 0.50;
  static const String asset = 'assets/images/items/candle.webp';

  @override
  Widget build(BuildContext context) {
    final f = fraction.clamp(0.10, 1.0);
    final wickY = size * (_waxBottom - (_waxBottom - 0.06) * f);
    final flameH = size * 0.17;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Holder (lower half), never changes.
          Positioned(
            left: 0,
            top: size * _waxBottom,
            width: size,
            height: size * (1 - _waxBottom),
            child: ClipRect(child: _slice(Alignment.bottomCenter)),
          ),
          // Wax (upper half), squashed toward the holder as it melts.
          Positioned(
            left: 0,
            top: 0,
            width: size,
            height: size * _waxBottom,
            child: Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.diagonal3Values(1.0, f, 1.0),
              child: ClipRect(child: _slice(Alignment.topCenter)),
            ),
          ),
          if (lit)
            Positioned(
              left: size * 0.47 - flameH * 0.9,
              top: wickY - flameH * 1.6 + flameH * 0.1,
              child: Flame(flicker: flicker, height: flameH),
            ),
        ],
      ),
    );
  }

  /// The full picture, aligned so only one half shows inside a clipped box.
  Widget _slice(Alignment alignment) => OverflowBox(
        alignment: alignment,
        minWidth: size,
        maxWidth: size,
        minHeight: size,
        maxHeight: size,
        child: Image.asset(asset, width: size, height: size, fit: BoxFit.contain),
      );
}
