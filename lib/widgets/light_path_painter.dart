import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'cover_frames.dart';

/// A glowing head runs along [points] (fractions of the square backdrop) and
/// leaves a fading tail. Plays once in about [duration], then calls [onReached].
class LightPathAnimation extends StatefulWidget {
  const LightPathAnimation({
    super.key,
    required this.points,
    required this.onReached,
    this.duration = const Duration(milliseconds: 1200),
    this.color = const Color(0xFFFFE9A8),
  });

  final List<Offset> points;
  final VoidCallback onReached;
  final Duration duration;
  final Color color;

  @override
  State<LightPathAnimation> createState() => _LightPathAnimationState();
}

class _LightPathAnimationState extends State<LightPathAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onReached();
      });
    if (widget.points.length < 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onReached();
      });
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(
          builder: (_, box) => CustomPaint(
            size: box.biggest,
            painter: LightPathPainter(
              points: widget.points,
              progress: _c,
              color: widget.color,
            ),
          ),
        ),
      );
}

/// Draws the head and tail for the current [progress] (0..1). No particles.
class LightPathPainter extends CustomPainter {
  LightPathPainter({
    required this.points,
    required this.progress,
    this.color = const Color(0xFFFFE9A8),
    this.tail = 0.35,
  }) : super(repaint: progress);

  final List<Offset> points;
  final Animation<double> progress;
  final Color color;

  /// Length of the tail as a fraction of the whole path.
  final double tail;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final map = CoverMapper(size);
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final p = map.toScreen(points[i].dx, points[i].dy);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    final metrics = path.computeMetrics().toList();
    final total = metrics.fold<double>(0, (s, m) => s + m.length);
    if (total <= 0) return;

    final headAt = total * progress.value.clamp(0.0, 1.0);
    final tailLen = total * tail;
    const steps = 6;
    // Tail: a few strokes, older ones thinner and fainter.
    for (var s = 0; s < steps; s++) {
      final from = headAt - tailLen * (s + 1) / steps;
      final to = headAt - tailLen * s / steps;
      final seg = _extract(metrics, from < 0 ? 0 : from, to);
      if (seg == null) continue;
      final k = 1 - s / steps;
      canvas.drawPath(
        seg,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2 + 6 * k
          ..color = color.withOpacity(0.55 * k)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 + 4 * k),
      );
    }

    final head = _pointAt(metrics, headAt);
    if (head == null) return;
    final fade = progress.value > 0.9 ? (1 - progress.value) / 0.1 : 1.0;
    canvas.drawCircle(
      head,
      16,
      Paint()
        ..shader = ui.Gradient.radial(head, 16, [
          color.withOpacity(0.9 * fade),
          color.withOpacity(0),
        ]),
    );
    canvas.drawCircle(
        head, 4, Paint()..color = Colors.white.withOpacity(fade));
  }

  Path? _extract(List<ui.PathMetric> metrics, double from, double to) {
    if (to <= from) return null;
    final out = Path();
    var offset = 0.0;
    for (final m in metrics) {
      final a = from - offset;
      final b = to - offset;
      if (b > 0 && a < m.length) {
        out.addPath(
            m.extractPath(a < 0 ? 0 : a, b > m.length ? m.length : b), Offset.zero);
      }
      offset += m.length;
    }
    return out;
  }

  Offset? _pointAt(List<ui.PathMetric> metrics, double dist) {
    var offset = 0.0;
    for (final m in metrics) {
      if (dist <= offset + m.length) {
        return m.getTangentForOffset(dist - offset)?.position;
      }
      offset += m.length;
    }
    final last = metrics.last;
    return last.getTangentForOffset(last.length)?.position;
  }

  @override
  bool shouldRepaint(LightPathPainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.color != color ||
      oldDelegate.tail != tail;
}
