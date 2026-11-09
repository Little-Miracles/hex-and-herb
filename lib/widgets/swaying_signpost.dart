import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Wraps the code-drawn [Signpost] (passed as [child]) with a gentle sway
/// around the post foot, a soft glow pulse and a small lift when tapped.
/// It adds no arrows and no text.
class SwayingSignpost extends StatefulWidget {
  const SwayingSignpost({
    super.key,
    required this.child,
    this.swaying = true,
    this.lifted = false,
    this.maxDegrees = 1.2,
    this.liftPixels = 8,
  });

  final Widget child;

  /// Sway and glow run only while true (the choice is open).
  final bool swaying;

  /// True after the sign was tapped: it rises by [liftPixels].
  final bool lifted;

  final double maxDegrees;
  final double liftPixels;

  @override
  State<SwayingSignpost> createState() => _SwayingSignpostState();
}

class _SwayingSignpostState extends State<SwayingSignpost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    if (widget.swaying) _clock.repeat();
  }

  @override
  void didUpdateWidget(SwayingSignpost old) {
    super.didUpdateWidget(old);
    if (widget.swaying && !_clock.isAnimating) {
      _clock.repeat();
    } else if (!widget.swaying && _clock.isAnimating) {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: widget.lifted ? widget.liftPixels : 0),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (context, lift, child) =>
          Transform.translate(offset: Offset(0, -lift), child: child),
      child: AnimatedBuilder(
        animation: _clock,
        child: widget.child,
        builder: (context, child) {
          final t = widget.swaying ? _clock.value * 2 * math.pi : 0.0;
          final angle = math.sin(t) * widget.maxDegrees * math.pi / 180;
          final glow = widget.swaying ? 0.5 + 0.5 * math.sin(t + 1.3) : 0.0;
          return Transform.rotate(
            angle: angle,
            alignment: Alignment.bottomCenter, // the post foot
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 0.18 + 0.22 * glow,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.all(Radius.circular(24)),
                          boxShadow: [
                            BoxShadow(
                              color: HexColors.goldenGlow,
                              blurRadius: 26,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                child!,
              ],
            ),
          );
        },
      ),
    );
  }
}
