import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/wizard_road_config.dart' show LabCfg, LabLifeCfg, Pt;
import '../game/frame_cache.dart';
import '../game/lab_plans.dart';
import 'hut_inside_effects.dart' show coverPoint;

/// The decorative life in the Wizard's laboratory: candle flames, blue flames
/// and green steam at the cauldron, a moonbeam with sparkles, glowing
/// jack-o'-lanterns, ghosts, two bats that hang head down from the beam and
/// now and then fly a loop, hopping jack-o'-lantern clips and sparkles in the air.
///
/// Decorative only: the whole widget ignores pointers, so every tap and drag
/// reaches the screen and the Top_Bar. Every position is a fraction of the
/// wide picture, mapped with the same cover transform as the picture
/// ([coverPoint]) and the current pan [pos] (0..1), so an item stays on its
/// spot of the picture on every screen shape. Sizes are fractions of the
/// displayed picture height and scale uniformly.
///
/// One looping clock drives everything (it stops by itself when the route is
/// covered, and is released in `dispose`). The code-drawn items are one
/// painter; ghosts and the bat are pictures, and an item whose picture does
/// not decode is skipped without any message.
class LabLife extends StatefulWidget {
  const LabLife({
    super.key,
    required this.config,
    required this.plan,
    required this.pos,
    this.quiet = false,
  });

  /// True while a speech bubble is open: no bat drops off then, so a bat
  /// never flies across a bubble.
  final bool quiet;

  final LabCfg config;
  final LabLifePlan plan;

  /// Pan position 0..1, the same value the backdrop is aligned with.
  final ValueListenable<double> pos;

  /// Frame rate of the ghost frames.
  static const int ghostFps = 14;

  @override
  State<LabLife> createState() => _LabLifeState();
}

class _LabLifeState extends State<LabLife> with SingleTickerProviderStateMixin {
  /// The clock runs for an hour and then starts over; times are seconds.
  static const int _loopSec = 3600;

  late final AnimationController _clock;
  late final List<Offset> _beamSpots;
  late final List<Offset> _airSpots;
  late final List<String> _jackFrames;

  /// Whether the flight that starts at the key may happen (decided once).
  final Map<int, bool> _flightOk = {};

  LabLifeCfg get _life => widget.config.life;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      duration: const Duration(seconds: _loopSec),
    )..repeat();
    final r = math.Random(widget.plan.hashCode ^ 0x5eed);
    _beamSpots = [
      for (var i = 0; i < widget.plan.beamSparkles; i++)
        Offset(r.nextDouble(), r.nextDouble()),
    ];
    _airSpots = [
      for (final a in widget.plan.airSparkles)
        Offset(math.Random(a.seed).nextDouble(),
            math.Random(a.seed + 1).nextDouble()),
    ];
    _jackFrames = numberedFrames(
        _life.jackDir, _life.jackPrefix, _life.jackCount);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decode the ghost frames a few at a time; missing files are skipped.
    preloadFrames(context, kGhostFrames);
    preloadFrames(context, _jackFrames);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  double get _seconds => _clock.value * _loopSec;

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(builder: (context, box) {
          final screen = box.biggest;
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _LabLifePainter(
                    clock: _clock,
                    pos: widget.pos,
                    seconds: () => _seconds,
                    aspect: cfg.imageAspect,
                    life: _life,
                    plan: widget.plan,
                    beamSpots: _beamSpots,
                    airSpots: _airSpots,
                  ),
                ),
              ),
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_clock, widget.pos]),
                  builder: (context, _) => _pictures(screen),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  /// Ghosts and the bat: pictures placed with the picture's cover transform.
  Widget _pictures(Size screen) {
    final cfg = widget.config;
    final aspect = cfg.imageAspect;
    final align = Alignment(2 * widget.pos.value - 1, 0);
    final pictureH = math.max(screen.height, screen.width / aspect);
    final ms = _seconds * 1000;
    final children = <Widget>[];

    for (var i = 0; i < widget.plan.ghosts.length; i++) {
      final g = widget.plan.ghosts[i];
      final cycle = g.pauseMs + g.crossMs;
      final local = (ms + i * 997) % cycle; // staggered starts
      if (local < g.pauseMs) continue;
      final q = (local - g.pauseMs) / g.crossMs;
      final leftToRight = ((ms + i * 997) ~/ cycle + g.seed).isEven;
      final run = leftToRight ? q : 1 - q;
      final row = 0.18 + 0.4 * ((g.seed % 1000) / 1000);
      final p = Pt(-0.1 + 1.2 * run, row + 0.03 * math.sin(q * math.pi * 6 + g.seed));
      final at = coverPoint(screen, aspect, align, p);
      final h = _life.ghostHeight * pictureH;
      final frame = ((ms / 1000) * LabLife.ghostFps).floor() % kGhostFrames.length;
      final fade = math.min(1.0, math.min(q, 1 - q) * 8);
      children.add(Positioned(
        left: at.dx - h / 2,
        top: at.dy - h / 2,
        width: h,
        height: h,
        child: Opacity(
          opacity: 0.85 * fade,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(leftToRight ? 1 : -1, 1, 1),
            child: Image.asset(
              kGhostFrames[frame],
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
      ));
    }

    children.addAll(_jacks(screen, align, pictureH, ms));
    children.addAll(_bats(screen, align, pictureH, ms));
    return Stack(clipBehavior: Clip.hardEdge, children: children);
  }

  /// The jack-o'-lanterns: looping clip frames, hopping one at a time.
  List<Widget> _jacks(Size screen, Alignment align, double pictureH, double ms) {
    final life = _life;
    final aspect = widget.config.imageAspect;
    final hop = widget.plan.hoppers.activeAt(ms.floor());
    final h = life.hopperHeight * pictureH;
    final w = h * life.hopperAspect;
    final out = <Widget>[];
    for (var k = 0; k < life.spots.length; k++) {
      final foot = coverPoint(screen, aspect, align, life.spots[k]);
      final pose = _poseOf(hop, k, ms);
      final lift = pose.lift * life.hopHeight * pictureH;
      final step = (ms / 1000 * life.jackFps).floor() +
          widget.plan.jackStartFrames[k];
      final frame = _jackFrames[pingPongIndex(step, _jackFrames.length)];
      out.add(Positioned(
        left: foot.dx - w / 2,
        top: foot.dy - h - lift,
        width: w,
        height: h,
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(pose.scaleX, pose.scaleY, 1),
          child: Image.asset(
            frame,
            key: ValueKey('lab_jack_$k'),
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
      ));
    }
    return out;
  }

  /// Two bats hang head down from the beam and sway a little; every 8 to
  /// 15 s one drops, flies a short loop under the ceiling with open wings and
  /// hangs up again. The pictures are swapped: hanging, side view (mirrored
  /// to the flight direction) and front view.
  List<Widget> _bats(Size screen, Alignment align, double pictureH, double ms) {
    final life = _life;
    if (life.batHangImage.isEmpty) return const [];
    final aspect = widget.config.imageAspect;
    final h = life.batHeight * pictureH;
    var flight = widget.plan.bats.activeAt(ms.floor());
    if (flight != null) {
      // A bubble is open when the bat would drop: it stays hanging.
      final ok = _flightOk.putIfAbsent(flight.startMs, () => !widget.quiet);
      if (!ok) flight = null;
    }
    final out = <Widget>[];
    final anchors = life.batAnchors;
    for (var i = 0; i < anchors.length; i++) {
      final top = coverPoint(screen, aspect, align, anchors[i]);
      final pose = batPose(
        top: top,
        h: h,
        pictureH: pictureH,
        ms: ms,
        index: i,
        outward: anchors[i].x < 0.5 ? -1 : 1,
        flight: flight != null && flight.index == i ? flight : null,
        life: life,
      );
      final flying = pose.kind != BatKind.hang;
      final path = switch (pose.kind) {
        BatKind.hang => life.batHangImage,
        BatKind.flySide => life.batFlySideImage,
        BatKind.flyFront => life.batFlyImage,
      };
      final image = Image.asset(
        path,
        key: ValueKey('lab_bat_$i'),
        height: flying ? life.batFlyHeight * pictureH : h,
        fit: BoxFit.fitHeight,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
      out.add(Positioned(
        left: pose.at.dx,
        top: pose.at.dy,
        child: FractionalTranslation(
          // Hanging: the top edge is the hook. Flying: the centre.
          translation: Offset(-0.5, flying ? -0.5 : 0),
          child: flying
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(
                      pose.mirrored ? -1 : 1, pose.wings, 1),
                  child: image,
                )
              : Transform.rotate(
                  angle: pose.sway,
                  alignment: Alignment.topCenter,
                  child: image,
                ),
        ),
      ));
    }
    return out;
  }
}

HopPose _poseOf(TimedEvent? hop, int k, double ms) {
  if (hop == null || hop.index != k) return HopPose.rest;
  return HopPose.at((ms - hop.startMs) / hop.durationMs);
}

/// Which picture a bat shows.
enum BatKind { hang, flySide, flyFront }

/// Where one bat is and how it looks.
class BatPose {
  const BatPose({
    required this.kind,
    required this.at,
    this.sway = 0,
    this.mirrored = false,
    this.wings = 1,
  });

  final BatKind kind;

  /// Hanging: the hook (top edge of the picture). Flying: the picture centre.
  final Offset at;

  /// Hanging: turn about the hook, radians.
  final double sway;

  /// Flying sideways: the picture faces left, so flying right mirrors it.
  final bool mirrored;

  /// Flying: wing height, from the flap minimum to 1.
  final double wings;
}

/// Pose of bat [index] at [ms]. Hanging: head down from its [top] hook,
/// swaying a little. In flight: drops, flies a short loop away from the
/// middle of the room with open, flapping wings (side view mirrored to the
/// direction, front view while it turns towards the viewer) and hangs again.
BatPose batPose({
  required Offset top,
  required double h,
  required double pictureH,
  required double ms,
  required int index,
  required int outward,
  required TimedEvent? flight,
  required LabLifeCfg life,
}) {
  final sway = life.batSwayDeg * math.pi / 180 *
      math.sin(2 * math.pi * ms / (life.batSwaySec * 1000) + index * 1.7);
  final hanging = BatPose(kind: BatKind.hang, at: top, sway: sway);
  if (flight == null) return hanging;
  final q = ((ms - flight.startMs) / flight.durationMs).clamp(0.0, 1.0);
  if (q < life.batDropAt || q > life.batLandAt) return hanging;

  final loop = life.batLoop;
  double v(String k) => (loop[k] as num).toDouble() * pictureH;
  final start = top + Offset(0, h / 2);
  final x = outward * (v('dx') * math.sin(math.pi * q) +
      v('rx') * math.sin(2 * math.pi * q));
  final y = v('dy') * math.sin(math.pi * q) +
      v('ry') * (1 - math.cos(4 * math.pi * q)) / 2;
  // Sideways speed (per unit of q) and its largest possible value.
  final vx = outward * math.pi * (v('dx') * math.cos(math.pi * q) +
      2 * v('rx') * math.cos(2 * math.pi * q));
  final vMax = math.pi * (v('dx') + 2 * v('rx'));
  final front = vMax <= 0 || vx.abs() < life.batFrontBelow * vMax;
  final phase = math.sin(2 * math.pi * life.batFlapHz *
      (ms - flight.startMs) / 1000);
  final wings = life.batFlapMin + (1 - life.batFlapMin) * (0.5 + 0.5 * phase);
  return BatPose(
    kind: front ? BatKind.flyFront : BatKind.flySide,
    at: start + Offset(x, y),
    mirrored: !front && vx > 0,
    wings: wings,
  );
}

class _LabLifePainter extends CustomPainter {
  _LabLifePainter({
    required this.clock,
    required this.pos,
    required this.seconds,
    required this.aspect,
    required this.life,
    required this.plan,
    required this.beamSpots,
    required this.airSpots,
  }) : super(repaint: Listenable.merge([clock, pos]));

  final Animation<double> clock;
  final ValueListenable<double> pos;
  final double Function() seconds;
  final double aspect;
  final LabLifeCfg life;
  final LabLifePlan plan;
  final List<Offset> beamSpots;
  final List<Offset> airSpots;

  final Paint _p = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final align = Alignment(2 * pos.value - 1, 0);
    final unit = math.max(size.height, size.width / aspect); // picture height
    final ms = seconds() * 1000;
    Offset at(Pt p) => coverPoint(size, aspect, align, p);

    _beam(canvas, at(life.beamAnchor), unit, ms);
    for (var i = 0; i < life.candles.length; i++) {
      _flame(canvas, at(life.candles[i]), unit, ms, plan.flameCyclesMs[i], i,
          const Color(0xFFFFC857), 1);
    }
    for (var i = 0; i < life.pumpkins.length; i++) {
      _pumpkinGlow(canvas, at(life.pumpkins[i]), unit, ms, plan.pumpkinCyclesMs[i], i);
    }
    final cauldron = at(life.cauldron);
    for (var k = 0; k < plan.blueFlames; k++) {
      final dx = (k - (plan.blueFlames - 1) / 2) * unit * 0.045;
      _flame(canvas, cauldron + Offset(dx, unit * 0.07), unit, ms,
          700 + k * 230, k, const Color(0xFF5BA8FF), 1.3);
    }
    for (var j = 0; j < plan.steam.length; j++) {
      _steam(canvas, cauldron, unit, ms, plan.steam[j], j);
    }
    final hop = plan.hoppers.activeAt(ms.floor());
    for (var k = 0; k < life.spots.length; k++) {
      _jackFloor(canvas, at(life.spots[k]), unit, ms, _poseOf(hop, k, ms), k);
    }
    for (var i = 0; i < airSpots.length; i++) {
      _airSparkle(canvas, size, at, unit, ms, plan.airSparkles[i], airSpots[i]);
    }
  }

  void _glow(Canvas canvas, Offset c, double r, Color color, double alpha) {
    if (alpha <= 0) return;
    _p.shader = RadialGradient(colors: [
      color.withOpacity(alpha.clamp(0.0, 1.0)),
      color.withOpacity(0),
    ]).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, _p);
    _p.shader = null;
  }

  void _flame(Canvas canvas, Offset c, double unit, double ms, int cycleMs,
      int i, Color color, double scale) {
    final inten = 0.75 + 0.25 * math.sin(2 * math.pi * ms / cycleMs + i * 1.3);
    _glow(canvas, c, unit * 0.05 * scale, color, 0.35 * inten);
    final w = unit * 0.007 * scale;
    final h = unit * 0.02 * scale * (0.85 + 0.3 * inten);
    final path = Path()
      ..moveTo(c.dx, c.dy - h)
      ..quadraticBezierTo(c.dx + w * 1.6, c.dy - h * 0.2, c.dx, c.dy + h * 0.4)
      ..quadraticBezierTo(c.dx - w * 1.6, c.dy - h * 0.2, c.dx, c.dy - h);
    _p.color = Color.lerp(color, Colors.white, 0.55)!.withOpacity(0.9 * inten);
    canvas.drawPath(path, _p);
  }

  void _pumpkinGlow(
      Canvas canvas, Offset c, double unit, double ms, int cycleMs, int i) {
    final pulse = 0.5 + 0.5 * math.sin(2 * math.pi * ms / cycleMs + i);
    _glow(canvas, c, unit * (0.05 + 0.015 * pulse), const Color(0xFFFF8C00),
        0.22 + 0.2 * pulse);
  }

  void _steam(Canvas canvas, Offset base, double unit, double ms,
      SteamPlan s, int j) {
    final rise = s.riseMs;
    final p = ((ms + s.delayMs) % rise) / rise;
    final c = base +
        Offset(math.sin(p * math.pi * 3 + j) * unit * 0.025, -p * unit * 0.32);
    // Fades in and out before it disappears.
    final a = math.sin(p * math.pi);
    _glow(canvas, c, unit * (0.03 + 0.03 * p), const Color(0xFF7CE08A), 0.4 * a);
  }

  void _beam(Canvas canvas, Offset top, double unit, double ms) {
    final w = unit * 0.05;
    final len = unit * 0.5;
    final dx = unit * 0.18;
    final shimmer = 0.8 + 0.2 * math.sin(ms / 700);
    final path = Path()
      ..moveTo(top.dx - w, top.dy)
      ..lineTo(top.dx + w, top.dy)
      ..lineTo(top.dx + w + dx, top.dy + len)
      ..lineTo(top.dx - w + dx, top.dy + len);
    final rect = Rect.fromLTWH(top.dx - w, top.dy, 2 * w + dx, len);
    _p.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        const Color(0xFFCFE0FF).withOpacity(0.26 * shimmer),
        const Color(0xFFCFE0FF).withOpacity(0),
      ],
    ).createShader(rect);
    canvas.drawPath(path, _p);
    _p.shader = null;
    for (var k = 0; k < beamSpots.length; k++) {
      final s = beamSpots[k];
      final twinkle = 0.5 + 0.5 * math.sin(ms / 400 + k * 1.9);
      final x = top.dx + (s.dx * 2 - 1) * w + dx * s.dy;
      final y = top.dy + s.dy * len;
      _p.color = Colors.white.withOpacity(0.8 * twinkle * (1 - s.dy * 0.6));
      canvas.drawCircle(Offset(x, y), unit * 0.0035, _p);
    }
  }

  /// The warm glow on the floor around a jack-o'-lantern, pulsing with its
  /// candle, and the soft shadow that shrinks while it is in the air.
  void _jackFloor(
      Canvas canvas, Offset foot, double unit, double ms, HopPose pose, int k) {
    final pulse = 0.5 + 0.5 * math.sin(2 * math.pi * ms / (1300 + k * 170) + k);
    final r = unit * life.jackGlowRadius * (0.95 + 0.1 * pulse);
    canvas.save();
    canvas.translate(foot.dx, foot.dy - unit * life.hopperHeight * 0.1);
    canvas.scale(1, 0.4); // a glow on the floor is flat
    _glow(canvas, Offset.zero, r, const Color(0xFFFF8C00), 0.28 + 0.14 * pulse);
    canvas.restore();

    final w = unit * life.hopperHeight * life.hopperAspect * 0.8 *
        (1 - 0.4 * pose.lift);
    _p.color = Colors.black.withOpacity(0.35 * (1 - 0.5 * pose.lift));
    canvas.drawOval(
        Rect.fromCenter(center: foot, width: w, height: w * 0.25), _p);
  }

  void _airSparkle(Canvas canvas, Size size, Offset Function(Pt) at,
      double unit, double ms, AirSparklePlan a, Offset spot) {
    final p = ((ms + a.seed % a.driftMs) % a.driftMs) / a.driftMs;
    final c = at(Pt(spot.dx, spot.dy)) +
        Offset(math.sin(p * math.pi * 2 + a.seed) * unit * 0.015, -p * unit * 0.06);
    _p.color = const Color(0xFFFFF3C4).withOpacity(0.8 * math.sin(p * math.pi));
    canvas.drawCircle(c, unit * 0.003, _p);
  }

  @override
  bool shouldRepaint(_LabLifePainter oldDelegate) =>
      oldDelegate.plan != plan ||
      oldDelegate.life != life ||
      oldDelegate.aspect != aspect;
}
