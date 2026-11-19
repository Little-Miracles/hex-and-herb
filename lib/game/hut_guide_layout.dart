import 'dart:math' as math;
import 'dart:ui';

import '../data/yaga_kitchen_config.dart';
import 'hut_hit.dart';

/// Where Baba Yaga stands on a screen: the sprite, her face and her feet, in
/// screen pixels. Her size and her feet follow the picture (`PictureMap`), so
/// she stays in the scale of the room; only her x is kept on the screen.
class GuideLayout {
  const GuideLayout(this.sprite, this.face);
  final Rect sprite;
  final Rect face;
  Offset get feet => sprite.bottomCenter;

  /// [side] is 'left' or 'right': the edge she stands near.
  static GuideLayout compute(
      PictureMap map, GuideCfg cfg, GuidePoseCfg pose, String side) {
    final h = cfg.heightFraction * map.picture.height * map.scale;
    final w = h * pose.aspect;
    final centre = map
        .toScreen(Offset(side == 'left' ? cfg.leftX : cfg.rightX, cfg.feetY));
    const margin = 6.0;
    final maxLeft = math.max(margin, map.screen.width - margin - w);
    final left =
        (centre.dx - w * pose.anchorAt(side)).clamp(margin, maxLeft).toDouble();
    final sprite = Rect.fromLTWH(left, centre.dy - h, w, h);
    final fx = pose.mirroredAt(side) ? 1 - pose.face.dx : pose.face.dx;
    final face = Rect.fromCenter(
      center: sprite.topLeft + Offset(fx * w, pose.face.dy * h),
      width: pose.faceSize.dx * w,
      height: pose.faceSize.dy * h,
    );
    return GuideLayout(sprite, face);
  }
}

/// The edge Baba Yaga stands at: the one where she covers less of what can be
/// tapped ([hits], screen pixels of [map]). She never stands on [door] when
/// the other edge is free of it (15 Nov). A tie goes to the left.
String chooseGuideSide(PictureMap map, GuideCfg cfg, List<Rect> hits,
    {Rect? door}) {
  double covered(String side) {
    final wide = cfg.point.aspect > cfg.herbs.aspect ? cfg.point : cfg.herbs;
    final r = GuideLayout.compute(map, cfg, wide, side).sprite;
    // Mostly hidden places count first (a hidden jar cannot be seen at all),
    // the covered area breaks ties.
    var hidden = 0, sum = 0.0;
    for (final hit in hits) {
      final i = r.intersect(hit);
      if (i.width <= 0 || i.height <= 0) continue;
      sum += i.width * i.height;
      if (i.width * i.height >= 0.3 * hit.width * hit.height) hidden++;
    }
    final onDoor = door != null && r.overlaps(door) ? 1e12 : 0.0;
    return onDoor + hidden * 1e9 + sum;
  }

  return covered('right') < covered('left') ? 'right' : 'left';
}
