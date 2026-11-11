import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/wizard_road_config.dart' show Pt, SkyCfg;

/// The star space sky, drawn in code only: a gradient, twinkling stars,
/// constellations (dots joined by thin faint lines) and a slow sideways drift.
///
/// One painter and one looping clock. The clock's loop is the drift loop; each
/// star's twinkle period is rounded so a whole number of twinkles fit in the
/// loop, which keeps the wrap-around invisible. Everything comes from [sky].
class StarSpace extends StatefulWidget {
  const StarSpace({super.key, required this.sky});

  final SkyCfg sky;

  @override
  State<StarSpace> createState() => _StarSpaceState();
}

class _StarSpaceState extends State<StarSpace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock;
  late StarSky _plan;

  @override
  void initState() {
    super.initState();
    _plan = StarSky.make(widget.sky);
    _clock = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (widget.sky.driftSecPerLoop * 1000).round()),
    )..repeat();
  }

  @override
  void didUpdateWidget(StarSpace old) {
    super.didUpdateWidget(old);
    if (!identical(old.sky.m, widget.sky.m)) _plan = StarSky.make(widget.sky);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.expand(
        child: CustomPaint(painter: StarSkyPainter(_plan, _clock)),
      ),
    );
  }
}

/// One star: position (screen fractions), size and twinkle.
class SkyStar {
  const SkyStar(this.x, this.y, this.size, this.twinkles, this.phase);
  final double x;
  final double y;

  /// Radius as a fraction of the screen's short side.
  final double size;

  /// Whole number of twinkles in one drift loop.
  final int twinkles;
  final double phase;
}

/// The fixed plan of a sky, built once from the config (seeded, so it is the
/// same sky on every visit).
class StarSky {
  const StarSky(this.top, this.bottom, this.stars, this.lines, this.loopSec);

  final Color top;
  final Color bottom;
  final List<SkyStar> stars;
  final List<List<Pt>> lines;
  final double loopSec;

  static StarSky make(SkyCfg sky) {
    final r = math.Random(sky.seed);
    final loop = sky.driftSecPerLoop;
    final stars = <SkyStar>[];
    for (var i = 0; i < sky.stars; i++) {
      final period = sky.twinkleMinSec +
          r.nextDouble() * (sky.twinkleMaxSec - sky.twinkleMinSec);
      stars.add(SkyStar(
        r.nextDouble(),
        r.nextDouble(),
        0.0012 + r.nextDouble() * 0.0028,
        math.max(1, (loop / period).round()),
        r.nextDouble(),
      ));
    }
    return StarSky(
      Color(sky.top),
      Color(sky.bottom),
      stars,
      sky.constellations,
      loop,
    );
  }
}

class StarSkyPainter extends CustomPainter {
  StarSkyPainter(this.plan, this.clock) : super(repaint: clock);

  final StarSky plan;
  final Animation<double> clock;

  final Paint _fill = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1
    ..color = const Color(0x33BFD4FF);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    _fill.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [plan.top, plan.bottom],
    ).createShader(rect);
    canvas.drawRect(rect, _fill);
    _fill.shader = null;

    final t = clock.value;
    final unit = size.shortestSide;
    final w = size.width;

    // Slow drift to the left; a copy one screen to the right hides the seam.
    for (var copy = 0; copy < 2; copy++) {
      final dx = (-t + copy) * w;
      _paintLines(canvas, size, dx);
    }
    for (final s in plan.stars) {
      final twinkle =
          0.5 + 0.5 * math.sin(2 * math.pi * (s.twinkles * t + s.phase));
      _fill.color = const Color(0xFFEAF2FF).withOpacity(0.25 + 0.75 * twinkle);
      final x = ((s.x - t) % 1.0) * w;
      canvas.drawCircle(Offset(x, s.y * size.height), s.size * unit, _fill);
    }
  }

  void _paintLines(Canvas canvas, Size size, double dx) {
    for (final c in plan.lines) {
      if (c.length < 2) continue;
      final path = Path();
      for (var i = 0; i < c.length; i++) {
        final p = Offset(c[i].x * size.width + dx, c[i].y * size.height);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, _line);
      _fill.color = const Color(0xCCEAF2FF);
      for (final q in c) {
        canvas.drawCircle(
            Offset(q.x * size.width + dx, q.y * size.height),
            size.shortestSide * 0.004,
            _fill);
      }
    }
  }

  @override
  bool shouldRepaint(StarSkyPainter oldDelegate) =>
      oldDelegate.plan != plan || oldDelegate.clock != clock;
}
