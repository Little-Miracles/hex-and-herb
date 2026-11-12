import 'package:flutter/material.dart';

import 'cover_frames.dart';
import 'spell_prompt.dart' show FirstTapGuard;

/// The warm glow that pulses on a door. [pulse] runs 0..1 and back; the same
/// glow blinks on the hut door (road to Baba Yaga) and on the castle door
/// (road to the Wizard).
class DoorGlow extends StatelessWidget {
  const DoorGlow({super.key, required this.pulse});

  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulse,
      builder: (_, __) {
        final v = Curves.easeInOut.transform(pulse.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                const Color(0xFFFFD27A).withOpacity(0.25 + 0.45 * v),
                const Color(0xFFFFD27A).withOpacity(0.0),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A tappable blinking door placed on a picture point (same cover transform
/// as the backdrop). The tap target is at least 44x44. Fires [onTap] once.
class BlinkingDoor extends StatefulWidget {
  const BlinkingDoor({
    super.key,
    required this.x,
    required this.y,
    required this.size,
    required this.pulseSec,
    required this.onTap,
  });

  /// Picture fractions (0..1).
  final double x;
  final double y;

  /// Glow diameter as a fraction of the picture side.
  final double size;

  /// One full blink (on and off).
  final double pulseSec;
  final VoidCallback onTap;

  @override
  State<BlinkingDoor> createState() => _BlinkingDoorState();
}

class _BlinkingDoorState extends State<BlinkingDoor>
    with SingleTickerProviderStateMixin {
  final FirstTapGuard _guard = FirstTapGuard();
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    final ms = (widget.pulseSec * 1000).round();
    _pulse = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (ms ~/ 2).clamp(100, 100000)),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final mapper = CoverMapper(Size(box.maxWidth, box.maxHeight));
      final centre = mapper.toScreen(widget.x, widget.y);
      final glow = widget.size * mapper.side;
      final target = glow < 44 ? 44.0 : glow;
      return Stack(children: [
        Positioned(
          left: centre.dx - target / 2,
          top: centre.dy - target / 2,
          width: target,
          height: target,
          child: Semantics(
            button: true,
            child: GestureDetector(
              key: const ValueKey('castle_door'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_guard.tryFire()) widget.onTap();
              },
              child: DoorGlow(pulse: _pulse),
            ),
          ),
        ),
      ]);
    });
  }
}
