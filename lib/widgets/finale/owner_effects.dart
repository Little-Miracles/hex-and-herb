import 'dart:math' as math;

import 'package:flutter/material.dart';

enum OwnerEffectKind {
  /// Warm smoke rings and a few embers rising from the Dragon's nostrils.
  smoke,

  /// Small green leaves and tiny blossoms swirling up around the Leshy.
  leaves,
}

/// A short effect around a glass owner, drawn in code (26 Nov). It must not
/// look tappable: no glow, no halo, no pulse, only small moving things that
/// fall away. About 1.4 s; it ignores pointers and runs on one controller
/// (a pause stops it). Must be a child of a [Stack].
class OwnerEffect extends StatefulWidget {
  const OwnerEffect({
    super.key,
    required this.kind,
    required this.origin,
    required this.unit,
    required this.onDone,
    this.duration = const Duration(milliseconds: 1400),
  });

  final OwnerEffectKind kind;

  /// The nostrils (smoke) or the middle of the face (leaves).
  final Offset origin;

  /// The length everything is measured in (a fraction of the screen height).
  final double unit;
  final VoidCallback onDone;
  final Duration duration;

  @override
  State<OwnerEffect> createState() => _OwnerEffectState();
}

class _OwnerEffectState extends State<OwnerEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) widget.onDone();
      })
      ..forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(
            painter: widget.kind == OwnerEffectKind.smoke
                ? SmokePainter(_c.value, widget.origin, widget.unit)
                : LeavesPainter(_c.value, widget.origin, widget.unit),
          ),
        ),
      ),
    );
  }
}

/// Three warm smoke rings and a handful of embers, rising and thinning out.
class SmokePainter extends CustomPainter {
  SmokePainter(this.t, this.origin, this.unit);
  final double t;
  final Offset origin;
  final double unit;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 3; i++) {
      final local = ((t - i * 0.14) / 0.62).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final w = unit * (0.5 + 0.9 * local) * (1 - i * 0.1);
      canvas.drawOval(
        Rect.fromCenter(
            center: origin.translate(0, -unit * (0.3 + 0.9 * local)),
            width: w,
            height: w * 0.45),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = unit * 0.07 * (1 - local) + unit * 0.015
          ..color = const Color(0xFFE8D2BC).withOpacity(0.6 * (1 - local)),
      );
    }
    // Embers: small warm dots from two nostrils, drifting up and aside.
    for (var k = 0; k < 8; k++) {
      final local = ((t - 0.05 - k * 0.07) / 0.5).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final side = k.isEven ? -1.0 : 1.0;
      final start = origin.translate(side * unit * 0.1, 0);
      final p = start.translate(
          side * unit * 0.12 * local + math.sin(local * 6 + k) * unit * 0.07,
          -unit * (0.2 + 1.1 * local));
      canvas.drawCircle(
        p,
        unit * 0.035 * (1 - local * 0.5),
        Paint()
          ..color = Color.lerp(
                  const Color(0xFFFFB347), const Color(0xFFE2562B), local)!
              .withOpacity(0.9 * (1 - local)),
      );
    }
  }

  @override
  bool shouldRepaint(SmokePainter oldDelegate) => oldDelegate.t != t;
}

/// Green leaves and tiny blossoms that swirl up around the face and then fall
/// away.
class LeavesPainter extends CustomPainter {
  LeavesPainter(this.t, this.origin, this.unit);
  final double t;
  final Offset origin;
  final double unit;

  static const int leaves = 7, blossoms = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = t < 0.15 ? t / 0.15 : (t > 0.75 ? (1 - t) / 0.25 : 1.0);
    if (fade <= 0) return;
    for (var i = 0; i < leaves + blossoms; i++) {
      final isLeaf = i < leaves;
      final n = isLeaf ? i : i - leaves;
      final count = isLeaf ? leaves : blossoms;
      final phase = n * 2 * math.pi / count + (isLeaf ? 0 : 0.5);
      final swirl = phase + t * math.pi * 1.8;
      final r = unit * (isLeaf ? 0.55 : 0.7) * (0.6 + 0.4 * math.min(1, t * 3));
      // Up for the first half, then falling away.
      final rise = t < 0.5
          ? math.sin(t / 0.5 * math.pi / 2)
          : 1 - 0.9 * math.pow((t - 0.5) / 0.5, 2);
      final p = origin.translate(math.cos(swirl) * r,
          math.sin(swirl) * r * 0.35 - unit * (0.2 + 0.9 * rise));
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(swirl * 1.3);
      if (isLeaf) {
        _leaf(canvas, unit * 0.16, i, fade);
      } else {
        _blossom(canvas, unit * 0.07, fade);
      }
      canvas.restore();
    }
  }

  void _leaf(Canvas canvas, double len, int i, double fade) {
    final green = Color.lerp(
        const Color(0xFF6DBE57), const Color(0xFF2F7D32), (i % 3) / 2)!;
    final path = Path()
      ..moveTo(-len, 0)
      ..quadraticBezierTo(0, -len * 0.7, len, 0)
      ..quadraticBezierTo(0, len * 0.7, -len, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = green.withOpacity(0.95 * fade));
    canvas.drawLine(
        Offset(-len, 0),
        Offset(len * 0.8, 0),
        Paint()
          ..color = const Color(0xFF1F5A24).withOpacity(0.6 * fade)
          ..strokeWidth = len * 0.1);
  }

  void _blossom(Canvas canvas, double r, double fade) {
    final petal = Paint()
      ..color = const Color(0xFFFFE3EC).withOpacity(0.95 * fade);
    for (var k = 0; k < 5; k++) {
      final a = k * 2 * math.pi / 5;
      canvas.drawCircle(
          Offset(math.cos(a) * r, math.sin(a) * r), r * 0.7, petal);
    }
    canvas.drawCircle(Offset.zero, r * 0.5,
        Paint()..color = const Color(0xFFF2C14E).withOpacity(fade));
  }

  @override
  bool shouldRepaint(LeavesPainter oldDelegate) => oldDelegate.t != t;
}
