// The cartoon kick of Baba Yaga as a plain timeline: tilt, thump, jolt, BONK,
// tumble, one after the other. No UI in here.
import 'dart:math';
import 'dart:ui';

import '../data/wizard_road_config.dart' show YagaKickCfg;

class KickSegment {
  const KickSegment(this.startMs, this.endMs);

  final int startMs;
  final int endMs;

  int get durationMs => endMs - startMs;
}

class KickTimeline {
  const KickTimeline._({
    required this.tilt,
    required this.thump,
    required this.jolt,
    required this.bonk,
    required this.tumble,
    required this.starCount,
    required this.joltSeed,
  });

  /// Builds the consecutive segments from the config. [random] only picks the
  /// seed of the jolt shake.
  factory KickTimeline.make(Random random, YagaKickCfg cfg) {
    var t = 0;
    KickSegment next(int ms) {
      final s = KickSegment(t, t + ms);
      t += ms;
      return s;
    }

    return KickTimeline._(
      tilt: next(cfg.tiltMs),
      thump: next(cfg.thumpMs),
      jolt: next(cfg.joltMs),
      bonk: next(cfg.bonkMs),
      tumble: next(cfg.tumbleMs),
      starCount: cfg.stars,
      joltSeed: random.nextInt(1 << 30),
    );
  }

  /// Quick tilt-and-lunge of the figure.
  final KickSegment tilt;

  /// The first part of the stomp sound.
  final KickSegment thump;

  /// One hard shake of the screen.
  final KickSegment jolt;

  /// The BONK burst with spinning stars.
  final KickSegment bonk;

  /// The whole picture rotates and leaves to the right.
  final KickSegment tumble;

  /// Number of spinning cartoon stars (5..8).
  final int starCount;

  final int joltSeed;

  int get totalMs => tumble.endMs;
}

/// Shake offset [msSinceJoltStart] ms into the jolt. Never longer than
/// [amplitudePx] on either axis, and exactly zero outside `0..joltMs`.
Offset joltOffset(
    int msSinceJoltStart, int joltMs, double amplitudePx, int seed) {
  if (msSinceJoltStart < 0 || msSinceJoltStart >= joltMs) return Offset.zero;
  final fade = 1 - msSinceJoltStart / joltMs;
  final phase = (seed % 628) / 100;
  final dx = sin(msSinceJoltStart * 0.9 + phase);
  final dy = cos(msSinceJoltStart * 1.3 + phase * 0.7);
  return Offset(amplitudePx * fade * dx, amplitudePx * fade * dy);
}
