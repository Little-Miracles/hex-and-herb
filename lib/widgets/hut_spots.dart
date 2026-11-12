import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../data/yaga_kitchen_config.dart';
import '../game/hut_hit.dart';
import 'hanging_bundle.dart' show SackPainter;
import 'herb_motion.dart';
import 'ingredient_image.dart';
import 'kitchen_vessels.dart';

/// The warm colour of the rim light on things that can be tried.
const Color kRimLight = Color(0xFFFFC96B);

/// A soft glowing outline along the edge of [child]'s shape: the same shape
/// painted flat in a warm colour, blurred, a little larger, under the child.
/// It breathes slowly with [breath]. With [dim] it stays low and still (the
/// thing was tried and was wrong).
class RimGlow extends StatelessWidget {
  const RimGlow({
    super.key,
    required this.child,
    required this.breath,
    this.dim = false,
    this.color = kRimLight,
  });

  final Widget child;

  /// 0..1 looping and reversing, slow.
  final Animation<double> breath;
  final bool dim;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final halo = Transform.scale(
      scale: 1.08,
      child: ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: 2.6, sigmaY: 2.6),
        child: ColorFiltered(
            colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            child: child),
      ),
    );
    return RepaintBoundary(
      child: Stack(clipBehavior: Clip.none, children: [
        if (dim)
          Opacity(opacity: 0.12, child: halo)
        else
          FadeTransition(
            opacity: Tween<double>(begin: 0.35, end: 0.9).animate(
                CurvedAnimation(parent: breath, curve: Curves.easeInOut)),
            child: halo,
          ),
        child,
      ]),
    );
  }
}

/// The thing that stands on a jar spot (a glass jar, a clay pot or a sack),
/// [height] tall, feet at the bottom of the box. [item] is the ingredient
/// that shows through the glass.
class JarSpotThing extends StatelessWidget {
  const JarSpotThing({
    super.key,
    required this.spot,
    this.item,
    this.height,
  });

  final JarSpotDef spot;
  final String? item;

  /// Default: the spot's own height in picture pixels.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final h = height ?? spot.height;
    final w = h * spot.width / spot.height;
    return SizedBox(
      width: w,
      height: h,
      child: FittedBox(
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        // Only the part down to the painted bottom counts as the height,
        // so the foot of the thing is the foot of the box.
        child: Align(
            alignment: Alignment.topCenter,
            heightFactor: _bottom(),
            child: _raw()),
      ),
    );
  }

  double _bottom() {
    switch (spot.kind) {
      case SpotKind.jar:
        return jarBottomFraction(JarShape.values.firstWhere(
            (s) => s.name == spot.shape,
            orElse: () => JarShape.round));
      case SpotKind.pot:
        return 0.96;
      case SpotKind.sack:
        return 0.98;
    }
  }

  Widget _raw() {
    switch (spot.kind) {
      case SpotKind.jar:
        final shape = JarShape.values.firstWhere((s) => s.name == spot.shape,
            orElse: () => JarShape.round);
        return GlassJar(
          shape: shape,
          lid: JarLid.cloth,
          tint: const Color(0xFFC9D6B8),
          width: 60,
          child: item == null ? null : IngredientImage(item!, size: 40),
        );
      case SpotKind.pot:
        return const ClayPot(width: 60);
      case SpotKind.sack:
        return const SizedBox(
            width: 60,
            height: 60,
            child: CustomPaint(painter: SackPainter()));
    }
  }
}

/// The wooden bucket (a real picture), [height] tall.
class BucketThing extends StatelessWidget {
  const BucketThing({super.key, required this.cfg, this.height});

  final BucketCfg cfg;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final h = height ?? cfg.height;
    return SizedBox(
      width: h,
      height: h,
      child: Image.asset(cfg.image,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF6B4A2B))),
    );
  }
}

/// Every jar spot and the bucket, placed on the picture. [items] says what
/// is in each spot; a spot whose item was taken is empty and not drawn. A
/// spot that was tried and was wrong has a dim rim.
class JarSpotsLayer extends StatelessWidget {
  const JarSpotsLayer({
    super.key,
    required this.map,
    required this.cfg,
    required this.items,
    required this.taken,
    required this.tried,
    required this.breath,
  });

  final PictureMap map;
  final YagaKitchenConfig cfg;

  /// Spot id -> item id.
  final Map<String, String> items;

  /// Items in the satchel.
  final bool Function(String item) taken;

  /// Hit ids (`spot_<id>`) that were tried and were wrong.
  final Set<String> tried;
  final Animation<double> breath;

  static Key spotKey(String id) => Key('jar_spot_$id');

  /// A small soft dark ellipse under the foot of [r], so the thing looks
  /// placed on its surface. Centred on the foot (the bottom of [r]).
  static Widget _contactShadow(Rect r) {
    final w = r.width * 0.9, h = math.max(4.0, r.height * 0.16);
    return Positioned(
      left: r.center.dx - w / 2,
      top: r.bottom - h / 2,
      width: w,
      height: h,
      child: const IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.rectangle,
            gradient: RadialGradient(
                colors: [Color(0x66000000), Color(0x00000000)]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = map.scale;
    final children = <Widget>[];
    for (final spot in cfg.jarSpots) {
      final item = items[spot.id];
      if (item == null || taken(item)) continue;
      final r = map.rectToScreen(spot.rect);
      children.add(_contactShadow(r));
      children.add(Positioned.fromRect(
        key: spotKey(spot.id),
        rect: r,
        child: IgnorePointer(
          child: RimGlow(
            breath: breath,
            dim: tried.contains(spot.hitId),
            child: JarSpotThing(spot: spot, item: item, height: r.height),
          ),
        ),
      ));
    }
    final b = cfg.bucket;
    final br = map.rectToScreen(b.rect);
    // The bucket picture has a little empty margin under it.
    final bucketFoot = br.bottom - br.height * 0.05;
    children.add(_contactShadow(Rect.fromLTRB(br.center.dx - br.width * 0.25,
        bucketFoot - br.height * 0.5, br.center.dx + br.width * 0.25, bucketFoot)));
    children.add(Positioned.fromRect(
      key: spotKey(b.id),
      rect: br,
      child: IgnorePointer(
        child: RimGlow(
          breath: breath,
          dim: tried.contains(b.hitId),
          child: BucketThing(cfg: b, height: b.height * s),
        ),
      ),
    ));
    return Stack(clipBehavior: Clip.none, children: children);
  }
}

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
