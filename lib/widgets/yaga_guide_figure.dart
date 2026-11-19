import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/yaga_kitchen_config.dart';
import '../game/hut_guide_layout.dart';
import 'frame_animation.dart';
import 'placeholder_asset.dart';

/// Baba Yaga standing in her hut, near an edge of the screen, with a soft
/// warm shadow under her feet. She breathes a little (a slow scale between
/// 1.00 and 1.015) and tilts toward the player while she speaks. It takes no
/// taps. The parent passes the [layout] (see `GuideLayout.compute`).
class YagaGuideFigure extends StatelessWidget {
  const YagaGuideFigure({
    super.key,
    required this.layout,
    required this.pose,
    required this.poseKey,
    required this.side,
    required this.speaking,
    required this.breath,
    this.opacity = 1,
  });

  final GuideLayout layout;
  final GuidePoseCfg pose;

  /// `point` or `herbs`; changes cross-fade the picture.
  final String poseKey;

  /// The edge she stands near, 'left' or 'right'.
  final String side;
  final bool speaking;

  /// 0..1 slow, looping with reverse.
  final Animation<double> breath;

  /// 0..1; she fades in when she walks in at the door.
  final double opacity;

  static const Key figureKey = Key('yaga_guide');
  static const Key shadowKey = Key('yaga_guide_shadow');

  /// Largest breathing scale.
  static const double breathMax = 1.015;

  /// Tilt toward the player while she speaks (radians).
  static const double tilt = 0.035;

  @override
  Widget build(BuildContext context) {
    final r = layout.sprite;
    return Positioned.fromRect(
      rect: r.inflate(r.width * 0.2).translate(0, 0),
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity,
          child: Center(
            child: SizedBox(
              width: r.width,
              height: r.height,
              child: Stack(clipBehavior: Clip.none, children: [
                // The shadow under her feet.
                Positioned(
                  key: shadowKey,
                  left: -r.width * 0.1,
                  right: -r.width * 0.1,
                  bottom: -r.height * 0.025,
                  height: r.height * 0.07,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.rectangle,
                      gradient: RadialGradient(
                        colors: [Color(0x99291606), Color(0x00291606)],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: breath,
                    builder: (_, child) => Transform.scale(
                      scale: 1 +
                          (breathMax - 1) *
                              Curves.easeInOut.transform(breath.value),
                      alignment: Alignment.bottomCenter,
                      child: child,
                    ),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                          end: speaking ? (side == 'left' ? tilt : -tilt) : 0),
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOut,
                      builder: (_, angle, child) => Transform.rotate(
                          angle: angle,
                          alignment: Alignment.bottomCenter,
                          child: child),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: Transform(
                          key: ValueKey('yaga_guide_$poseKey'),
                          alignment: Alignment.center,
                          transform: pose.mirroredAt(side)
                              ? (Matrix4.identity()..scale(-1.0, 1.0, 1.0))
                              : Matrix4.identity(),
                          child: pose.frames.isNotEmpty
                              // A short move played once; the last frame stays.
                              ? FrameAnimationWidget(
                                  frames: pose.frames,
                                  fps: pose.fps,
                                  loop: false,
                                  placeholderLabel: 'yaga',
                                  // While loading: the first frame, or
                                  // nothing; never a coloured box.
                                  loading: Image.asset(pose.frames.first,
                                      fit: BoxFit.contain,
                                      gaplessPlayback: true,
                                      errorBuilder: (_, __, ___) =>
                                          const SizedBox.shrink()),
                                )
                              : Image.asset(
                                  pose.image,
                                  fit: BoxFit.contain,
                                  alignment: Alignment.bottomCenter,
                                  errorBuilder: (_, __, ___) => PlaceholderWidget(
                                      label: pose.image.split('/').last,
                                      color: const Color(0xFF6B4A2B)),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The six ingredients as little icons: grey until found, in colour with a
/// small tick when found. It takes no taps.
class IngredientList extends StatelessWidget {
  const IngredientList({
    super.key,
    required this.items,
    required this.found,
    required this.icon,
    this.size = 30,
  });

  final List<String> items;
  final bool Function(String item) found;

  /// Builds the picture of one ingredient at [size].
  final Widget Function(String item, double size) icon;
  final double size;

  static Key iconKey(String id) => Key('list_icon_$id');
  static Key tickKey(String id) => Key('list_tick_$id');

  static const ColorFilter _grey = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final id in items)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: SizedBox(
              key: iconKey(id),
              width: size,
              height: size,
              child: Stack(clipBehavior: Clip.none, children: [
                found(id)
                    ? icon(id, size)
                    : Opacity(
                        opacity: 0.5,
                        child: ColorFiltered(
                            colorFilter: _grey, child: icon(id, size))),
                if (found(id))
                  Positioned(
                    key: tickKey(id),
                    right: -3,
                    bottom: -3,
                    child: Container(
                      width: math.max(12, size * 0.4),
                      height: math.max(12, size * 0.4),
                      decoration: const BoxDecoration(
                          color: Color(0xFF3E8F4A), shape: BoxShape.circle),
                      child: Icon(Icons.check,
                          size: math.max(9, size * 0.3), color: Colors.white),
                    ),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }
}
