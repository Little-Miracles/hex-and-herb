import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment;

import '../data/yaga_kitchen_config.dart';
import 'jar_placement.dart';
import 'yaga_kitchen.dart';

/// The picture-to-screen mapping of the hut: the picture covers the screen
/// (`BoxFit.cover`) and [alignment] is the view. It is the same transform as
/// `coverPoint`, so taps, glows and clips stay glued to the picture while it
/// glides.
class PictureMap {
  PictureMap(this.screen, this.alignment, this.picture);

  final Size screen;
  final Alignment alignment;

  /// Picture size in its own pixels.
  final Size picture;

  /// Screen pixels per picture pixel.
  double get scale =>
      math.max(screen.width / picture.width, screen.height / picture.height);

  Offset get origin => Offset(
        (screen.width - picture.width * scale) * (1 + alignment.x) / 2,
        (screen.height - picture.height * scale) * (1 + alignment.y) / 2,
      );

  Offset toScreen(Offset p) => origin + p * scale;

  Offset toPicture(Offset s) => (s - origin) / scale;

  Rect rectToScreen(Rect r) => Rect.fromPoints(toScreen(r.topLeft), toScreen(r.bottomRight));
}

enum HitKind { herb, shelf, aloe, jar, door }

/// Something in the picture that can be tapped.
class HitArea {
  const HitArea(this.id, this.kind, this.rect);
  final String id;
  final HitKind kind;

  /// Picture pixels.
  final Rect rect;

  double get area => rect.width * rect.height;
}

/// The area a tap at picture point [p] reaches. Where areas overlap the
/// smaller one wins; equal areas go to the one whose centre is nearer.
HitArea? pickHit(Iterable<HitArea> areas, Offset p) {
  HitArea? best;
  double bestDist = 0;
  for (final a in areas) {
    if (!a.rect.contains(p)) continue;
    final d = (a.rect.center - p).distance;
    if (best == null ||
        a.area < best.area ||
        (a.area == best.area && d < bestDist)) {
      best = a;
      bestDist = d;
    }
  }
  return best;
}

/// What can be tapped in the picture now. Gathered bundles are gone; the
/// shelves, the jars and the aloe are only there while the gathering goes on;
/// the door is always there. A jar spot whose right jar was taken is empty
/// (nothing to tap), the bucket stays.
List<HitArea> activeAreas(KitchenGame game, YagaKitchenConfig cfg,
    {JarPlacement? placement}) {
  final door = HitArea('door', HitKind.door, cfg.door);
  if (game.stage != KitchenStage.gathering) return [door];
  return [
    door,
    for (final h in cfg.herbs)
      if (!(h.correct && game.has(h.item))) HitArea(h.id, HitKind.herb, h.rect),
    for (final s in cfg.shelves) HitArea(s.id, HitKind.shelf, s.rect),
    if (placement != null) ...[
      for (final s in cfg.jarSpots)
        if (!game.has(placement.spotItems[s.id] ?? ''))
          HitArea(s.hitId, HitKind.jar, s.hitRect),
      HitArea(cfg.bucket.hitId, HitKind.jar, cfg.bucket.hitRect),
    ],
    if (!game.has(cfg.aloe.item))
      HitArea('aloe', HitKind.aloe, cfg.aloe.hitRect),
  ];
}
