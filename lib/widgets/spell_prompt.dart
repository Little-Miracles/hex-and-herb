import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Text;

import '../theme.dart';
import 'bubble_shape.dart';
import 'story_bubble.dart' show bubbleTextStyle;
import 'tr_text.dart';

/// Lets an action run only for the first tap. Pure Dart, so it is easy to
/// test: any number of [tryFire] calls returns true exactly once.
class FirstTapGuard {
  bool _fired = false;

  bool get fired => _fired;

  /// True for the first call only.
  bool tryFire() {
    if (_fired) return false;
    _fired = true;
    return true;
  }
}

/// The spell the player says: a frosted-glass bubble in the look of the
/// speech bubbles (gold rim, light silver text), gently pulsing. It stays
/// until the parent removes it; it never closes by itself. The parent places
/// it (for example with `Align`) and passes the translated-on-the-fly text.
class SpellPrompt extends StatefulWidget {
  const SpellPrompt({
    super.key,
    required this.text,
    required this.onTap,
    this.rimColor = HexColors.goldenGlow,
    this.maxWidth = 380,
    this.pulse = true,
    this.glow = false,
  });

  /// English source text; translated by the shared `Text` widget.
  final String text;
  final VoidCallback onTap;
  final Color rimColor;
  final double maxWidth;

  /// Gentle size pulse. The spell cards turn it off (four pulsing cards at
  /// once are too busy).
  final bool pulse;

  /// Strong gold glow: this is the card that was chosen.
  final bool glow;

  @override
  State<SpellPrompt> createState() => _SpellPromptState();
}

class _SpellPromptState extends State<SpellPrompt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.pulse) _pulse.repeat(reverse: true);
  }

  late final Animation<double> _scale = Tween<double>(begin: 1.0, end: 1.04)
      .animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut));

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: widget.maxWidth,
          minWidth: 44,
          minHeight: 44,
        ),
        child: Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: CustomPaint(
              foregroundPainter: _SpellRimPainter(widget.rimColor, widget.glow),
              child: ClipPath(
                clipper: const _BodyClipper(),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white.withOpacity(0.20),
                          Colors.black.withOpacity(0.34),
                        ],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(22, 16, 22, 18),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Text(widget.text, style: bubbleTextStyle()),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Path _bodyPath(Size size) => bubblePath(Offset.zero & size, null);

class _BodyClipper extends CustomClipper<Path> {
  const _BodyClipper();

  @override
  Path getClip(Size size) => _bodyPath(size);

  @override
  bool shouldReclip(_BodyClipper old) => false;
}

/// Thin coloured rim with a soft glow, like the speech bubbles.
class _SpellRimPainter extends CustomPainter {
  const _SpellRimPainter(this.color, this.glow);
  final Color color;
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _bodyPath(size);
    if (glow) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeJoin = StrokeJoin.round
          ..color = color.withOpacity(0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.fill
          ..color = color.withOpacity(0.18),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round
        ..color = color.withOpacity(0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..color = color.withOpacity(0.95),
    );
  }

  @override
  bool shouldRepaint(_SpellRimPainter old) =>
      old.color != color || old.glow != glow;
}
