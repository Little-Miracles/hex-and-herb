import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../data/yaga_kitchen_config.dart';
import '../game/hut_hit.dart';
import 'herb_motion.dart';

/// A hanging bundle that can be picked, swaying gently on its string: the
/// part of the picture inside the bundle's rectangle (or the code-drawn
/// bundle) turned a few degrees around its top point. Every bundle has its
/// own slow rhythm.
class SwayingBundle extends StatelessWidget {
  const SwayingBundle({
    super.key,
    required this.map,
    required this.spot,
    required this.asset,
    required this.clock,
    required this.sway,
  });

  final PictureMap map;
  final HerbSpot spot;
  final String asset;
  final SwayCfg sway;

  /// Seconds since the hut opened.
  final ValueListenable<double> clock;

  /// Slow rhythm of one bundle in seconds, 2 to 4 by default, from its id.
  static double periodOf(String id, SwayCfg c) {
    final f = (id.hashCode.abs() % 997) / 996;
    return c.minSec + (c.maxSec - c.minSec) * f;
  }

  static double phaseOf(String id) =>
      ((id.hashCode.abs() ~/ 7) % 628) / 100;

  /// The angle (radians) of bundle [id] at [seconds].
  static double angleAt(String id, SwayCfg c, double seconds) =>
      c.degrees *
      math.pi /
      180 *
      math.sin(2 * math.pi * seconds / periodOf(id, c) + phaseOf(id));

  @override
  Widget build(BuildContext context) {
    final r = map.rectToScreen(spot.rect);
    return Positioned(
      left: r.left,
      top: r.top,
      child: IgnorePointer(
        child: ValueListenableBuilder<double>(
          valueListenable: clock,
          builder: (_, t, child) => Transform.rotate(
              angle: angleAt(spot.id, sway, t),
              alignment: Alignment.topCenter,
              child: child),
          child: spot.drawn != null
              ? bundleBody(map, spot, asset, r.size)
              : _feathered(bundleBody(map, spot, asset, r.size), r.size),
        ),
      ),
    );
  }
}

/// Fades the edges of a piece of the picture, so while it sways its
/// rectangle does not show against the still picture under it.
Widget _feathered(Widget child, Size size) {
  return ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (rect) {
      final w = math.max(1.0, rect.width), h = math.max(1.0, rect.height);
      return RadialGradient(
        center: Alignment.center,
        radius: h * 0.6 / w,
        colors: const [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
        stops: const [0.0, 0.6, 1.0],
        transform: _StretchX(w / h),
      ).createShader(rect);
    },
    child: child,
  );
}

class _StretchX extends GradientTransform {
  const _StretchX(this.sx);
  final double sx;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final c = bounds.center;
    return Matrix4.identity()
      ..translate(c.dx, c.dy)
      ..scale(sx, 1.0)
      ..translate(-c.dx, -c.dy);
  }
}
