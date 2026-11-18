import 'package:flutter/material.dart';

/// The way into Baba Yaga's hut (18 Nov): warm light bursts out of the
/// opening door at [center] and grows until it fills the screen. Starts when
/// [on] becomes true and runs for [duration]. Never takes taps.
class DoorBurst extends StatelessWidget {
  const DoorBurst({
    super.key,
    required this.on,
    required this.center,
    required this.duration,
  });

  final bool on;
  final Offset center;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (!on) return const SizedBox.shrink();
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: duration,
        curve: Curves.easeIn,
        builder: (_, t, __) => CustomPaint(
          size: Size.infinite,
          painter: _BurstPainter(t, center),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.center);
  final double t;
  final Offset center;

  @override
  void paint(Canvas canvas, Size size) {
    final far = size.longestSide * 1.6;
    final r = 12 + far * t;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF6DE).withOpacity(0.95),
            const Color(0xFFFFC96B).withOpacity(0.85),
            const Color(0xFFE08A2E).withOpacity(0.35 * (1 - t) + 0.2),
            const Color(0x00E08A2E),
          ],
          stops: const [0, 0.35, 0.7, 1],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
    // Little sparks fly out of the door.
    final spark = Paint()..color = const Color(0xFFFFE7A8).withOpacity(1 - t);
    for (var i = 0; i < 14; i++) {
      final a = i * 0.449 * 3.14159;
      final d = r * (0.6 + 0.4 * ((i * 37) % 10) / 10);
      canvas.drawCircle(center + Offset.fromDirection(a, d), 2.5, spark);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t || old.center != center;
}
