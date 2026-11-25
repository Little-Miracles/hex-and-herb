import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as m show Text;

import '../theme.dart';
import 'story_bubble.dart' show bubbleTextStyle;
import 'tr_text.dart';

/// What the arch shows besides its normal light.
enum GateLook {
  /// Shimmering light of the gate colour.
  normal,

  /// Thin jagged lines of light spread over the arch (a wrong gate).
  cracked,

  /// The light is gone (after the crack).
  dark,
}

/// The arch path: a rectangle with a half circle on top, filling [size].
Path gateArchPath(Size size) {
  final r = size.width / 2;
  return Path()
    ..moveTo(0, size.height)
    ..lineTo(0, r)
    ..arcTo(Rect.fromLTWH(0, 0, size.width, size.width), math.pi, math.pi, false)
    ..lineTo(size.width, size.height)
    ..close();
}

/// One arched portal window: glowing frame, shimmering and wavering light,
/// the percent counter inside. The parent gives it its size (never stretched:
/// the parent keeps the aspect from the config).
///
/// Everything is data: [color] from the config, [brightness] from
/// `gateBrightness`, [percent] from `RoundLogic`. [clock] is one shared
/// looping 0..1 animation; [phase] gives each gate its own shimmer.
class GateWindow extends StatelessWidget {
  const GateWindow({
    super.key,
    required this.color,
    required this.clock,
    this.phase = 0,
    this.brightness = 1,
    this.percent,
    this.opacity = 1,
    this.look = GateLook.normal,
    this.crack = 0,
    this.hinted = false,
  });

  /// The Star gate after a few misses: a slow, soft outline marks it.
  final bool hinted;

  final Color color;
  final Animation<double> clock;
  final double phase;

  /// 0..1 strength of the inner light.
  final double brightness;

  /// The hold counter; null hides it.
  final int? percent;

  /// Fade in / flicker out of the whole window.
  final double opacity;

  final GateLook look;

  /// 0..1: how far the crack lines have grown (while [look] is cracked).
  final double crack;

  @override
  Widget build(BuildContext context) {
    final o = opacity.clamp(0.0, 1.0);
    return IgnorePointer(
      child: RepaintBoundary(
        child: Opacity(
          opacity: o,
          child: LayoutBuilder(builder: (context, c) {
            return Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                CustomPaint(
                  painter: _GatePainter(
                    color: color,
                    clock: clock,
                    phase: phase,
                    brightness: brightness,
                    look: look,
                    crack: crack,
                    hinted: hinted,
                  ),
                ),
                if (percent != null && look != GateLook.dark)
                  Align(
                    alignment: const Alignment(0, 0.35),
                    child: m.Text(
                      '$percent%',
                      style: bubbleTextStyle().copyWith(
                        fontSize: c.maxWidth * 0.26,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        shadows: const [
                          Shadow(color: Colors.black87, blurRadius: 6),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

/// The word under a gate. [word] is English source text from the config; it
/// is translated on the fly.
class GateWord extends StatelessWidget {
  const GateWord({super.key, required this.word, required this.color});

  final String word;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // The word is as wide as its gate: its size is a fraction of that width.
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, c) => Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              word,
              textAlign: TextAlign.center,
              style: bubbleTextStyle().copyWith(
                fontSize: c.maxWidth * 0.15,
                color: Color.lerp(color, HexColors.silverBright, 0.7),
                shadows: [
                  Shadow(color: color.withOpacity(0.9), blurRadius: 10),
                  const Shadow(color: Colors.black87, blurRadius: 3),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GatePainter extends CustomPainter {
  _GatePainter({
    required this.color,
    required this.clock,
    required this.phase,
    required this.brightness,
    required this.look,
    required this.crack,
    this.hinted = false,
  }) : super(repaint: clock);

  final bool hinted;

  final Color color;
  final Animation<double> clock;
  final double phase;
  final double brightness;
  final GateLook look;
  final double crack;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = gateArchPath(size);
    final t = (clock.value + phase) * 2 * math.pi;
    final lit = look == GateLook.dark ? 0.0 : brightness.clamp(0.0, 1.0);
    final base = color;
    // The light wavers a little and a soft highlight slides up and down.
    final waver = 0.88 + 0.12 * math.sin(t * 3);
    final slide = 0.5 + 0.5 * math.sin(t);

    if (hinted && look == GateLook.normal) {
      // Slow breathing rim, three breaths per loop of the shared clock.
      final breath = 0.5 + 0.5 * math.sin(clock.value * 2 * math.pi * 3);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * (0.05 + 0.03 * breath)
          ..color = Colors.white.withOpacity(0.35 + 0.4 * breath)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.05),
      );
    }

    // Outer glow.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.18
        ..color = base.withOpacity(0.55 * lit * waver)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.12),
    );

    // Inside: dark glass, then the light.
    canvas.drawPath(path, Paint()..color = const Color(0xFF070B1C));
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(base, Colors.white, 0.35)!.withOpacity(0.95 * lit * waver),
            base.withOpacity(0.55 * lit * waver),
            base.withOpacity(0.25 * lit * waver),
          ],
        ).createShader(rect),
    );
    final bandY = size.height * (0.15 + 0.7 * slide);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment(0, (bandY / size.height) * 2 - 1),
          radius: 0.7,
          colors: [
            Colors.white.withOpacity(0.35 * lit),
            Colors.white.withOpacity(0),
          ],
        ).createShader(rect),
    );
    if (look == GateLook.cracked) _paintCrack(canvas, size);
    canvas.restore();

    // Frame: wide soft stroke and a thin bright one.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.06
        ..color = base.withOpacity(0.5 * math.max(lit, 0.25))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, size.width * 0.03),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, size.width * 0.02)
        ..color = Color.lerp(base, Colors.white, 0.5)!
            .withOpacity(0.9 * math.max(lit, 0.3)),
    );
  }

  /// A few thin jagged lines from the middle that grow with [crack].
  void _paintCrack(Canvas canvas, Size size) {
    final p = crack.clamp(0.0, 1.0);
    if (p <= 0) return;
    final c = Offset(size.width / 2, size.height * 0.55);
    final reach = size.height * 0.6 * p;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, size.width * 0.025)
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withOpacity(0.95);
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(4, size.width * 0.07)
      ..color = Colors.white.withOpacity(0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    // Fixed angles keep the crack the same on every frame.
    const angles = [-2.5, -1.7, -0.9, 0.1, 0.9, 1.9, 2.7];
    for (var i = 0; i < angles.length; i++) {
      final path = Path()..moveTo(c.dx, c.dy);
      var pos = c;
      const steps = 5;
      for (var s = 1; s <= steps; s++) {
        final wobble = (s.isOdd ? 1 : -1) * 0.35 * (1 + i % 3 * 0.3);
        final a = angles[i] + wobble;
        pos = pos + Offset(math.cos(a), math.sin(a)) * (reach / steps);
        path.lineTo(pos.dx, pos.dy);
      }
      canvas.drawPath(path, glow);
      canvas.drawPath(path, line);
    }
  }

  @override
  bool shouldRepaint(_GatePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.clock != clock ||
      oldDelegate.phase != phase ||
      oldDelegate.brightness != brightness ||
      oldDelegate.look != look ||
      oldDelegate.crack != crack ||
      oldDelegate.hinted != hinted;
}
