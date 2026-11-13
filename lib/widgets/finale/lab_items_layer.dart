import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../../data/finale_config.dart';
import '../../data/yaga_road_config.dart' show Pt;
import '../../game/finale/lab_game.dart';
import '../../game/yaga_kitchen.dart' show GatherResult;
import '../fly_to_book.dart';
import '../hut_inside_effects.dart' show coverPoint;
import '../ingredient_image.dart';
import '../kitchen_vessels.dart';
import '../story_bubble.dart' show bubbleTextStyle;
import '../tr_text.dart';
import 'draw_kit.dart';

/// Where [px] (a rectangle in pixels of the lab picture) lands on screen when
/// the picture is painted with BoxFit.cover and [alignment]. The same cover
/// transform as the backdrop, so items stay glued to their spot.
Rect labRectOnScreen(Size screen, double imageAspect, Alignment alignment,
    Rect px, Size picture) {
  final a = coverPoint(screen, imageAspect, alignment,
      Pt(px.left / picture.width, px.top / picture.height));
  final b = coverPoint(screen, imageAspect, alignment,
      Pt(px.right / picture.width, px.bottom / picture.height));
  return Rect.fromPoints(a, b);
}

/// Smallest side of a tappable zone, in logical pixels.
const double kMinHit = 44;

/// The six Magician items on the laboratory picture. The first tap on an item
/// sways it and shows its name for [LabConfig.tagMs]; a second tap within that
/// time takes it. A tag that runs out needs a fresh first tap. What a take
/// means (points, bubbles) is decided by [LabGame]; the result is reported
/// through [onResult]. A right item then flies to the book.
class LabItemsLayer extends StatefulWidget {
  const LabItemsLayer({
    super.key,
    required this.config,
    required this.game,
    required this.screen,
    required this.alignment,
    required this.imageAspect,
    required this.bookTarget,
    required this.onResult,
  });

  final LabConfig config;
  final LabGame game;

  /// Size of the screen the layer fills.
  final Size screen;

  /// How the lab picture is aligned now (the pan).
  final Alignment alignment;
  final double imageAspect;

  /// Where the right items fly to (the book button).
  final Offset bookTarget;
  final void Function(LabItemDef item, GatherResult result) onResult;

  static Key itemKey(String id) => ValueKey('lab_item_$id');
  static Key tagKey(String id) => ValueKey('lab_tag_$id');

  @override
  State<LabItemsLayer> createState() => _LabItemsLayerState();
}

class _Flight {
  _Flight(this.id, this.item, this.rect);
  final int id;
  final LabItemDef item;
  final Rect rect;
}

class _LabItemsLayerState extends State<LabItemsLayer>
    with SingleTickerProviderStateMixin {
  /// Items whose name tag is showing, with the timer that ends it.
  final Map<String, Timer> _tags = {};
  final Set<String> _swaying = {};
  final List<_Flight> _flights = [];
  int _flightId = 0;
  late final AnimationController _sway = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 500))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) {
        setState(_swaying.clear);
      }
    });

  @override
  void initState() {
    super.initState();
    widget.game.addListener(_changed);
  }

  @override
  void didUpdateWidget(LabItemsLayer old) {
    super.didUpdateWidget(old);
    if (old.game != widget.game) {
      old.game.removeListener(_changed);
      widget.game.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.game.removeListener(_changed);
    for (final t in _tags.values) {
      t.cancel();
    }
    _tags.clear();
    _sway.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _kick(String id) {
    _swaying.add(id);
    _sway.forward(from: 0);
  }

  void _tap(LabItemDef item, Rect rect) {
    if (widget.game.stage != LabStage.gathering) return;
    final tag = _tags.remove(item.id);
    if (tag == null) {
      // First tap: sway and show the name, no points.
      setState(() => _kick(item.id));
      _tags[item.id] = Timer(Duration(milliseconds: widget.config.tagMs), () {
        _tags.remove(item.id);
        if (mounted) setState(() {});
      });
      setState(() {});
      return;
    }
    tag.cancel();
    final result = widget.game.take(item.id);
    setState(() {
      if (result == GatherResult.right) {
        _flights.add(_Flight(++_flightId, item, rect));
      } else if (result != GatherResult.ignored) {
        _kick(item.id);
      }
    });
    widget.onResult(item, result);
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final gathering = widget.game.stage == LabStage.gathering;
    final children = <Widget>[];
    final tags = <Widget>[];
    for (final item in cfg.items) {
      if (widget.game.found.contains(item.id)) continue;
      final rect = labRectOnScreen(widget.screen, widget.imageAspect,
          widget.alignment, item.rect, cfg.picture);
      final hitW = math.max(rect.width, kMinHit);
      final hitH = math.max(rect.height, kMinHit);
      final hit = Rect.fromCenter(
          center: rect.center, width: hitW, height: hitH);
      children.add(Positioned.fromRect(
        rect: hit,
        child: GestureDetector(
          key: LabItemsLayer.itemKey(item.id),
          behavior: HitTestBehavior.opaque,
          onTap: gathering ? () => _tap(item, rect) : null,
          child: Center(
            child: SizedBox(
              width: rect.width,
              height: rect.height,
              child: AnimatedBuilder(
                animation: _sway,
                builder: (_, child) {
                  final k = _swaying.contains(item.id) ? _sway.value : 0.0;
                  final angle = math.sin(k * math.pi * 4) * 0.14 * (1 - k);
                  return Transform.rotate(
                      angle: angle, alignment: Alignment.bottomCenter, child: child);
                },
                child: LabItemArt(item: item, width: rect.width, height: rect.height),
              ),
            ),
          ),
        ),
      ));
      if (_tags.containsKey(item.id)) {
        tags.add(Positioned(
          left: rect.center.dx,
          top: rect.top - 4,
          child: FractionalTranslation(
            translation: const Offset(-0.5, -1),
            child: IgnorePointer(child: _NameTag(item.name, LabItemsLayer.tagKey(item.id))),
          ),
        ));
      }
    }
    return Stack(fit: StackFit.expand, children: [
      ...children,
      ...tags,
      for (final f in _flights)
        FlyToBook(
          key: ValueKey('lab_flight_${f.id}'),
          from: f.rect.center,
          to: widget.bookTarget,
          size: Size(math.max(f.rect.width, 40), math.max(f.rect.height, 40)),
          onDone: () {
            if (mounted) setState(() => _flights.removeWhere((x) => x.id == f.id));
          },
          child: LabItemArt(
              item: f.item, width: math.max(f.rect.width, 40), height: math.max(f.rect.height, 40)),
        ),
    ]);
  }
}

class _NameTag extends StatelessWidget {
  const _NameTag(this.name, Key key) : super(key: key);
  final String name;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.6),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kMagicianGlow.withOpacity(0.8), width: 1),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(name,
              maxLines: 1,
              style: bubbleTextStyle().copyWith(fontSize: 16)),
        ),
      );
}

/// One item drawn in its box: the ingredient picture with the violet-blue
/// glow, or a vessel from `kitchen_vessels.dart` with the same glow. A missing
/// picture shows the usual labelled placeholder inside [IngredientImage].
class LabItemArt extends StatelessWidget {
  const LabItemArt({
    super.key,
    required this.item,
    required this.width,
    required this.height,
  });

  final LabItemDef item;
  final double width, height;

  @override
  Widget build(BuildContext context) {
    final side = math.min(width, height);
    Widget art;
    switch (item.draw) {
      case 'flaxseed_oil_bottle':
        art = FittedBox(
          fit: BoxFit.contain,
          alignment: Alignment.bottomCenter,
          child: FlaxseedOilBottle(width: side),
        );
        break;
      case 'maple_syrup_jar':
        art = FittedBox(
          fit: BoxFit.contain,
          alignment: Alignment.bottomCenter,
          child: MapleSyrupJar(width: side),
        );
        break;
      default:
        return SizedBox(
          width: width,
          height: height,
          child: Center(
              child: IngredientImage(item.id, size: side, glow: true)),
        );
    }
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _VesselGlow(),
        child: art,
      ),
    );
  }
}

/// The violet-blue glow behind a code-drawn vessel: an additive radial glow
/// that fades to nothing at its edge.
class _VesselGlow extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    softGlow(canvas, size.center(Offset.zero), size.longestSide * 0.62,
        kMagicianGlow.withOpacity(0.55));
  }

  @override
  bool shouldRepaint(_VesselGlow oldDelegate) => false;
}
