// Plans for the Wizard's laboratory as plain data and pure functions:
// the life in the room, the mist-and-Wizard introduction and the automatic
// look-around. No UI in here.
import 'dart:math';

import '../data/wizard_road_config.dart' show LabLifeCfg, RangeCfg;

/// Whole milliseconds drawn from a range given in seconds.
int _secToMs(Random r, RangeCfg range) {
  final lo = range.min * 1000;
  final hi = range.max * 1000;
  return (lo + r.nextDouble() * (hi - lo)).round();
}

/// Whole milliseconds drawn from a range already given in milliseconds.
int _ms(Random r, RangeCfg range) {
  return (range.min + r.nextDouble() * (range.max - range.min)).round();
}

/// One ghost: waits [pauseMs], then crosses the room in [crossMs] on a wavy
/// path shaped by [seed].
class GhostPlan {
  const GhostPlan(this.pauseMs, this.crossMs, this.seed);
  final int pauseMs;
  final int crossMs;
  final int seed;
}

/// The bat: flies across every [everyMs], each crossing takes [crossMs].
class BatPlan {
  const BatPlan(this.everyMs, this.crossMs);
  final int everyMs;
  final int crossMs;
}

/// A hopping pumpkin: one hop of [hopMs], then rests [pauseMs].
class HopPlan {
  const HopPlan(this.hopMs, this.pauseMs);
  final int hopMs;
  final int pauseMs;
}

/// One puff of steam rising for [riseMs]; [delayMs] spreads the puffs out.
class SteamPlan {
  const SteamPlan(this.riseMs, this.delayMs);
  final int riseMs;
  final int delayMs;
}

/// One sparkle in the air of the room, drifting for [driftMs].
class AirSparklePlan {
  const AirSparklePlan(this.driftMs, this.seed);
  final int driftMs;
  final int seed;
}

class LabLifePlan {
  const LabLifePlan._({
    required this.flameCyclesMs,
    required this.pumpkinCyclesMs,
    required this.blueFlames,
    required this.steam,
    required this.beamSparkles,
    required this.ghosts,
    required this.bat,
    required this.hoppers,
    required this.airSparkles,
  });

  /// Draws every cycle and pause inside the ranges of the config. The counts
  /// are taken from the config as they are.
  factory LabLifePlan.make(Random r, LabLifeCfg cfg) {
    return LabLifePlan._(
      flameCyclesMs: [
        for (var i = 0; i < cfg.candles.length; i++)
          _secToMs(r, cfg.flameCycleSec),
      ],
      pumpkinCyclesMs: [
        for (var i = 0; i < cfg.pumpkins.length; i++)
          _secToMs(r, cfg.pumpkinCycleSec),
      ],
      blueFlames: cfg.blueFlames,
      steam: [
        for (var i = 0; i < cfg.steamPuffs; i++)
          SteamPlan(_secToMs(r, cfg.steamRiseSec),
              _secToMs(r, cfg.steamRiseSec) ~/ 2),
      ],
      beamSparkles: cfg.beamSparkles,
      ghosts: [
        for (var i = 0; i < cfg.ghostCount; i++)
          GhostPlan(_secToMs(r, cfg.ghostPauseSec),
              _secToMs(r, cfg.ghostCrossSec), r.nextInt(1 << 30)),
      ],
      bat: BatPlan(
          _secToMs(r, cfg.batEverySec), _secToMs(r, cfg.batCrossSec)),
      hoppers: [
        for (var i = 0; i < cfg.hopperCount; i++)
          HopPlan(_ms(r, cfg.hopMs), _secToMs(r, cfg.hopPauseSec)),
      ],
      airSparkles: [
        for (var i = 0; i < cfg.airSparkleCount; i++)
          AirSparklePlan(_secToMs(r, cfg.airDriftSec), r.nextInt(1 << 30)),
      ],
    );
  }

  /// Flame cycle of each candle.
  final List<int> flameCyclesMs;

  /// Glow cycle of each painted jack-o'-lantern.
  final List<int> pumpkinCyclesMs;

  final int blueFlames;
  final List<SteamPlan> steam;
  final int beamSparkles;
  final List<GhostPlan> ghosts;
  final BatPlan bat;
  final List<HopPlan> hoppers;
  final List<AirSparklePlan> airSparkles;

  /// Everything that animates at once; the bat counts as one.
  int get animatedItems =>
      flameCyclesMs.length +
      pumpkinCyclesMs.length +
      blueFlames +
      steam.length +
      beamSparkles +
      ghosts.length +
      1 +
      hoppers.length +
      airSparkles.length;
}

/// The Wizard stepping out of the mist. All times in ms from the screen
/// opening: the mist swirls up, the Wizard fades in, then the mist thins.
class LabIntroTimeline {
  const LabIntroTimeline({
    required this.mistInMs,
    required this.wizardFadeMs,
    required this.mistThinMs,
  })  : assert(mistInMs >= 0),
        assert(wizardFadeMs > 0),
        assert(mistThinMs > 0);

  final int mistInMs;
  final int wizardFadeMs;
  final int mistThinMs;

  /// The first moment the Wizard is fully visible; the bubbles start here.
  int get bubbleStartMs => mistInMs + wizardFadeMs;

  /// The mist is gone.
  int get endMs => bubbleStartMs + mistThinMs;

  /// 0 until the mist is up, then linear to 1.
  double wizardOpacity(int t) {
    if (t <= mistInMs) return 0;
    if (t >= bubbleStartMs) return 1;
    return (t - mistInMs) / wizardFadeMs;
  }

  /// Up within [mistInMs], held while the Wizard fades, then thins to 0.
  double mistOpacity(int t) {
    if (t <= 0) return 0;
    if (t < mistInMs) return t / mistInMs;
    if (t <= bubbleStartMs) return 1;
    if (t >= endMs) return 0;
    return 1 - (t - bubbleStartMs) / mistThinMs;
  }
}

/// The automatic look-around on portrait screens: back and forth between two
/// stops, resting at each. A pure function of time.
class LabPan {
  const LabPan({
    required this.a,
    required this.b,
    required this.speedPerSec,
    required this.pauseMs,
  })  : assert(speedPerSec > 0),
        assert(pauseMs >= 0);

  final double a;
  final double b;
  final double speedPerSec;
  final int pauseMs;

  double get _travelMs => (b - a).abs() / speedPerSec * 1000;

  /// View position 0..1 after [ms]; starts resting at [a].
  double positionAt(int ms) {
    final travel = _travelMs;
    if (travel <= 0 || ms <= 0) return a;
    final leg = pauseMs + travel;
    final cycle = 2 * leg;
    var t = ms % cycle;
    if (t < pauseMs) return a; // rest at a
    if (t < leg) return a + (b - a) * ((t - pauseMs) / travel);
    t -= leg;
    if (t < pauseMs) return b; // rest at b
    return b + (a - b) * ((t - pauseMs) / travel);
  }

  /// A drag of [dx] pixels over [rangePx] hidden pixels. Dragging right moves
  /// the picture right, so the view moves left. Stays inside 0..1.
  static double dragged(double pos, double dx, double rangePx) {
    if (rangePx <= 0) return pos;
    return min(1.0, max(0.0, pos - dx / rangePx));
  }
}
