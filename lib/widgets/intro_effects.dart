import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/frame_cache.dart';
import '../theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Ghost flight
// ─────────────────────────────────────────────────────────────────────────────

/// Where the ghost vanishes (fractions of the screen); the same point the
/// footprints walk toward.
const Offset kVanishPoint = Offset(0.50, 0.42);

/// The ghost flies in large, makes a small loop, then flies away into
/// [kVanishPoint], getting smaller (uniform scale + move). [t] is 0..1.
/// Frames cycle at [fps] over a duration of [totalSeconds].
class GhostFlight extends StatelessWidget {
  const GhostFlight({
    super.key,
    required this.t,
    this.totalSeconds = 2.2,
    this.fps = 14,
  });

  final double t;
  final double totalSeconds;
  final double fps;

  /// Pure path function so the motion is easy to reason about.
  /// Returns (centre as screen fractions, height as a fraction of screen height).
  static (Offset, double) pose(double t) {
    const startC = Offset(0.50, 0.95);
    const loopC = Offset(0.50, 0.58);
    const bigH = 0.55;
    if (t < 0.30) {
      final k = Curves.easeOut.transform(t / 0.30);
      return (Offset.lerp(startC, loopC, k)!, bigH);
    }
    if (t < 0.60) {
      // Small loop: one full circle around loopC, ghost slightly smaller.
      final k = (t - 0.30) / 0.30;
      final a = -math.pi / 2 + k * math.pi * 2;
      const r = 0.07;
      return (
        Offset(loopC.dx + math.cos(a) * r * 0.6,
            loopC.dy + 0.07 + math.sin(a) * r),
        bigH * 0.9,
      );
    }
    final k = Curves.easeIn.transform((t - 0.60) / 0.40);
    final from = Offset(loopC.dx, loopC.dy + 0.0);
    return (Offset.lerp(from, kVanishPoint, k)!, bigH * 0.9 * (1 - k) + 0.02);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final (centre, hFrac) = pose(t);
      final h = hFrac * c.maxHeight;
      final frame = (t * totalSeconds * fps).floor() % kGhostFrames.length;
      final fade = t > 0.92 ? ((1 - t) / 0.08).clamp(0.0, 1.0) : 1.0;
      return Stack(children: [
        Positioned(
          left: centre.dx * c.maxWidth - h * 0.9,
          top: centre.dy * c.maxHeight - h * 0.9,
          width: h * 1.8,
          height: h * 1.8,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [
                HexColors.ghostGlow.withOpacity(0.28 * fade),
                HexColors.ghostGlow.withOpacity(0),
              ]),
            ),
          ),
        ),
        Positioned(
          left: centre.dx * c.maxWidth - h / 2,
          top: centre.dy * c.maxHeight - h / 2,
          width: h,
          height: h,
          child: Opacity(
            opacity: fade,
            child: Image.asset(
              kGhostFrames[frame],
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ),
      ]);
    });
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Drop and ripples
// ─────────────────────────────────────────────────────────────────────────────

/// A glowing drop falls where the ghost vanished and rings spread from there;
/// with each ring the darkness clears (a growing circular reveal of [child])
/// until the picture fills the screen. [t] is 0..1 over ~3 s.
class DropRipples extends StatelessWidget {
  const DropRipples({
    super.key,
    required this.t,
    required this.child,
    this.centre = kVanishPoint,
  });

  final double t;
  final Widget child;

  /// Where the drop lands and the rings start (fractions of the screen).
  final Offset centre;

  static const int rings = 4;
  static const double dropEnd = 0.18;

  /// Ring [k] starts after the drop lands and grows to [k+1]/rings of the
  /// full radius; the last ring covers the whole screen.
  static double ringProgress(int k, double t) {
    final start = dropEnd + k * 0.17;
    return Curves.easeOut.transform(((t - start) / 0.38).clamp(0.0, 1.0));
  }

  static double revealFraction(double t) {
    var r = 0.0;
    for (var k = 0; k < rings; k++) {
      r = math.max(r, ringProgress(k, t) * (k + 1) / rings);
    }
    return r;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      final centre =
          Offset(this.centre.dx * size.width, this.centre.dy * size.height);
      final maxR =
          math.sqrt(size.width * size.width + size.height * size.height);
      final r = revealFraction(t) * maxR;
      return Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Colors.black),
        if (r > 0) ClipPath(clipper: _CircleClipper(centre, r), child: child),
        IgnorePointer(
          child: CustomPaint(
            painter: RipplePainter(
                t: t, centre: centre, maxR: maxR, height: size.height),
          ),
        ),
      ]);
    });
  }
}

class _CircleClipper extends CustomClipper<Path> {
  const _CircleClipper(this.centre, this.radius);
  final Offset centre;
  final double radius;

  @override
  Path getClip(Size size) =>
      Path()..addOval(Rect.fromCircle(center: centre, radius: radius));

  @override
  bool shouldReclip(_CircleClipper old) =>
      old.centre != centre || old.radius != radius;
}

/// The falling drop and the spreading rings of [DropRipples]. [scale]
/// shrinks the drop and the line widths with a small local drop (1.0 is the
/// full-screen look).
class RipplePainter extends CustomPainter {
  const RipplePainter({
    required this.t,
    required this.centre,
    required this.maxR,
    required this.height,
    this.scale = 1.0,
  });

  final double t;
  final Offset centre;
  final double maxR;
  final double height;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    // The drop falls from above to the centre.
    if (t < DropRipples.dropEnd) {
      final k = Curves.easeIn.transform(t / DropRipples.dropEnd);
      final pos = Offset(centre.dx, centre.dy - height * 0.35 * (1 - k));
      canvas.drawCircle(
        pos,
        14 * scale,
        Paint()
          ..color = HexColors.ghostGlow.withOpacity(0.6)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10 * scale),
      );
      canvas.drawOval(
        Rect.fromCenter(center: pos, width: 9 * scale, height: 14 * scale),
        Paint()..color = Colors.white,
      );
    }
    for (var k = 0; k < DropRipples.rings; k++) {
      final p = DropRipples.ringProgress(k, t);
      if (p <= 0 || p >= 1) continue;
      final radius = p * maxR * (k + 1) / DropRipples.rings;
      final alpha = (1 - p) * 0.9;
      final oval = Rect.fromCenter(
        center: centre,
        width: radius * 2,
        height: radius * 2 * 0.8,
      );
      canvas.drawOval(
        oval,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10 * scale
          ..color = HexColors.ghostGlow.withOpacity(alpha * 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * scale),
      );
      canvas.drawOval(
        oval,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * scale
          ..color = Colors.white.withOpacity(alpha),
      );
    }
  }

  @override
  bool shouldRepaint(RipplePainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.centre != centre ||
      oldDelegate.scale != scale;
}

// ─────────────────────────────────────────────────────────────────────────────
// Veil fold (accordion)
// ─────────────────────────────────────────────────────────────────────────────

/// The scene folds like an accordion: vertical strips of [from] slide, pleat
/// and shimmer, and [to] shows through them. [t] is 0..1 over ~2.5 s.
class VeilFold extends StatelessWidget {
  const VeilFold({
    super.key,
    required this.t,
    required this.from,
    required this.to,
    this.strips = 12,
  });

  final double t;
  final String from;
  final String to;
  final int strips;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      final side = math.max(w, h);
      final sw = w / strips;
      final wave = math.sin(t * math.pi); // 0 → 1 → 0
      // The crossfade happens in the middle of the fold.
      final mix =
          Curves.easeInOut.transform(((t - 0.35) / 0.35).clamp(0.0, 1.0));

      Widget strip(String path, int i) => ClipRect(
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: side,
              maxWidth: side,
              minHeight: side,
              maxHeight: side,
              child: Transform.translate(
                offset: Offset(-(i * sw) + (w - side) / 2, (h - side) / 2),
                child: Image.asset(path,
                    width: side,
                    height: side,
                    fit: BoxFit.cover,
                    gaplessPlayback: true),
              ),
            ),
          );

      return Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Colors.black),
        for (var i = 0; i < strips; i++)
          Positioned(
            left: i * sw,
            width: sw + 0.5,
            top: 0,
            height: h,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..translate(0.0, (i.isEven ? 1 : -1) * wave * h * 0.07)
                ..scale(1.0 - 0.35 * wave * (i.isEven ? 1.0 : 0.6), 1.0),
              child: Stack(fit: StackFit.expand, children: [
                strip(from, i),
                Opacity(opacity: mix, child: strip(to, i)),
                // Shimmer: a pale veil flickering strip by strip.
                IgnorePointer(
                  child: ColoredBox(
                    color: Colors.white.withOpacity(
                      0.38 *
                          wave *
                          math.pow(math.sin(t * 9 + i * 0.7), 2).toDouble(),
                    ),
                  ),
                ),
              ]),
            ),
          ),
      ]);
    });
  }
}
