// Baba Yaga's hit as a plain timeline: the swing frames, then the BAM burst
// (with the jolt on top of it), then the tumble. No UI in here.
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
    required this.swing,
    required this.bam,
    required this.jolt,
    required this.tumble,
    required this.flashes,
    required this.popMs,
    required this.burstSeed,
    required this.joltSeed,
  });

  /// Builds the segments from the config. [random] only picks the seeds and
  /// the small shifts of the flashes.
  factory KickTimeline.make(Random random, YagaKickCfg cfg) {
    // Frame 1 shows at 0 ms, the last frame at (count - 1) / fps.
    final swingMs =
        ((cfg.baba.frameCount - 1) * 1000 / cfg.baba.fps).round();
    final swing = KickSegment(0, swingMs);
    final bam = KickSegment(swing.endMs, swing.endMs + cfg.bamMs);
    final jolt = KickSegment(bam.startMs, bam.startMs + cfg.joltMs);
    final tumble = KickSegment(bam.endMs, bam.endMs + cfg.tumbleMs);
    return KickTimeline._(
      swing: swing,
      bam: bam,
      jolt: jolt,
      tumble: tumble,
      flashes: _flashes(random, bam, cfg.flashes, cfg.flashMs),
      popMs: cfg.popMs,
      burstSeed: random.nextInt(1 << 30),
      joltSeed: random.nextInt(1 << 30),
    );
  }

  /// Splits the burst time into equal slots and puts one white flash in each,
  /// shifted a little inside its slot. Flashes never overlap.
  static List<KickSegment> _flashes(
      Random r, KickSegment bam, int count, int flashMs) {
    final slot = bam.durationMs / count;
    final len = min(flashMs, slot.floor());
    return [
      for (var i = 0; i < count; i++)
        () {
          final room = (slot - len).floor();
          final shift = room > 0 ? r.nextInt(room + 1) : 0;
          final start = bam.startMs + (slot * i).floor() + shift;
          return KickSegment(start, start + len);
        }(),
    ];
  }

  /// The frames of the swing; the last one is the moment of the hit.
  final KickSegment swing;

  /// The BAM burst: pop-in, then flicker and crackle. Starts at the hit.
  final KickSegment bam;

  /// One hard shake of the screen; starts with the hit, inside [bam].
  final KickSegment jolt;

  /// The whole picture rotates and leaves to the right.
  final KickSegment tumble;

  /// 3..4 quick white flashes inside [bam].
  final List<KickSegment> flashes;

  /// Length of the pop-in at the start of [bam].
  final int popMs;

  final int burstSeed;
  final int joltSeed;

  int get totalMs => tumble.endMs;
}

/// Index (0-based) of the swing frame shown [ms] into the swing: 12 fps, once,
/// and the last frame stays.
int swingFrameAt(int ms, int fps, int count) {
  if (ms <= 0) return 0;
  return min(count - 1, ms * fps ~/ 1000);
}

/// Scale of the burst [msSinceHit] ms after the hit: 0 -> 1.2 -> 1 within
/// [popMs], then 1.
double popScale(int msSinceHit, int popMs) {
  if (msSinceHit <= 0) return 0;
  if (msSinceHit >= popMs) return 1;
  final q = msSinceHit / popMs;
  if (q < 0.6) {
    final u = q / 0.6;
    return 1.2 * (1 - (1 - u) * (1 - u)); // ease out to 1.2
  }
  return 1.2 - 0.2 * ((q - 0.6) / 0.4);
}

/// Lengths of the rays of the burst, as fractions of the full radius. They
/// differ from one another (0.55 .. 1.0), and neighbours always differ.
List<double> burstRayLengths(int seed, int count) {
  final r = Random(seed);
  final out = <double>[];
  for (var i = 0; i < count; i++) {
    var v = 0.55 + 0.45 * r.nextDouble();
    // A long ray next to a long ray looks like one fat ray; push it apart.
    if (i > 0 && (v - out[i - 1]).abs() < 0.12) {
      v = out[i - 1] > 0.78 ? v - 0.2 : v + 0.2;
      v = v.clamp(0.55, 1.0).toDouble();
    }
    out.add(v);
  }
  return out;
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
