import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import '../../data/play_clear_config.dart';
import '../../data/slot_config.dart';
import '../../theme.dart';
import '../finale/draw_kit.dart';
import '../finale/slot_art.dart';

/// A hand that glides to [target] and points at it with its finger tip.
/// [target] is a rect in this widget's own coordinates (it fills its parent,
/// so put it in a `Positioned.fill`). It fades out within the configured hide
/// time when [visible] turns false, and never takes taps, so it cannot
/// cover the thing it points at. The picture slot `hand_pointer` can replace
/// the code drawing.
class HandPointer extends StatefulWidget {
  const HandPointer({
    super.key,
    required this.target,
    required this.visible,
    this.config = const PlayClearConfig(),
    this.slots,
  });

  final Rect? target;
  final bool visible;
  final PlayClearConfig config;

  /// Tests pass a slot config; the app reads the shared file.
  final SlotConfig? slots;

  /// Size of the hand on screen, a fixed comfortable size.
  static const Size handSize = Size(48, 64);

  /// Where the finger tip is in the hand box (fraction of the box).
  static const Offset tip = Offset(0.34, 0.0);

  @override
  State<HandPointer> createState() => _HandPointerState();
}

class _HandPointerState extends State<HandPointer>
    with SingleTickerProviderStateMixin {
  // A small tapping motion while the hand is shown.
  late final AnimationController _bob;

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.visible) _bob.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(HandPointer old) {
    super.didUpdateWidget(old);
    if (widget.visible && !_bob.isAnimating) {
      _bob.repeat(reverse: true);
    } else if (!widget.visible && _bob.isAnimating) {
      _bob.stop();
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.target;
    const s = HandPointer.handSize;
    return IgnorePointer(
      child: Stack(
        children: [
          if (t != null)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeInOut,
              left: t.center.dx - s.width * HandPointer.tip.dx,
              top: t.center.dy - s.height * HandPointer.tip.dy,
              width: s.width,
              height: s.height,
              child: AnimatedOpacity(
                duration: Duration(milliseconds: widget.config.handHideMs),
                opacity: widget.visible ? 1 : 0,
                child: AnimatedBuilder(
                  animation: _bob,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, 8 * _bob.value),
                    child: child,
                  ),
                  child: SlotArt(
                    slot: 'hand_pointer',
                    width: s.width,
                    height: s.height,
                    config: widget.slots,
                    fallback: const CustomPaint(painter: _HandPainter()),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HandPainter extends CustomPainter {
  const _HandPainter();
  static const Color _skin = Color(0xFFF0D2B4);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    RRect r(double l, double t, double rr, double b, double rad) =>
        RRect.fromLTRBR(l * w, t * h, rr * w, b * h, Radius.circular(rad * w));
    // Index finger, palm, knuckles and thumb as one shape.
    var path = Path()..addRRect(r(0.22, 0.0, 0.46, 0.62, 0.12));
    for (final p in [
      r(0.10, 0.42, 0.88, 1.0, 0.2),
      r(0.46, 0.34, 0.60, 0.55, 0.07),
      r(0.60, 0.38, 0.74, 0.58, 0.07),
      r(0.74, 0.42, 0.88, 0.62, 0.07),
      r(0.0, 0.56, 0.26, 0.78, 0.1),
    ]) {
      path = Path.combine(ui.PathOperation.union, path, Path()..addRRect(p));
    }
    final bounds = Offset.zero & size;
    // Warm glow so the hand reads on the dark scenes.
    softGlow(canvas, bounds.center, h * 0.7,
        HexColors.goldenGlow.withOpacity(0.35));
    canvas.drawPath(
      path,
      Paint()..shader = bodyGradient(bounds, _skin).createShader(bounds),
    );
    rim(canvas, path, _skin);
    // Cloth and skin: a weak highlight.
    specular(canvas, bounds, 0.22);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF6B4A2E).withOpacity(0.7),
    );
  }

  @override
  bool shouldRepaint(_HandPainter oldDelegate) => false;
}
