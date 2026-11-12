import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The skeleton pops up at a screen edge, points at the mistake and grins,
/// then slides away again. [fromLeft] picks the edge; the picture points
/// right, so it is mirrored on the right edge. Takes no taps.
class SkeletonPop extends StatefulWidget {
  const SkeletonPop({
    super.key,
    required this.image,
    required this.heightFraction,
    required this.duration,
    required this.fromLeft,
    required this.onDone,
  });

  final String image;

  /// Height as a fraction of the screen height.
  final double heightFraction;
  final Duration duration;
  final bool fromLeft;
  final VoidCallback onDone;

  @override
  State<SkeletonPop> createState() => _SkeletonPopState();
}

class _SkeletonPopState extends State<SkeletonPop>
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
      child: LayoutBuilder(builder: (context, box) {
        final h = box.maxHeight * widget.heightFraction;
        final w = h * 400 / 615;
        return AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            // In during the first fifth, out during the last fifth.
            final out = t < .2
                ? Curves.easeOutBack.transform(t / .2)
                : (t > .8 ? 1 - Curves.easeIn.transform((t - .8) / .2) : 1.0);
            final shown = w * .85 * out;
            final wobble = math.sin(t * math.pi * 6) * .03;
            return Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(
                left: widget.fromLeft ? -w + shown : null,
                right: widget.fromLeft ? null : -w + shown,
                bottom: box.maxHeight * .04,
                width: w,
                height: h,
                child: Transform.rotate(
                  angle: wobble,
                  child: Transform.flip(
                    flipX: !widget.fromLeft,
                    child: Image.asset(widget.image,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) =>
                            const SizedBox.shrink()),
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
