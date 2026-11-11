import 'package:flutter/material.dart';

/// Full-screen colour overlay that fades to [opacity] over [duration].
///
/// Use black for the darkness fade and the wrong-pull flash, white for a
/// bright flash. Change [opacity] to start the fade. Never takes taps.
class RoadFlash extends StatelessWidget {
  const RoadFlash({
    super.key,
    required this.opacity,
    required this.duration,
    this.color = Colors.black,
    this.curve = Curves.easeInOut,
    this.onEnd,
  });

  /// 0 = clear, 1 = fully covered.
  final double opacity;
  final Duration duration;
  final Color color;
  final Curve curve;

  /// Called when a fade has finished.
  final VoidCallback? onEnd;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: opacity.clamp(0.0, 1.0),
        duration: duration,
        curve: curve,
        onEnd: onEnd,
        child: SizedBox.expand(child: ColoredBox(color: color)),
      ),
    );
  }
}
