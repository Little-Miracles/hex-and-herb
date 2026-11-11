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

/// One planned event of a schedule: starts at [startMs], lasts [durationMs],
/// and belongs to item number [index] (a bat or a pumpkin).
class TimedEvent {
  const TimedEvent(this.startMs, this.durationMs, this.index);
  final int startMs;
  final int durationMs;
  final int index;

  int get endMs => startMs + durationMs;
}

/// A list of one-at-a-time events that is made as far ahead as it is asked.
/// The next event starts after the previous one has ended plus a random gap,
/// so two events never run together.
abstract class _OneAtATime {
  _OneAtATime(this._random, this.items);

  final Random _random;

  /// How many things can be picked (bats or pumpkins).
  final int items;
  final List<TimedEvent> events = [];

  int _gapMs();
  int _durationMs();

  void _extendTo(int ms) {
    while (events.isEmpty || events.last.endMs <= ms) {
      final after = events.isEmpty ? 0 : events.last.endMs;
      var pick = _random.nextInt(items);
      // Not the same one twice in a row, when there is a choice.
      if (items > 1 && events.isNotEmpty && pick == events.last.index) {
        pick = (pick + 1 + _random.nextInt(items - 1)) % items;
      }
      events.add(TimedEvent(after + _gapMs(), _durationMs(), pick));
    }
  }

  /// The event that runs at [ms], or null.
  TimedEvent? activeAt(int ms) {
    if (ms < 0) return null;
    _extendTo(ms);
    var lo = 0;
    var hi = events.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) ~/ 2;
      final e = events[mid];
      if (ms < e.startMs) {
        hi = mid - 1;
      } else if (ms >= e.endMs) {
        lo = mid + 1;
      } else {
        return e;
      }
    }
    return null;
  }
}

/// The bats: one of them drops off every 8..15 s, flies a short loop under
/// the ceiling and hangs up again. Only one flies at a time.
class BatSchedule extends _OneAtATime {
  BatSchedule(Random random, int bats, this._every, this._flight)
      : super(random, bats);

  final RangeCfg _every;
  final RangeCfg _flight;

  @override
  int _gapMs() => _secToMs(_random, _every);

  @override
  int _durationMs() => _secToMs(_random, _flight);
}

/// The pumpkins: one hop at a time, with a random pause (2..6 s) between
/// the end of one hop and the start of the next.
class HopSchedule extends _OneAtATime {
  HopSchedule(Random random, int pumpkins, this._hop, this._pause)
      : super(random, pumpkins);

  final RangeCfg _hop;
  final RangeCfg _pause;

  @override
  int _gapMs() => _secToMs(_random, _pause);

  @override
  int _durationMs() => _ms(_random, _hop);
}

/// What a pumpkin looks like [t] (0..1) into its hop: how high it is
/// (0..1 of the hop height) and its squash and stretch.
class HopPose {
  const HopPose(this.lift, this.scaleX, this.scaleY);
  final double lift;
  final double scaleX;
  final double scaleY;

  static const HopPose rest = HopPose(0, 1, 1);

  /// Squash before the jump (first 20%), stretch in the air (next 60%),
  /// squash on landing and settle (last 20%).
  factory HopPose.at(double t) {
    if (t <= 0 || t >= 1) return rest;
    if (t < 0.2) {
      final u = t / 0.2;
      return HopPose(0, 1 + 0.15 * u, 1 - 0.2 * u);
    }
    if (t < 0.8) {
      final u = (t - 0.2) / 0.6;
      final air = sin(u * pi);
      return HopPose(air, 1.15 - 0.25 * air, 0.8 + 0.4 * air);
    }
    final u = (t - 0.8) / 0.2;
    return HopPose(0, 1.15 - 0.15 * u, 0.8 + 0.2 * u);
  }
}

/// Frame index of a looping clip that plays 1 -> count -> 1 without a jump.
/// [step] counts frames since the start (add a start frame to desync clips).
int pingPongIndex(int step, int count) {
  if (count <= 1) return 0;
  final period = 2 * (count - 1);
  final s = step % period;
  return s < count ? s : period - s;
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
    required this.bats,
    required this.hoppers,
    required this.jackStartFrames,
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
      bats: BatSchedule(Random(r.nextInt(1 << 30)), cfg.batAnchors.length,
          cfg.batEverySec, cfg.batCrossSec),
      hoppers: HopSchedule(Random(r.nextInt(1 << 30)), cfg.hopperCount,
          cfg.hopMs, cfg.hopPauseSec),
      // Every pumpkin's candle starts on its own frame.
      jackStartFrames: [
        for (var i = 0; i < cfg.hopperCount; i++) r.nextInt(cfg.jackCount),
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
  final BatSchedule bats;
  final HopSchedule hoppers;

  /// First frame of the jack-o'-lantern clip for each pumpkin.
  final List<int> jackStartFrames;
  final List<AirSparklePlan> airSparkles;

  /// Everything that animates at once; each bat and pumpkin counts once.
  int get animatedItems =>
      flameCyclesMs.length +
      pumpkinCyclesMs.length +
      blueFlames +
      steam.length +
      beamSparkles +
      ghosts.length +
      bats.items +
      hoppers.items +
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
