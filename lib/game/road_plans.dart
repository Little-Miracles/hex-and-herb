import 'dart:math';
import 'dart:ui' show Offset;

import '../data/yaga_road_config.dart';
import 'rope_round.dart';

/// Whole number in [lo, hi], both included.
int _between(Random r, int lo, int hi) =>
    hi <= lo ? lo : lo + r.nextInt(hi - lo + 1);

/// The walk: [stepCount] steps, one footprint per step while points last.
class WalkPlan {
  WalkPlan(this.stepCount, this.footprintPoints);

  final int stepCount;
  final int footprintPoints;

  /// Step k -> index of its footprint point, or null when none is left.
  List<int?> get footprintIndexPerStep => [
        for (var k = 0; k < stepCount; k++) k < footprintPoints ? k : null,
      ];

  int get footprintsShown => min(stepCount, footprintPoints);
}

/// Fog opacity after [steps] steps: each step takes [reducePerStep] of the
/// start value away. Never below 0 and never going up with more steps.
double foggedOpacity(double start, double reducePerStep, int steps) =>
    start * (1 - reducePerStep * steps).clamp(0.0, 1.0);

/// One glowing hand print: when it appears, on which side, which point.
class HandPrintEvent {
  const HandPrintEvent(this.atMs, this.left, this.pointIndex);
  final int atMs;
  final bool left;
  final int pointIndex;
}

class HandPrintPlan {
  const HandPrintPlan(this.events);
  final List<HandPrintEvent> events;

  /// 4..6 prints, sides alternate, gaps from the config.
  static HandPrintPlan make(
      Random r, List<Offset> leftPoints, List<Offset> rightPoints, HandPrintsCfg cfg) {
    final count = _between(r, cfg.min, cfg.max);
    final queues = <bool, List<int>>{true: [], false: []};
    int next(bool left) {
      final q = queues[left]!;
      if (q.isEmpty) {
        final n = left ? leftPoints.length : rightPoints.length;
        q.addAll(List<int>.generate(n, (i) => i)..shuffle(r));
      }
      return q.removeLast();
    }

    var left = r.nextBool();
    var t = 0;
    final events = <HandPrintEvent>[];
    for (var i = 0; i < count; i++) {
      if (i > 0) t += _between(r, cfg.gapMinMs, cfg.gapMaxMs);
      events.add(HandPrintEvent(t, left, next(left)));
      left = !left;
    }
    return HandPrintPlan(events);
  }
}

/// When things happen in the dark, counted from the moment the light dies:
/// the ghost (0), the apprentice's line, each hand print, then the ropes.
class DarkTimeline {
  const DarkTimeline(this.newThingsMs);

  /// Sorted times when something new shows up; the last one is the ropes.
  final List<int> newThingsMs;

  int get ropesAtMs => newThingsMs.last;

  /// The longest stretch with nothing new on screen.
  int get maxGapMs {
    var gap = 0;
    for (var i = 1; i < newThingsMs.length; i++) {
      gap = max(gap, newThingsMs[i] - newThingsMs[i - 1]);
    }
    return gap;
  }

  /// Time of the first hand print is [DarkCfg.handPrintsAtMs] + event time.
  static int ropesAfter(DarkCfg d, int lastPrintMs) =>
      d.handPrintsAtMs + lastPrintMs + d.afterPrintsMs;

  factory DarkTimeline.fromPrints(DarkCfg d, List<int> printTimesMs) {
    final times = <int>[
      0,
      d.apprenticeAtMs,
      for (final t in printTimesMs) d.handPrintsAtMs + t,
      ropesAfter(d, printTimesMs.isEmpty ? 0 : printTimesMs.last),
    ]..sort();
    return DarkTimeline(times);
  }

  factory DarkTimeline.fromPlan(DarkCfg d, HandPrintPlan plan) =>
      DarkTimeline.fromPrints(d, [for (final e in plan.events) e.atMs]);

  /// The slowest the config allows: most prints, the longest gaps.
  factory DarkTimeline.worstCase(DarkCfg d) => DarkTimeline.fromPrints(
      d, [for (var i = 0; i < d.handPrints.max; i++) i * d.handPrints.gapMaxMs]);
}

/// One lightning strike on the Wizard's road.
class Strike {
  const Strike({
    required this.startMs,
    required this.flashMs,
    required this.shakeMs,
    required this.shakeAmplitudePx,
    required this.seed,
  });
  final int startMs;
  final int flashMs;
  final int shakeMs;
  final double shakeAmplitudePx;

  /// Shapes the bolt.
  final int seed;

  /// The shake always settles back to zero.
  double get shakeEndOffsetPx => 0;
}

class LightningPlan {
  const LightningPlan(this.strikes);
  final List<Strike> strikes;

  int get thunderCount => strikes.length;

  /// 2..3 strikes; the gap is counted from the end of one flash to the next.
  static LightningPlan make(Random r, LightningCfg cfg) {
    final count = _between(r, cfg.min, cfg.max);
    var t = 0;
    final strikes = <Strike>[];
    for (var i = 0; i < count; i++) {
      final flash = _between(r, cfg.flashMinMs, cfg.flashMaxMs);
      strikes.add(Strike(
        startMs: t,
        flashMs: flash,
        shakeMs: _between(r, cfg.shakeMinMs, cfg.shakeMaxMs),
        shakeAmplitudePx: min(cfg.shakePx, 12),
        seed: r.nextInt(1 << 30),
      ));
      t += flash + _between(r, cfg.gapMinMs, cfg.gapMaxMs);
    }
    return LightningPlan(strikes);
  }
}

/// A uniform pick from [items]; used for the helper and the wrong line.
T pickOne<T>(Random r, List<T> items) => items[r.nextInt(items.length)];

/// Which creature hangs on which rope this round: a permutation where
/// element i is the creature on rope i.
List<Creature> shuffleCreaturesOnRopes(Random r) =>
    List<Creature>.of(Creature.values)..shuffle(r);
