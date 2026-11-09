import 'package:flutter/material.dart';

/// A small smoke ring that rises from [origin] (a point of the parent stack),
/// grows, fades and calls [onDone]. Drawn in code; ignores pointers.
///
/// Must be a child of a [Stack].
class SmokeRing extends StatefulWidget {
  const SmokeRing({
    super.key,
    required this.origin,
    required this.size,
    required this.onDone,
  });

  final Offset origin;

  /// Final diameter of the biggest ring.
  final double size;
  final VoidCallback onDone;

  @override
  State<SmokeRing> createState() => _SmokeRingState();
}

class _SmokeRingState extends State<SmokeRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) widget.onDone();
      });
    _c.forward();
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
            painter: _SmokeRingPainter(_c.value, widget.origin, widget.size),
          ),
        ),
      ),
    );
  }
}

class _SmokeRingPainter extends CustomPainter {
  _SmokeRingPainter(this.t, this.origin, this.diameter);

  final double t;
  final Offset origin;
  final double diameter;

  @override
  void paint(Canvas canvas, Size size) {
    // Up to four rings, each a little later than the one before.
    for (var i = 0; i < 4; i++) {
      final local = ((t - i * 0.12) / 0.7).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final rise = 40.0 * local + i * 4.0;
      final w = diameter * (0.3 + 0.7 * local) * (1 - i * 0.12);
      final rect = Rect.fromCenter(
        center: origin.translate(0, -rise),
        width: w,
        height: w * 0.45,
      );
      canvas.drawOval(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0 * (1 - local) + 1.0
          ..color = const Color(0xFFD9D4E6).withOpacity(0.55 * (1 - local)),
      );
    }
  }

  @override
  bool shouldRepaint(_SmokeRingPainter old) => old.t != t;
}
