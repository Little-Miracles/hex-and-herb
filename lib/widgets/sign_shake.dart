import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A short sideways shake of a sign while [active] and [animation] runs 0 to 1.
/// The shake dies away by itself, so it ends where it began.
class SignShake extends StatelessWidget {
  const SignShake({
    super.key,
    required this.animation,
    required this.active,
    required this.child,
  });

  final Animation<double> animation;
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (_, c) {
        final t = active ? animation.value : 0.0;
        final dx = math.sin(t * math.pi * 8) * (1 - t) * 8;
        return Transform.translate(offset: Offset(dx, 0), child: c);
      },
    );
  }
}
