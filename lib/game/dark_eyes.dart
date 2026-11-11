import 'dart:math';

import '../data/yaga_road_config.dart';

/// One pair of eyes that opens, blinks and closes in the dark.
class EyePair {
  const EyePair(this.x, this.y, this.startMs, this.lifeMs, this.green);

  /// Screen fractions (0..1).
  final double x;
  final double y;
  final int startMs;
  final int lifeMs;
  final bool green;
}

/// Decides where and when the eyes show up: a new pair somewhere else every
/// [DarkLifeCfg.eyeNewMinMs]..[DarkLifeCfg.eyeNewMaxMs], never more than
/// [maxPairs] at once.
class EyeSchedule {
  EyeSchedule(this.random, this.cfg, {int firstAtMs = 500})
      : _nextAt = firstAtMs;

  static const int maxPairs = 3;

  final Random random;
  final DarkLifeCfg cfg;
  final List<EyePair> pairs = [];
  int _nextAt;

  /// Every pair that was ever created, in order (for tests).
  final List<EyePair> history = [];

  /// Moves the clock to [nowMs]: drops finished pairs, adds new ones.
  void advance(int nowMs) {
    pairs.removeWhere((p) => nowMs >= p.startMs + p.lifeMs);
    while (nowMs >= _nextAt) {
      if (pairs.length < maxPairs) {
        final pair = _make(_nextAt);
        pairs.add(pair);
        history.add(pair);
      }
      final lo = cfg.eyeNewMinMs;
      final hi = cfg.eyeNewMaxMs;
      _nextAt += hi <= lo ? lo : lo + random.nextInt(hi - lo + 1);
    }
  }

  EyePair _make(int startMs) {
    // Somewhere else: far enough from the pairs that are still there.
    var x = 0.5;
    var y = 0.5;
    for (var tries = 0; tries < 8; tries++) {
      x = 0.1 + random.nextDouble() * 0.8;
      y = 0.2 + random.nextDouble() * 0.65;
      final clear = pairs.every((p) => (p.x - x).abs() + (p.y - y).abs() > 0.3);
      if (clear) break;
    }
    return EyePair(x, y, startMs, cfg.eyeLifeMs, random.nextBool());
  }

  /// How open a pair is at [nowMs]: 0 closed, 1 wide open. Opens slowly,
  /// blinks once in the middle, closes slowly.
  static double openness(EyePair p, int nowMs) {
    final t = (nowMs - p.startMs) / p.lifeMs;
    if (t <= 0 || t >= 1) return 0;
    if (t < 0.25) return t / 0.25;
    if (t > 0.75) return (1 - t) / 0.25;
    // A short blink around the middle.
    final b = (t - 0.5).abs();
    if (b < 0.04) return b / 0.04;
    return 1;
  }
}
