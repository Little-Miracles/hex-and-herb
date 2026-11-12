import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../data/yaga_kitchen_config.dart';
import '../game/hut_hit.dart';
import '../theme.dart';
import 'fly_to_book.dart';
import 'hanging_bundle.dart';
import 'tr_text.dart';

/// One tap on a hanging bundle that is being shown: glow and name for every
/// tap, then the bundle comes off (right) or sways with falling dust (wrong).
@immutable
class HerbMotion {
  const HerbMotion(this.serial, this.spot, this.correct);
  final int serial;
  final HerbSpot spot;
  final bool correct;
}

/// A piece of the hut picture: the part inside [rect] (picture pixels), drawn
/// from the same image, at the size it has on screen. Not a new picture.
class PictureClip extends StatelessWidget {
  const PictureClip({
    super.key,
    required this.map,
    required this.rect,
    required this.asset,
  });

  final PictureMap map;
  final Rect rect;
  final String asset;

  @override
  Widget build(BuildContext context) {
    final s = map.scale;
    final pic = Size(map.picture.width * s, map.picture.height * s);
    final box = map.rectToScreen(rect);
    return SizedBox(
      width: box.width,
      height: box.height,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: pic.width,
          maxWidth: pic.width,
          minHeight: pic.height,
          maxHeight: pic.height,
          child: Transform.translate(
            offset: Offset(-rect.left * s, -rect.top * s),
            child: Image.asset(asset,
                width: pic.width, height: pic.height, fit: BoxFit.fill),
          ),
        ),
      ),
    );
  }
}

/// The bundle itself: the part of the picture inside its rectangle, or the
/// code-drawn bundle where the picture has none.
Widget bundleBody(PictureMap map, HerbSpot spot, String asset, Size size) {
  if (spot.drawn != null) {
    return SizedBox(
        width: size.width,
        height: size.height,
        child: HangingBundle(kind: spot.drawn!));
  }
  return PictureClip(map: map, rect: spot.rect, asset: asset);
}

/// Dark gaps on the strings where bundles were taken (or sway just now).
class HerbGaps extends StatelessWidget {
  const HerbGaps({super.key, required this.map, required this.rects});

  final PictureMap map;

  /// Picture pixels.
  final List<Rect> rects;

  @override
  Widget build(BuildContext context) {
    if (rects.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _GapPainter([for (final r in rects) map.rectToScreen(r)]),
      ),
    );
  }
}

class _GapPainter extends CustomPainter {
  _GapPainter(this.rects);
  final List<Rect> rects;

  @override
  void paint(Canvas canvas, Size size) {
    final dark = Paint()
      ..color = const Color(0xF20B0907)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    final string = Paint()
      ..color = const Color(0xFF6B5A3A)
      ..strokeWidth = 1.2;
    for (final r in rects) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTRB(r.left, r.top + 10, r.right, r.bottom).inflate(3),
              const Radius.circular(6)),
          dark);
      // The string is still there.
      canvas.drawLine(Offset(r.center.dx, r.top - 2),
          Offset(r.center.dx, r.top + 12), string);
    }
  }

  @override
  bool shouldRepaint(_GapPainter old) {
    if (old.rects.length != rects.length) return true;
    for (var i = 0; i < rects.length; i++) {
      if (old.rects[i] != rects[i]) return true;
    }
    return false;
  }
}

/// The soft glow, the name under the bundle, and the sway or the flight.
class HerbMotionView extends StatefulWidget {
  const HerbMotionView({
    super.key,
    required this.motion,
    required this.map,
    required this.asset,
    required this.bookTarget,
    required this.timings,
    required this.onDone,
  });

  final HerbMotion motion;
  final PictureMap map;
  final String asset;

  /// Where the book button is, in the same coordinates as the map's screen.
  final Offset bookTarget;
  final KitchenTimings timings;
  final VoidCallback onDone;

  @override
  State<HerbMotionView> createState() => _HerbMotionViewState();
}

class _HerbMotionViewState extends State<HerbMotionView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: widget.timings.d('nameMs'))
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
    final map = widget.map;
    final rect = map.rectToScreen(widget.motion.spot.rect);
    final tm = widget.timings;
    final nameMs = tm.ms('nameMs').toDouble();
    final glowEnd = (tm.ms('glowMs') / nameMs).clamp(0.05, 1.0);
    final swayEnd = (tm.ms('swayMs') / nameMs).clamp(0.05, 1.0);

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final glow = t < glowEnd ? math.sin(t / glowEnd * math.pi) : 0.0;
          final nameOpacity = t < 0.12
              ? t / 0.12
              : (t > 0.8 ? ((1 - t) / 0.2).clamp(0.0, 1.0) : 1.0);
          final k = (t / swayEnd).clamp(0.0, 1.0);
          // Damped swing from the string, a few times.
          final angle = 0.22 * math.exp(-3.2 * k) * math.sin(k * 3.5 * 2 * math.pi);
          return Stack(fit: StackFit.expand, children: [
            Positioned.fill(
              child: CustomPaint(painter: _GlowPainter(rect, glow)),
            ),
            if (!widget.motion.correct) ...[
              Positioned(
                left: rect.left,
                top: rect.top,
                child: Transform.rotate(
                  angle: angle,
                  alignment: Alignment.topCenter,
                  child: bundleBody(map, widget.motion.spot, widget.asset, rect.size),
                ),
              ),
              Positioned.fill(
                child: CustomPaint(painter: _DustPainter(rect, k)),
              ),
            ],
            Positioned(
              left: rect.center.dx - 110,
              top: rect.bottom + 6,
              width: 220,
              child: Opacity(
                opacity: nameOpacity,
                child: Center(child: _NameChip(widget.motion.spot.name)),
              ),
            ),
            if (widget.motion.correct)
              FlyToBook(
                from: rect.center,
                to: widget.bookTarget,
                size: rect.size,
                swing: true,
                duration: tm.d('flyMs'),
                onDone: () {},
                child: bundleBody(map, widget.motion.spot, widget.asset, rect.size),
              ),
          ]);
        },
      ),
    );
  }
}

class _NameChip extends StatelessWidget {
  const _NameChip(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xCC1A120A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x88FFC94D)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          name,
          style: HexColors.inkText(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: const Color(0xFFEDEFF5)),
        ),
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.rect, this.glow);
  final Rect rect;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    if (glow <= 0) return;
    final r = math.max(rect.width, rect.height) * 0.9;
    canvas.drawCircle(
        rect.center,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            Color.fromRGBO(255, 214, 120, 0.55 * glow),
            const Color(0x00FFD678),
          ]).createShader(Rect.fromCircle(center: rect.center, radius: r)));
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.glow != glow || old.rect != rect;
}

/// A dozen specks of dust falling from a swaying bundle.
class _DustPainter extends CustomPainter {
  _DustPainter(this.rect, this.k);
  final Rect rect;
  final double k;

  @override
  void paint(Canvas canvas, Size size) {
    if (k <= 0 || k >= 1) return;
    final rnd = math.Random(4);
    final paint = Paint();
    for (var i = 0; i < 12; i++) {
      final x = rect.left + rnd.nextDouble() * rect.width;
      final delay = rnd.nextDouble() * 0.4;
      final p = ((k - delay) / 0.6).clamp(0.0, 1.0);
      if (p <= 0) continue;
      final y = rect.top + rect.height * 0.3 + p * rect.height * (0.8 + rnd.nextDouble());
      paint.color =
          const Color(0xFFD8C8A0).withOpacity(0.7 * (1 - p));
      canvas.drawCircle(Offset(x + math.sin(p * 6 + i) * 3, y), 1.2 + rnd.nextDouble() * 1.2, paint);
    }
  }

  @override
  bool shouldRepaint(_DustPainter old) => old.k != k || old.rect != rect;
}
