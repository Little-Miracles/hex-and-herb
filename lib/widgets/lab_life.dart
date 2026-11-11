import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../data/wizard_road_config.dart' show LabCfg, LabLifeCfg, Pt;
import '../game/frame_cache.dart';
import '../game/lab_plans.dart';
import 'hut_inside_effects.dart' show coverPoint;

/// The decorative life in the Wizard's laboratory: candle flames, blue flames
/// and green steam at the cauldron, a moonbeam with sparkles, glowing
/// jack-o'-lanterns, ghosts, a bat, hopping pumpkins and sparkles in the air.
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
  });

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
  late final List<double> _hopX;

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
    final n = widget.plan.hoppers.length;
    _hopX = [for (var k = 0; k < n; k++) (k + 1) / (n + 1)];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decode the ghost frames a few at a time; missing files are skipped.
    preloadFrames(context, kGhostFrames);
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
                    hopX: _hopX,
                    floorY: cfg.wizard.anchor.y,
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

    final bat = widget.plan.bat;
    final batCycle = bat.everyMs + bat.crossMs;
    final bl = (ms + bat.everyMs * 0.4) % batCycle;
    if (bl >= bat.everyMs && _life.batImage.isNotEmpty) {
      final q = (bl - bat.everyMs) / bat.crossMs;
      final p = Pt(1.1 - 1.2 * q, _life.batY + 0.03 * math.sin(q * math.pi * 5));
      final at = coverPoint(screen, aspect, align, p);
      final h = _life.batHeight * pictureH;
      final flap = 0.7 + 0.3 * math.sin(ms / 1000 * 2 * math.pi * 6).abs();
      children.add(Positioned(
        left: at.dx - h / 2,
        top: at.dy - h / 2,
        width: h,
        height: h,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(1, flap, 1),
          child: Image.asset(
            _life.batImage,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        ),
      ));
    }
    return Stack(clipBehavior: Clip.hardEdge, children: children);
  }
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
    required this.hopX,
    required this.floorY,
  }) : super(repaint: Listenable.merge([clock, pos]));

  final Animation<double> clock;
  final ValueListenable<double> pos;
  final double Function() seconds;
  final double aspect;
  final LabLifeCfg life;
  final LabLifePlan plan;
  final List<Offset> beamSpots;
  final List<Offset> airSpots;
  final List<double> hopX;

  /// Picture fraction of the floor line the hoppers sit on.
  final double floorY;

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
    for (var k = 0; k < plan.hoppers.length; k++) {
      _hopper(canvas, at(Pt(hopX[k], floorY)), unit, ms, plan.hoppers[k], k);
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

  void _hopper(Canvas canvas, Offset foot, double unit, double ms, HopPlan h, int k) {
    final cycle = h.hopMs + h.pauseMs;
    final local = (ms + k * 1311) % cycle;
    var jump = 0.0;
    var squash = 1.0;
    if (local < h.hopMs) {
      final q = local / h.hopMs;
      jump = math.sin(q * math.pi);
      // Stretches in the air.
      squash = 1 + 0.2 * jump;
    }
    final r = unit * life.hopperHeight / 2;
    final w = r * 2 / squash;
    final hh = r * 2 * squash;
    final body = Rect.fromLTWH(
        foot.dx - w / 2, foot.dy - hh - jump * unit * 0.05, w, hh);
    _p.color = const Color(0xFFE8780A);
    canvas.drawOval(body, _p);
    _p.color = const Color(0xFF2A1400);
    final eye = r * 0.22;
    canvas.drawCircle(body.center + Offset(-r * 0.3, -r * 0.1), eye, _p);
    canvas.drawCircle(body.center + Offset(r * 0.3, -r * 0.1), eye, _p);
    _p.color = const Color(0xFF3F6B22);
    canvas.drawRect(
        Rect.fromCenter(
            center: Offset(body.center.dx, body.top), width: r * 0.2, height: r * 0.3),
        _p);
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
