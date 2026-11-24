import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/finale_config.dart';
import '../finale/draw_kit.dart' show softGlow;
import '../finale/lab_geometry.dart';
import 'table_panel.dart';

/// The things of the laboratory, each lying at its own spot of the picture.
/// Must sit inside the panning scene stack: the spots use the same cover
/// transform as the backdrop, so they move with the picture.
///
/// A needed item that was found leaves its spot empty; a trap item that went
/// off is gone. Nothing glows: a glow would give the answer away. The only
/// help is the short [twinkleId] sparkle the screen asks for after a while.
class LabSpots extends StatelessWidget {
  const LabSpots({
    super.key,
    required this.lab,
    required this.screen,
    required this.imageAspect,
    required this.alignment,
    required this.found,
    required this.penalised,
    required this.onTap,
    this.twinkleId,
    this.twinkleSerial = 0,
  });

  final LabConfig lab;
  final Size screen;
  final double imageAspect;
  final Alignment alignment;
  final Set<String> found, penalised;

  /// Called with the item and its box in the coordinates of the scene.
  final void Function(LabItemDef item, Rect rect) onTap;
  final String? twinkleId;
  final int twinkleSerial;

  static Key spotKey(String id) => ValueKey('lab_spot_$id');
  static Key twinkleKey(String id) => ValueKey('lab_twinkle_$id');
  static const Key layerKey = Key('lab_spots');

  /// Where the pointer went down on each thing (kept across rebuilds).
  static final Map<String, Offset> _downs = {};

  /// The box of one item on screen: its spot, but never under [kMinHit].
  /// The box keeps the spot's bottom edge, so the thing stands on its shelf
  /// or the floor instead of hanging in the air (23 Nov).
  static Rect boxOf(LabItemDef item, Size screen, double imageAspect,
      Alignment alignment, Size picture) {
    final r =
        labRectOnScreen(screen, imageAspect, alignment, item.spot, picture);
    // A thing with its own picture fills its spot exactly (24 Nov): in a
    // bowl or a row a bigger box would cover its neighbours.
    if (item.image.isNotEmpty) return r;
    final side = math.max(kMinHit, math.min(r.width, r.height));
    return Rect.fromLTWH(r.center.dx - side / 2, r.bottom - side, side, side);
  }

  bool _gone(LabItemDef item) =>
      found.contains(item.id) || (item.trap && penalised.contains(item.id));

  @override
  Widget build(BuildContext context) {
    return Stack(key: layerKey, fit: StackFit.expand, children: [
      ..._props(''),
      for (final item in lab.items) ...[
        if (item.spot != Rect.zero && !_gone(item))
          _spot(item, boxOf(item, screen, imageAspect, alignment, lab.picture)),
        ..._props(item.id),
      ],
    ]);
  }

  /// The pictures drawn right after [after] (they take no taps).
  List<Widget> _props(String after) => [
        for (final p in lab.props)
          if (p.after == after && p.spot != Rect.zero)
            Positioned.fromRect(
              rect: labRectOnScreen(
                  screen, imageAspect, alignment, p.spot, lab.picture),
              child: IgnorePointer(
                child: Image.asset(p.image,
                    fit: BoxFit.fill,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            ),
      ];

  Widget _spot(LabItemDef item, Rect box) {
    return Positioned.fromRect(
      rect: box,
      // A click that moves a pixel or two (a trackpad in the browser) starts
      // the room's drag and the tap is lost (23 Nov). The raw pointer counts
      // as a tap when it stays within a small circle; the screen ignores the
      // second call if the tap recognizer fires too.
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _downs[item.id] = e.position,
        onPointerUp: (e) {
          final d = _downs.remove(item.id);
          if (d != null && (e.position - d).distance <= 18) onTap(item, box);
        },
        child: GestureDetector(
          key: spotKey(item.id),
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(item, box),
          child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                TablePanel.itemArt(item, box.width),
                if (twinkleId == item.id)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: _Twinkle(
                          key: ValueKey('twinkle_${item.id}_$twinkleSerial'),
                          child: CustomPaint(
                              key: twinkleKey(item.id),
                              painter: const _SparklePainter())),
                    ),
                  ),
              ]),
        ),
      ),
    );
  }
}

/// Plays once: fades in fast, shimmers and fades out (about 1.1 s).
class _Twinkle extends StatelessWidget {
  const _Twinkle({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1100),
        builder: (_, t, c) => Opacity(
          opacity: math.sin(t * math.pi).clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.7 + 0.5 * t, child: c),
        ),
        child: child,
      );
}

/// A soft golden glow with a four-pointed sparkle in it (additive, fades to
/// nothing at its edge).
class _SparklePainter extends CustomPainter {
  const _SparklePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.6;
    softGlow(canvas, c, r, const Color(0xFFFFE9A8).withOpacity(0.55));
    final star = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(star, Paint()..color = Colors.white.withOpacity(0.9));
  }

  @override
  bool shouldRepaint(_SparklePainter oldDelegate) => false;
}
