import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A thing that flies to the book button and shrinks into it: [child] of
/// [size] starts centred on [from] (screen coordinates of the Stack this sits
/// in), optionally lifts and swings once, then follows a soft curve to [to].
/// Takes no taps. Calls [onDone] when it lands.
class FlyToBook extends StatefulWidget {
  const FlyToBook({
    super.key,
    required this.from,
    required this.to,
    required this.size,
    required this.child,
    required this.onDone,
    this.duration = const Duration(milliseconds: 1000),
    this.swing = false,
  });

  final Offset from;
  final Offset to;
  final Size size;
  final Widget child;
  final VoidCallback onDone;
  final Duration duration;

  /// Lift and swing once before the flight (a bundle coming off its string).
  final bool swing;

  @override
  State<FlyToBook> createState() => _FlyToBookState();
}

class _FlyToBookState extends State<FlyToBook>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration)
        ..forward().whenComplete(() {
          if (mounted) widget.onDone();
        });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          // The first part lifts and swings (when asked), the rest flies.
          final liftEnd = widget.swing ? 0.3 : 0.0;
          final from = widget.from;
          var pos = from;
          var angle = 0.0;
          var scale = 1.0;
          if (t < liftEnd) {
            final k = t / liftEnd;
            pos = from + Offset(0, -widget.size.height * 0.25 * math.sin(k * math.pi / 2));
            angle = 0.35 * math.sin(k * math.pi * 2) * (1 - k * 0.3);
            scale = 1 + 0.1 * k;
          } else {
            final k = Curves.easeInOutCubic
                .transform(((t - liftEnd) / (1 - liftEnd)).clamp(0.0, 1.0));
            final start = from +
                Offset(0, widget.swing ? -widget.size.height * 0.25 : 0);
            // A curve that bows to the side, like a thrown thing.
            final mid = Offset.lerp(start, widget.to, 0.5)! +
                Offset(0, -(widget.to - start).distance * 0.12);
            final u = 1 - k;
            pos = start * (u * u) + mid * (2 * u * k) + widget.to * (k * k);
            scale = (1.1 - 0.85 * k).clamp(0.15, 1.1);
            angle = 0.3 * math.sin(k * math.pi);
          }
          final opacity = t > 0.9 ? (1 - (t - 0.9) / 0.1).clamp(0.0, 1.0) : 1.0;
          return Stack(children: [
            Positioned(
              left: pos.dx - widget.size.width / 2,
              top: pos.dy - widget.size.height / 2,
              width: widget.size.width,
              height: widget.size.height,
              child: Opacity(
                opacity: opacity,
                child: Transform.rotate(
                  angle: angle,
                  child: Transform.scale(scale: scale, child: widget.child),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
