import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/frame_cache.dart';
import '../theme.dart';

/// The ghost flies across the screen from one edge to the opposite edge,
/// using the intro `ghost_fly` frames ([kGhostFrames]). When it has fully
/// left the screen, [onGone] is called once and the widget draws nothing.
class GhostCross extends StatefulWidget {
  const GhostCross({
    super.key,
    required this.seconds,
    required this.fps,
    required this.height,
    required this.y,
    required this.onGone,
    this.fromLeft = true,
  });

  /// Flight time in seconds.
  final double seconds;

  /// Frame rate of the `ghost_fly` frames (whole number).
  final int fps;

  /// Ghost height as a fraction of the screen height.
  final double height;

  /// Vertical centre as a fraction of the screen height.
  final double y;

  /// True: flies left to right. False: right to left (picture is mirrored).
  final bool fromLeft;

  final VoidCallback onGone;

  @override
  State<GhostCross> createState() => _GhostCrossState();
}

class _GhostCrossState extends State<GhostCross>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flight;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _flight = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (widget.seconds * 1000).round()),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_gone) {
          _gone = true;
          if (mounted) {
            setState(() {});
            widget.onGone();
          }
        }
      });
    _flight.forward();
  }

  @override
  void dispose() {
    _flight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_gone) return const SizedBox.shrink();
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, c) {
        final h = widget.height * c.maxHeight;
        return AnimatedBuilder(
          animation: _flight,
          builder: (context, _) {
            final t = _flight.value;
            // From fully off one edge to fully off the other.
            final span = c.maxWidth + h * 1.8;
            final run = widget.fromLeft ? t : 1 - t;
            final cx = -h * 0.9 + run * span;
            final cy = widget.y * c.maxHeight +
                math.sin(t * math.pi * 4) * h * 0.08;
            final seconds = widget.seconds * t;
            final frame = (seconds * widget.fps).floor() % kGhostFrames.length;
            return Stack(children: [
              Positioned(
                left: cx - h * 0.9,
                top: cy - h * 0.9,
                width: h * 1.8,
                height: h * 1.8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [
                      HexColors.ghostGlow.withOpacity(0.28),
                      HexColors.ghostGlow.withOpacity(0),
                    ]),
                  ),
                ),
              ),
              Positioned(
                left: cx - h / 2,
                top: cy - h / 2,
                width: h,
                height: h,
                child: Transform(
                  alignment: Alignment.center,
                  // Mirror only (keeps proportions) when flying right to left.
                  transform: Matrix4.diagonal3Values(
                      widget.fromLeft ? 1 : -1, 1, 1),
                  child: Image.asset(
                    kGhostFrames[frame],
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ]);
          },
        );
      }),
    );
  }
}
