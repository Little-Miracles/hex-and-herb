import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import '../../data/play_clear_config.dart';
import '../../theme.dart';
import '../finale/draw_kit.dart';

/// The one repeating clock of a screen. Every [PulseGlow] of the screen
/// listens to it, so the glows breathe together and cost one controller.
/// The caller owns it and disposes it.
AnimationController makePulseClock(
  TickerProvider vsync, {
  PlayClearConfig config = const PlayClearConfig(),
}) {
  return AnimationController(
    vsync: vsync,
    duration: Duration(milliseconds: config.pulsePeriodMs),
  )..repeat();
}

/// A soft additive glow behind a thing the player can use now. While
/// [active] is false (and the fade-out is over) it builds nothing, so a thing
/// that cannot be used has no pulse at all. It fades in and out within the
/// configured fade time and never takes taps.
///
/// Place it in a [Stack] under the thing it marks; [size] is the box of that
/// thing.
class PulseGlow extends StatefulWidget {
  const PulseGlow({
    super.key,
    required this.clock,
    required this.active,
    required this.size,
    this.color = HexColors.goldenGlow,
    this.config = const PlayClearConfig(),
    this.painterBuilder,
  });

  /// The shared clock from [makePulseClock].
  final Animation<double> clock;
  final bool active;
  final Size size;
  final Color color;
  final PlayClearConfig config;

  /// A glow with its own look (fade and pulse are 0..1); the default is
  /// [PulseGlowPainter] in [color].
  final CustomPainter Function(double fade, double pulse)? painterBuilder;

  @override
  State<PulseGlow> createState() => _PulseGlowState();
}

class _PulseGlowState extends State<PulseGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.config.pulseFadeMs),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _fade.forward();
  }

  @override
  void didUpdateWidget(PulseGlow old) {
    super.didUpdateWidget(old);
    if (widget.active != old.active) {
      widget.active ? _fade.forward() : _fade.reverse();
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([_fade, widget.clock]),
        builder: (context, _) {
          if (!widget.active && _fade.value == 0) {
            return SizedBox.fromSize(size: widget.size);
          }
          final pulse = 0.5 + 0.5 * math.sin(widget.clock.value * 2 * math.pi);
          final custom = widget.painterBuilder;
          return CustomPaint(
            size: widget.size,
            painter: custom != null
                ? custom(_fade.value, pulse)
                : PulseGlowPainter(
                    fade: _fade.value, pulse: pulse, color: widget.color),
          );
        },
      ),
    );
  }
}

/// Paints one frame of the glow. [fade] is 0..1 (in and out), [pulse] is the
/// breathing 0..1.
class PulseGlowPainter extends CustomPainter {
  const PulseGlowPainter({
    required this.fade,
    required this.pulse,
    required this.color,
  });
  final double fade, pulse;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (fade <= 0) return;
    final radius = size.longestSide * (0.7 + 0.15 * pulse);
    final strength = fade * (0.55 + 0.45 * pulse);
    // softGlow fades to fully transparent at its edge.
    softGlow(canvas, size.center(Offset.zero), radius,
        color.withOpacity(strength.clamp(0.0, 1.0)));
  }

  @override
  bool shouldRepaint(PulseGlowPainter oldDelegate) =>
      oldDelegate.fade != fade ||
      oldDelegate.pulse != pulse ||
      oldDelegate.color != color;
}
