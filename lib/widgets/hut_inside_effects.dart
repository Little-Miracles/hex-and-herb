import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/yaga_road_config.dart';

/// Where a point of a wide picture lands on screen when it is painted with
/// BoxFit.cover and [alignment].
Offset coverPoint(Size screen, double imageAspect, Alignment alignment, Pt p) {
  final scale = math.max(screen.width, screen.height * imageAspect);
  final w = scale;
  final h = scale / imageAspect;
  final dx = (screen.width - w) * (1 + alignment.x) / 2;
  final dy = (screen.height - h) * (1 + alignment.y) / 2;
  return Offset(dx + p.x * w, dy + p.y * h);
}

/// [n] slow puffs of steam rising from [base]; [t] is the loop position 0..1.
/// Used by the cauldron and by the kitchen (a wrong vessel steams too).
/// [strength] scales how visible the puffs are.
void paintSteamPuffs(Canvas canvas, Offset base, double unit, double t, int n,
    {double strength = 1.0}) {
  final paint = Paint();
  for (var i = 0; i < n; i++) {
    final p = (t + i / n) % 1.0;
    final sway = math.sin((p * 2 + i * 0.7) * math.pi) * unit * 0.25;
    final pos = base + Offset(sway + (i % 3 - 1) * unit * 0.12, -p * unit * 1.8);
    final r = unit * (0.2 + 0.35 * p);
    paint.color = const Color(0xFFDCE4EA)
        .withOpacity((0.22 * strength * math.sin(p * math.pi)).clamp(0.0, 1.0));
    canvas.drawCircle(pos, r, paint);
  }
}

/// Soft curling steam over the cauldron: [n] semi-transparent wisps that
/// rise, sway, widen and fade, tinted green by the brew near the pot. [t] is
/// the loop position 0..1; every wisp makes a whole number of rises per loop.
/// One soft radial gradient per wisp, no blur. Returns how many wisps were
/// drawn (always [n], so a test can compare it with the config).
int paintCauldronSteam(Canvas canvas, Offset base, double unit, double t, int n) {
  final paint = Paint();
  for (var i = 0; i < n; i++) {
    final cycles = 1 + (i % 2);
    final p = (t * cycles + i / n) % 1.0;
    // 0..1, different for every wisp: size, phase and strength.
    final seed = ((i * 37) % 11) / 11.0;
    final phase = (p * 1.6 + seed * 2 + i * 0.7) * math.pi;
    final sway = math.sin(phase) * unit * (0.2 + 0.16 * p);
    final pos = base +
        Offset((i % 5 - 2) * unit * 0.09 + sway, -p * unit * 2.0);
    final w = unit * (0.16 + 0.5 * p) * (0.8 + 0.5 * seed);
    final squash = 1.5 + 0.7 * (1 - p);
    // The wisp leans the way it is swaying.
    final lean = math.cos(phase) * 0.45;
    final strength = (0.27 * math.pow(math.sin(p * math.pi), 1.3) *
            (0.7 + 0.3 * seed))
        .toDouble();
    final tint = Color.lerp(
        const Color(0xFF8FDB9E), const Color(0xFFDDEEE6), p.clamp(0.0, 1.0))!;
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(lean);
    canvas.scale(1, squash);
    paint.shader = RadialGradient(
      colors: [
        tint.withOpacity(strength),
        tint.withOpacity(strength * 0.55),
        tint.withOpacity(strength * 0.15),
        tint.withOpacity(0),
      ],
      stops: const [0, 0.4, 0.75, 1],
    ).createShader(Rect.fromCircle(center: Offset.zero, radius: w));
    canvas.drawCircle(Offset.zero, w, paint);
    canvas.restore();
  }
  return n;
}

/// Fire, steam and lantern glow inside the hut. Code-drawn, one
/// AnimationController, at most 30 particles in total (the config parser
/// keeps fire + steam + 1 lantern glow within that).
class HutInsideEffects extends StatefulWidget {
  const HutInsideEffects({
    super.key,
    required this.config,
    required this.alignment,
    required this.imageAspect,
  });

  final HutCfg config;

  /// The alignment the backdrop is painted with now.
  final Alignment alignment;
  final double imageAspect;

  @override
  State<HutInsideEffects> createState() => _HutInsideEffectsState();
}

class _HutInsideEffectsState extends State<HutInsideEffects>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock;

  @override
  void initState() {
    super.initState();
    // One loop; every motion below repeats a whole number of times in it.
    _clock = AnimationController(
        vsync: this,
        duration: Duration(
            milliseconds: (widget.config.lanternGlowSec * 2000).round()))
      ..repeat();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _HutEffectsPainter(
            _clock,
            widget.config,
            widget.alignment,
            widget.imageAspect,
          ),
        ),
      ),
    );
  }
}

class _HutEffectsPainter extends CustomPainter {
  _HutEffectsPainter(this.clock, this.cfg, this.alignment, this.aspect)
      : super(repaint: clock);

  final Animation<double> clock;
  final HutCfg cfg;
  final Alignment alignment;
  final double aspect;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.value;
    final unit = size.height * 0.1;
    _lantern(canvas, size, t, unit);
    _fire(canvas, size, t, unit);
    _steam(canvas, size, t, unit);
  }

  void _lantern(Canvas canvas, Size size, double t, double unit) {
    final c = coverPoint(size, aspect, alignment, cfg.lantern);
    // Two pulses per loop (the loop is twice the glow period).
    final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi * 2);
    final r = unit * (1.3 + 0.25 * pulse);
    final paint = Paint()
      ..shader = RadialGradient(colors: [
        Color.fromRGBO(255, 200, 110, 0.30 + 0.15 * pulse),
        const Color(0x00FFC86E),
      ]).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, paint);
  }

  void _fire(Canvas canvas, Size size, double t, double unit) {
    final base = coverPoint(size, aspect, alignment, cfg.fire);
    final n = cfg.fireParticles;
    final glow = Paint()
      ..shader = const RadialGradient(colors: [
        Color(0x44FF9A3C),
        Color(0x00FF9A3C),
      ]).createShader(Rect.fromCircle(center: base, radius: unit * 1.6));
    canvas.drawCircle(base, unit * 1.6, glow);
    final paint = Paint();
    for (var i = 0; i < n; i++) {
      // Each flame rises and fades; 3 whole cycles per loop.
      final p = (t * 3 + i / n) % 1.0;
      final sway = math.sin((p * 2 + i) * math.pi) * unit * 0.15;
      final pos = base + Offset(sway + (i % 5 - 2) * unit * 0.08, -p * unit * 1.1);
      final r = unit * 0.16 * (1 - p * 0.7);
      paint.color = Color.lerp(const Color(0xFFFFD27A), const Color(0xFFE2541B), p)!
          .withOpacity((1 - p) * 0.8);
      canvas.drawCircle(pos, r, paint);
    }
  }

  void _steam(Canvas canvas, Size size, double t, double unit) {
    final base = coverPoint(size, aspect, alignment, cfg.cauldron);
    paintCauldronSteam(canvas, base, unit, t, cfg.steamParticles);
  }

  @override
  bool shouldRepaint(_HutEffectsPainter old) =>
      old.alignment != alignment || old.cfg != cfg || old.aspect != aspect;
}
