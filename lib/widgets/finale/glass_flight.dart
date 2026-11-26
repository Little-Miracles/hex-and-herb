import 'dart:math' as math;

import 'package:flutter/material.dart';

/// One filled glass flying to its owner (26 Nov): a soft arc, ease in and
/// out, slowly enough to follow with the eye. It shrinks a little on the
/// way, and on arrival it shrinks a bit more and dissolves. Takes no taps.
///
/// Sizes and positions are the caller's (fractions of the screen), so it is
/// rubber. It runs on one controller: a pause stops it, a tap does not skip
/// it. Must be a child of a [Stack].
class GlassFlight extends StatefulWidget {
  const GlassFlight({
    super.key,
    required this.asset,
    required this.from,
    required this.to,
    required this.size,
    required this.endScale,
    required this.onArrive,
    required this.onDone,
    this.flight = const Duration(milliseconds: 1400),
    this.dissolve = const Duration(milliseconds: 400),
  });

  /// The goblet picture (the full one).
  final String asset;

  /// Where the glass starts and where it ends: the centre of the picture, in
  /// the parent's coordinates.
  final Offset from, to;

  /// The size of the glass at the start.
  final Size size;

  /// The size at the end, as a fraction of [size].
  final double endScale;

  /// The glass reached its owner (the dissolve begins).
  final VoidCallback onArrive;

  /// The glass is gone.
  final VoidCallback onDone;

  final Duration flight, dissolve;

  @override
  State<GlassFlight> createState() => _GlassFlightState();
}

class _GlassFlightState extends State<GlassFlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final double _split; // where the flight ends, of the whole run
  bool _arrived = false;

  @override
  void initState() {
    super.initState();
    final total = widget.flight + widget.dissolve;
    _split = widget.flight.inMicroseconds / total.inMicroseconds;
    _c = AnimationController(vsync: this, duration: total)
      ..addListener(() {
        if (!_arrived && _c.value >= _split) {
          _arrived = true;
          widget.onArrive();
        }
      })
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
          builder: (context, _) {
            final t = _c.value;
            final fly =
                Curves.easeInOut.transform((t / _split).clamp(0.0, 1.0));
            final melt = ((t - _split) / (1 - _split)).clamp(0.0, 1.0);
            // A soft arc: the glass rises on the way, like carried.
            final a = widget.from, b = widget.to;
            final mid = Offset.lerp(a, b, 0.5)! -
                Offset(0, (b - a).distance * 0.22 + widget.size.height * 0.15);
            final u = 1 - fly;
            final pos = a * (u * u) + mid * (2 * u * fly) + b * (fly * fly);
            // The end size is reached on arrival and a little less after it.
            final end = widget.endScale;
            final scale = 1 +
                (end - 1) * fly -
                end * 0.15 * Curves.easeIn.transform(melt);
            final tilt = 0.18 * math.sin(fly * math.pi);
            return Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: pos.dx - widget.size.width / 2,
                top: pos.dy - widget.size.height / 2,
                width: widget.size.width,
                height: widget.size.height,
                child: Opacity(
                  opacity: (1 - melt).clamp(0.0, 1.0),
                  child: Transform.rotate(
                    angle: tilt,
                    child: Transform.scale(
                      scale: scale.clamp(0.05, 2.0),
                      child: Image.asset(widget.asset,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) =>
                              const SizedBox.shrink()),
                    ),
                  ),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
