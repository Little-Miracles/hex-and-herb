import 'dart:math' as math;
import 'dart:ui';

import 'hut_hit.dart' show PictureMap;

/// One tappable bundle of the herb hunt. [rect] is in picture pixels.
class HuntZone {
  const HuntZone(this.id, this.right, this.rect);

  final String id;

  /// True for thyme, marjoram and rosemary; false for the decoys.
  final bool right;
  final Rect rect;
}

/// Which bundle a tap reaches. The core of a bundle always wins; around the
/// cores, a small bundle is enlarged to a comfortable tap size.
class HuntZones {
  HuntZones(this.zones, {this.minHitPx = 44});

  final List<HuntZone> zones;

  /// Smallest tap size on screen, in logical pixels.
  final double minHitPx;

  /// The zone's rectangle on screen, grown around its centre to at least
  /// [minHitPx] x [minHitPx].
  Rect enlarged(HuntZone z, PictureMap map) {
    final r = map.rectToScreen(z.rect);
    final w = math.max(r.width, minHitPx);
    final h = math.max(r.height, minHitPx);
    return Rect.fromCenter(center: r.center, width: w, height: h);
  }

  /// The zone hit by [screenPoint], or null. A hit in a core wins; otherwise
  /// the zone with the nearest centre among the enlarged ones. One result.
  HuntZone? pick(Offset screenPoint, PictureMap map) {
    HuntZone? core;
    for (final z in zones) {
      if (!map.rectToScreen(z.rect).contains(screenPoint)) continue;
      if (core == null || _dist(z, screenPoint, map) < _dist(core, screenPoint, map)) {
        core = z;
      }
    }
    if (core != null) return core;
    HuntZone? best;
    double bestDist = 0;
    for (final z in zones) {
      if (!enlarged(z, map).contains(screenPoint)) continue;
      final d = _dist(z, screenPoint, map);
      if (best == null || d < bestDist) {
        best = z;
        bestDist = d;
      }
    }
    return best;
  }

  double _dist(HuntZone z, Offset p, PictureMap map) =>
      (map.rectToScreen(z.rect).center - p).distance;
}
