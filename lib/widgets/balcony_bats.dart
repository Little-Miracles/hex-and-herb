import 'dart:math';

import 'package:flutter/material.dart';

import '../data/balcony_bats_cfg.dart';

/// Where bat [i] is on its slow circle and which way it flies.
class BalconyBatPose {
  const BalconyBatPose(this.centre, this.vx, this.flap);

  /// Centre of the picture, in screen pixels.
  final Offset centre;

  /// Sideways speed sign: positive flies right (the picture is mirrored).
  final double vx;

  /// Wing height, [BalconyBatsCfg.flapMin] to 1.
  final double flap;

  bool get mirrored => vx > 0;
}

/// Pose of bat [i] at loop position [t] (0..1 of [loopSec] seconds).
BalconyBatPose balconyBatPose({
  required BalconyBatsCfg cfg,
  required Offset balcony,
  required double unit,
  required double t,
  required double loopSec,
  required int i,
}) {
  final dir = i.isEven ? 1.0 : -1.0;
  final a = t * 2 * pi * dir + i * pi;
  final c = balcony + Offset(cfg.centerDx * unit, cfg.centerDy * unit);
  final rx = (cfg.radiusX + cfg.radiusStep * i) * unit;
  final ry = cfg.radiusY * unit;
  final centre = c + Offset(cos(a) * rx, sin(a) * ry);
  // d/dt of cos(a) is -sin(a) * da/dt, and da/dt has the sign of dir.
  final vx = -sin(a) * dir;
  final phase = sin(2 * pi * cfg.flapHz * t * loopSec + i * 1.3);
  final flap = cfg.flapMin + (1 - cfg.flapMin) * (0.5 + 0.5 * phase);
  return BalconyBatPose(centre, vx, flap);
}

/// The bats that circle near the top of the Wizard's tower: the side-view
/// picture, mirrored by the flight direction, wings flapping gently.
///
/// Decorative: ignores pointers and fills its parent. [t] is the 0..1 value
/// of a looping controller that lasts [loopSec] seconds.
class BalconyBats extends StatelessWidget {
  const BalconyBats({
    super.key,
    required this.cfg,
    required this.t,
    required this.balcony,
    required this.unit,
    this.loopSec = 9,
  });

  final BalconyBatsCfg cfg;
  final double t;
  final Offset balcony;
  final double unit;
  final double loopSec;

  static Key batKey(int i) => Key('balcony_bat_$i');

  @override
  Widget build(BuildContext context) {
    final h = cfg.height * unit;
    return IgnorePointer(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < cfg.count; i++) _bat(i, h),
        ],
      ),
    );
  }

  Widget _bat(int i, double h) {
    final p = balconyBatPose(
        cfg: cfg, balcony: balcony, unit: unit, t: t, loopSec: loopSec, i: i);
    return Positioned(
      left: p.centre.dx,
      top: p.centre.dy,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(p.mirrored ? -1 : 1, p.flap, 1),
          child: Image.asset(
            cfg.image,
            key: batKey(i),
            height: h,
            fit: BoxFit.fitHeight,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
