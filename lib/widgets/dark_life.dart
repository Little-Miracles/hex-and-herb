import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../data/yaga_road_config.dart';
import '../game/dark_eyes.dart';

const Color _kTreeColor = Color(0xFF2A3A5C);
const Color _kFireflyColor = Color(0xFFD6F26B);
/// The two eye colours of the dark (the hut's cat uses them too).
const Color kEyesYellow = Color(0xFFFFD54A);
const Color kEyesGreen = Color(0xFF8CFF6B);

/// Code-drawn life in the darkness: pairs of eyes that open and close,
/// a few fireflies and barely visible swaying trees at the edges.
/// Subtle on purpose and never takes taps. [strength] is 1 in the dark and
/// lower while the ropes are active.
class DarkLife extends StatefulWidget {
  const DarkLife({
    super.key,
    required this.config,
    required this.strength,
    this.random,
    this.keepOut,
  });

  final DarkLifeCfg config;
  final double strength;

  /// Screen areas (for a size) where nothing is drawn, e.g. the creatures
  /// and the hint under the ropes.
  final List<Rect> Function(Size size)? keepOut;
  final math.Random? random;

  @override
  State<DarkLife> createState() => DarkLifeState();
}

class DarkLifeState extends State<DarkLife>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final EyeSchedule schedule =
      EyeSchedule(widget.random ?? math.Random(), widget.config);
  final ValueNotifier<int> _nowMs = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      schedule.advance(elapsed.inMilliseconds);
      _nowMs.value = elapsed.inMilliseconds;
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _nowMs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: widget.strength),
          duration: const Duration(milliseconds: 600),
          builder: (context, strength, _) => CustomPaint(
            key: const Key('dark_life_paint'),
            size: Size.infinite,
            painter: DarkLifePainter(
              config: widget.config,
              schedule: schedule,
              nowMs: _nowMs,
              strength: strength,
              keepOut: widget.keepOut,
            ),
          ),
        ),
      ),
    );
  }
}

class DarkLifePainter extends CustomPainter {
  DarkLifePainter({
    required this.config,
    required this.schedule,
    required this.nowMs,
    required this.strength,
    this.keepOut,
  }) : super(repaint: nowMs);

  final DarkLifeCfg config;
  final EyeSchedule schedule;
  final ValueNotifier<int> nowMs;
  final double strength;
  final List<Rect> Function(Size size)? keepOut;

  List<Rect> _blocked = const [];

  bool _isBlocked(Offset p, double margin) {
    for (final r in _blocked) {
      if (r.inflate(margin).contains(p)) return true;
    }
    return false;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || strength <= 0) return;
    _blocked = keepOut?.call(size) ?? const [];
    final now = nowMs.value;
    // Everything fades in over the first seconds.
    final fade = (now / 1500).clamp(0.0, 1.0) * strength;
    _trees(canvas, size, now, fade);
    _fireflies(canvas, size, now, fade);
    _eyes(canvas, size, now, fade);
  }

  void _trees(Canvas canvas, Size size, int now, double fade) {
    final alpha = config.treeOpacity * fade;
    if (alpha <= 0) return;
    final w = size.width * config.treeWidth;
    final paint = Paint()..color = _kTreeColor.withOpacity(alpha);
    final stroke = Paint()
      ..color = _kTreeColor.withOpacity(alpha)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final left in const [true, false]) {
      final dir = left ? 1.0 : -1.0;
      final base = Offset(left ? 0 : size.width, size.height);
      // Slow sway, a different phase on each side.
      final sway = math.sin(now / 1000 * 2 * math.pi / 7 + (left ? 0 : 2)) * 0.02;
      canvas.save();
      canvas.translate(base.dx, base.dy);
      canvas.rotate(sway * dir);
      final trunk = Path()
        ..moveTo(-dir * w * 0.1, 0)
        ..lineTo(dir * w * 0.7, 0)
        ..lineTo(dir * w * 0.35, -size.height * 0.95)
        ..lineTo(-dir * w * 0.1, -size.height * 0.95)
        ..close();
      canvas.drawPath(trunk, paint);
      for (var i = 0; i < 4; i++) {
        final y = -size.height * (0.25 + 0.17 * i);
        stroke.strokeWidth = w * (0.16 - 0.025 * i);
        final len = w * (1.5 - 0.2 * i);
        canvas.drawLine(Offset(dir * w * 0.3, y),
            Offset(dir * (w * 0.3 + len), y - size.height * 0.07), stroke);
      }
      canvas.restore();
    }
  }

  void _fireflies(Canvas canvas, Size size, int now, double fade) {
    final n = config.fireflies;
    if (n <= 0 || fade <= 0) return;
    final s = now / 1000;
    for (var i = 0; i < n; i++) {
      final bx = 0.12 + 0.76 * ((i * 0.37 + 0.11) % 1.0);
      final by = 0.25 + 0.6 * ((i * 0.61 + 0.23) % 1.0);
      final x = (bx + math.sin(s * (0.35 + i * 0.05) + i) * 0.04) * size.width;
      final y = (by + math.cos(s * (0.28 + i * 0.04) + i * 2) * 0.03) * size.height;
      final pulse = 0.5 + 0.5 * math.sin(s * (1.1 + i * 0.13) + i);
      final a = (0.12 + 0.3 * pulse) * fade;
      final c = Offset(x, y);
      if (_isBlocked(c, 10)) continue;
      canvas.drawCircle(
          c,
          9,
          Paint()
            ..shader = RadialGradient(colors: [
              _kFireflyColor.withOpacity(a * 0.6),
              _kFireflyColor.withOpacity(0),
            ]).createShader(Rect.fromCircle(center: c, radius: 9)));
      canvas.drawCircle(c, 1.6, Paint()..color = _kFireflyColor.withOpacity(a));
    }
  }

  void _eyes(Canvas canvas, Size size, int now, double fade) {
    final gap = size.height * config.eyeSize;
    for (final p in schedule.pairs) {
      final open = EyeSchedule.openness(p, now);
      if (open <= 0) continue;
      final color = p.green ? kEyesGreen : kEyesYellow;
      final centre = Offset(p.x * size.width, p.y * size.height);
      if (_isBlocked(centre, gap)) continue;
      for (final side in const [-1.0, 1.0]) {
        final c = centre + Offset(side * gap / 2, 0);
        final rect = Rect.fromCenter(
            center: c, width: gap * 0.34, height: gap * 0.2 * open);
        canvas.drawCircle(
            c,
            gap * 0.45,
            Paint()
              ..shader = RadialGradient(colors: [
                color.withOpacity(0.28 * open * fade),
                color.withOpacity(0),
              ]).createShader(Rect.fromCircle(center: c, radius: gap * 0.45)));
        canvas.drawOval(rect, Paint()..color = color.withOpacity(0.85 * fade));
      }
    }
  }

  @override
  bool shouldRepaint(DarkLifePainter oldDelegate) =>
      oldDelegate.strength != strength ||
      oldDelegate.config != config ||
      oldDelegate.keepOut != keepOut;
}
