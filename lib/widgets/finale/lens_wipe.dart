import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../sparkle_burst.dart';
import 'stir_pad.dart';
import 'view_task_card.dart';

/// Before the telescope rings: the lens is covered with star dust and the
/// player wipes it with circles of a finger (Gemini's idea, 23 Nov). Each
/// full circle clears a part; after [circles] the glass is clear, a sparkle
/// goes off and [onDone] is called. The picture is
/// `assets/images/finale/telescope_lens_dusty.webp` (859 x 900); the glass
/// is the circle at [glassCenter] with radius [glassRadius] (fractions of
/// the picture width / height).
class LensWipe extends StatefulWidget {
  const LensWipe({
    super.key,
    required this.hint,
    required this.onDone,
    required this.onClose,
    this.circles = 4,
    this.taskTitle = 'Task',
  });

  final String hint;

  /// The title of the task card over the lens.
  final String taskTitle;
  final VoidCallback onDone;
  final VoidCallback onClose;
  final int circles;

  static const String picture =
      'assets/images/finale/telescope_lens_dusty.webp';
  static const double aspect = 859 / 900;
  static const Offset glassCenter = Offset(0.498, 0.513);
  static const double glassRadius = 0.385; // of the picture width

  static const Key wipeKey = Key('lens_wipe');
  static const Key closeKey = Key('lens_wipe_close');

  @override
  State<LensWipe> createState() => _LensWipeState();
}

class _LensWipeState extends State<LensWipe> with TickerProviderStateMixin {
  late final AnimationController _clock =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat();
  late final AnimationController _burst = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  int _wiped = 0;
  bool _finished = false;

  @override
  void dispose() {
    _clock.dispose();
    _burst.dispose();
    super.dispose();
  }

  void _stir() {
    if (_finished || !mounted) return;
    setState(() => _wiped++);
    if (_wiped < widget.circles) return;
    setState(() => _finished = true);
    _burst.forward(from: 0).then((_) {
      if (mounted) widget.onDone();
    });
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_wiped / widget.circles).clamp(0.0, 1.0);
    return LayoutBuilder(builder: (context, box) {
      final w =
          math.min(box.maxWidth * 0.86, box.maxHeight * 0.6 * LensWipe.aspect);
      final h = w / LensWipe.aspect;
      final c =
          Offset(w * LensWipe.glassCenter.dx, h * LensWipe.glassCenter.dy);
      final r = w * LensWipe.glassRadius;
      final top = MediaQuery.of(context).padding.top;
      return Stack(key: LensWipe.wipeKey, children: [
        const Positioned.fill(child: ColoredBox(color: Color(0xE6070512))),
        Positioned(
          left: 12,
          right: 12,
          bottom: MediaQuery.of(context).padding.bottom + 12,
          child: ViewTaskCard(title: widget.taskTitle, body: widget.hint),
        ),
        Positioned(
          right: 8,
          top: top + 56,
          child: IconButton(
            key: LensWipe.closeKey,
            onPressed: widget.onClose,
            icon: const Icon(Icons.close, color: Colors.white70),
          ),
        ),
        Center(
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                child: Image.asset(LensWipe.picture,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
              // The clean glass shows through as the dust goes.
              Positioned(
                left: c.dx - r,
                top: c.dy - r,
                width: 2 * r,
                height: 2 * r,
                child: IgnorePointer(
                  child: CustomPaint(painter: _CleanGlass(progress)),
                ),
              ),
              if (_finished)
                Positioned(
                  left: c.dx - r,
                  top: c.dy - r,
                  width: 2 * r,
                  height: 2 * r,
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _burst,
                      builder: (_, __) =>
                          SparkleBurst(t: _burst.value, radius: r * 1.2),
                    ),
                  ),
                ),
              if (!_finished)
                Positioned(
                  left: c.dx - r,
                  top: c.dy - r,
                  child: StirPad(
                    diameter: 2 * r,
                    minDegrees: 300,
                    onStir: _stir,
                    clock: _clock,
                  ),
                ),
            ]),
          ),
        ),
      ]);
    });
  }
}

/// A clear night glass with a few stars; [p] (0..1) is how much dust is gone.
class _CleanGlass extends CustomPainter {
  const _CleanGlass(this.p);
  final double p;

  static const List<Offset> _stars = [
    Offset(0.30, 0.32),
    Offset(0.45, 0.24),
    Offset(0.62, 0.35),
    Offset(0.70, 0.55),
    Offset(0.52, 0.66),
    Offset(0.36, 0.60),
    Offset(0.25, 0.48),
    Offset(0.58, 0.48),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (p <= 0) return;
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFF1B2A5C).withOpacity(0.92 * p),
          const Color(0xFF0A1030).withOpacity(0.92 * p),
        ]).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final star = Paint()..color = Colors.white.withOpacity(0.9 * p);
    for (final s in _stars) {
      canvas.drawCircle(
          Offset(s.dx * size.width, s.dy * size.height), r * 0.018, star);
    }
  }

  @override
  bool shouldRepaint(_CleanGlass old) => old.p != p;
}
