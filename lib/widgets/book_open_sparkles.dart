import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// A short, code-only magic burst played once from the centre of the book when
/// the Book_Overlay opens: 16–20 small silver and ghostly blue-teal sparkles
/// fly outward and fade within ~900 ms, with a brief soft glow flash at the
/// centre of the page (Bugfix 2.4).
///
/// Everything is drawn by [_SparklePainter] (a plain [CustomPainter]) — no
/// particle engine and no new assets. The item count is capped at 20 to keep
/// it light on a 2014 laptop (steering: `tech.md` performance).
class BookOpenSparkles extends StatefulWidget {
  const BookOpenSparkles({
    super.key,
    required this.onCompleted,
    this.count = 18,
  }) : assert(count >= 16 && count <= 20, 'count must be 16–20 (Bugfix 2.4)');

  /// Number of sparkles (16–20, hard-capped at 20).
  final int count;

  /// Fired once the burst finishes, so the overlay can drop this widget and
  /// free the controller.
  final VoidCallback onCompleted;

  @override
  State<BookOpenSparkles> createState() => _BookOpenSparklesState();
}

class _BookOpenSparklesState extends State<BookOpenSparkles>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 900);

  late final AnimationController _controller;
  late final List<_Spark> _sparks;
  bool _done = false;

  @override
  void initState() {
    super.initState();

    final math.Random rng = math.Random(42);
    _sparks = List<_Spark>.generate(widget.count, (int i) {
      // Spread the angles roughly evenly around the circle with a little jitter.
      final double base = (i / widget.count) * 2 * math.pi;
      final double angle = base + (rng.nextDouble() - 0.5) * 0.6;
      final double distance = 0.35 + rng.nextDouble() * 0.45; // frac of radius
      final double size = 0.6 + rng.nextDouble() * 0.8; // relative star size
      // Alternate silver and ghostly blue-teal.
      final Color color =
          i.isEven ? HexColors.silver : HexColors.ghostGlow;
      return _Spark(
        angle: angle,
        distance: distance,
        size: size,
        color: color,
      );
    });

    _controller = AnimationController(vsync: this, duration: _duration)
      ..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed && !_done) {
          _done = true;
          widget.onCompleted();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, _) {
          return CustomPaint(
            painter: _SparklePainter(
              sparks: _sparks,
              t: _controller.value,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

/// One sparkle: a fixed direction/distance/size/colour. Its position and
/// opacity are derived each frame from the shared progress [t].
class _Spark {
  const _Spark({
    required this.angle,
    required this.distance,
    required this.size,
    required this.color,
  });

  final double angle;
  final double distance;
  final double size;
  final Color color;
}

/// Paints the outward-flying sparkles and the central glow flash. At most 20
/// tiny four-point stars per frame plus one radial flash — cheap to redraw.
class _SparklePainter extends CustomPainter {
  _SparklePainter({required this.sparks, required this.t});

  final List<_Spark> sparks;

  /// Progress 0..1 across the ~900 ms burst.
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = size.center(Offset.zero);
    final double radius = size.shortestSide * 0.42;

    // ── Central glow flash: rises fast, gone by ~40% of the burst ──────────
    final double flash = t < 0.4 ? _bump(t / 0.4) : 0.0;
    if (flash > 0.0) {
      final double r = radius * (0.25 + 0.35 * flash);
      final Paint glow = Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            HexColors.ghostGlow.withOpacity(0.55 * flash),
            HexColors.ghostGlow.withOpacity(0.0),
          ],
        ).createShader(Rect.fromCircle(center: centre, radius: r));
      canvas.drawCircle(centre, r, glow);
    }

    // ── Sparkles flying outward and fading ────────────────────────────────
    final double eased = Curves.easeOut.transform(t);
    final double opacity = (1.0 - t).clamp(0.0, 1.0);
    for (final _Spark s in sparks) {
      if (opacity <= 0.0) continue;
      final double dist = radius * s.distance * eased;
      final Offset p = centre +
          Offset(math.cos(s.angle) * dist, math.sin(s.angle) * dist);
      final double starR = s.size * 5.0 * (0.6 + 0.4 * opacity);
      final Paint paint = Paint()
        ..color = s.color.withOpacity(opacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.0);
      _drawStar(canvas, p, starR, paint);
    }
  }

  /// A quick 0→1→0 bump for the flash.
  double _bump(double x) => math.sin(x * math.pi);

  /// A small four-point star centred at [c].
  void _drawStar(Canvas canvas, Offset c, double r, Paint paint) {
    final double thin = r * 0.28;
    final Path path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + thin, c.dy - thin)
      ..lineTo(c.dx + r, c.dy)
      ..lineTo(c.dx + thin, c.dy + thin)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - thin, c.dy + thin)
      ..lineTo(c.dx - r, c.dy)
      ..lineTo(c.dx - thin, c.dy - thin)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SparklePainter oldDelegate) => oldDelegate.t != t;
}
