
import 'package:flutter/material.dart' hide Text;

import '../theme.dart';
import 'tr_text.dart';

/// Ghostly-blue glow behind the silver bevel (low alpha keeps it silvery).
const Color _glowColor = Color(0x667FE9E0);

/// A reusable bespoke button shared by the title Play and the Academy
/// Continue controls:
/// - Black fill, chamfered-rectangle shape
/// - Thick 3-D silver bevel border drawn by [_BevelBorderPainter]
/// - Pirata One label (with a Cormorant Garamond fallback so translated
///   labels render), silver, compact
/// - Gentle repeating glow pulse via [AnimationController]
class BevelButton extends StatefulWidget {
  const BevelButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.compact = false,
  });

  final String label;
  final VoidCallback onPressed;

  /// A smaller variant (shorter padding + font) that fits inside the thin top
  /// bar. The black fill, silver bevel, and pulsing glow are unchanged.
  final bool compact;

  @override
  State<BevelButton> createState() => _BevelButtonState();
}

class _BevelButtonState extends State<BevelButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  late final Animation<double> _glow;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);

    _glow = CurvedAnimation(parent: _pulse, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double chamfer = widget.compact ? 7.0 : 9.0; // size of the corner cut
    final double bevel = widget.compact ? 2.5 : 3.5; // border thickness
    final double hPad = widget.compact ? 16.0 : 32.0;
    final double vPad = widget.compact ? 6.0 : 12.0;

    return AnimatedBuilder(
      animation: _glow,
      builder: (context, child) {
        // Pulse: glow radius oscillates between 4 and 18 dp.
        final glowRadius = 4.0 + _glow.value * 14.0;
        final glowOpacity = 0.25 + _glow.value * 0.45;

        return CustomPaint(
          painter: _BevelBorderPainter(
            chamfer: chamfer,
            bevel: bevel,
            glowRadius: glowRadius,
            glowOpacity: glowOpacity,
          ),
          child: child,
        );
      },
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onPressed,
          splashColor: HexColors.silverMid.withOpacity(0.3),
          highlightColor: HexColors.silverBright.withOpacity(0.1),
          customBorder: _ChamferedBorder(chamfer: widget.compact ? 8 : 10),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: hPad,
              vertical: vPad,
            ),
            child: Text(
              widget.label,
              style: HexColors.buttonLabel(
                fontSize: widget.compact ? 16 : 24,
                color: HexColors.silver,
              ).copyWith(
                shadows: const [
                  Shadow(color: _glowColor, blurRadius: 8),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Bevel border CustomPainter
// ─────────────────────────────────────────────────────────────────────────────

/// Draws a 3-D silver bevel border with chamfered corners and an optional
/// outer glow on the canvas behind the child widget.
class _BevelBorderPainter extends CustomPainter {
  const _BevelBorderPainter({
    required this.chamfer,
    required this.bevel,
    required this.glowRadius,
    required this.glowOpacity,
  });

  final double chamfer;
  final double bevel;
  final double glowRadius;
  final double glowOpacity;

  /// Builds a chamfered-rectangle path (corners are 45° cuts of [c] size).
  static Path _chamferedRect(Rect r, double c) {
    return Path()
      ..moveTo(r.left + c, r.top)
      ..lineTo(r.right - c, r.top)
      ..lineTo(r.right, r.top + c)
      ..lineTo(r.right, r.bottom - c)
      ..lineTo(r.right - c, r.bottom)
      ..lineTo(r.left + c, r.bottom)
      ..lineTo(r.left, r.bottom - c)
      ..lineTo(r.left, r.top + c)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // ── Outer glow ──────────────────────────────────────────────────────────
    final glowPaint = Paint()
      ..color = _glowColor.withOpacity(glowOpacity)
      ..maskFilter = MaskFilter.blur(BlurStyle.outer, glowRadius);
    canvas.drawPath(_chamferedRect(rect, chamfer), glowPaint);

    // ── Black fill ──────────────────────────────────────────────────────────
    final fillPaint = Paint()..color = Colors.black;
    canvas.drawPath(_chamferedRect(rect, chamfer), fillPaint);

    // ── 3-D bevel: highlight (top-left faces) ──────────────────────────────
    final highlightPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = bevel
      ..strokeJoin = StrokeJoin.miter;

    // Top + left + top-right diagonal — brighter silver
    highlightPaint.color = HexColors.silverBright;
    canvas.drawPath(
      Path()
        ..moveTo(rect.left + chamfer, rect.top + bevel / 2)
        ..lineTo(rect.right - chamfer, rect.top + bevel / 2)
        ..lineTo(rect.right - bevel / 2, rect.top + chamfer)
        ..lineTo(rect.right - bevel / 2, rect.bottom - chamfer),
      highlightPaint,
    );

    // Bottom + right + bottom-left diagonal — darker shadow silver
    highlightPaint.color = HexColors.silverDark;
    canvas.drawPath(
      Path()
        ..moveTo(rect.right - bevel / 2, rect.bottom - chamfer)
        ..lineTo(rect.right - chamfer, rect.bottom - bevel / 2)
        ..lineTo(rect.left + chamfer, rect.bottom - bevel / 2)
        ..lineTo(rect.left + bevel / 2, rect.bottom - chamfer)
        ..lineTo(rect.left + bevel / 2, rect.top + chamfer),
      highlightPaint,
    );

    // Mid-silver outline on top of both to unify the border face
    final midPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = bevel * 0.5
      ..strokeJoin = StrokeJoin.miter
      ..color = HexColors.silverMid;
    canvas.drawPath(_chamferedRect(rect, chamfer), midPaint);
  }

  @override
  bool shouldRepaint(_BevelBorderPainter old) =>
      old.glowRadius != glowRadius || old.glowOpacity != glowOpacity;
}

// ─────────────────────────────────────────────────────────────────────────────
// Chamfered ShapeBorder for InkWell clipping
// ─────────────────────────────────────────────────────────────────────────────

/// A [ShapeBorder] whose outline follows the chamfered-rectangle shape so
/// that [InkWell] ripples are clipped correctly.
class _ChamferedBorder extends ShapeBorder {
  const _ChamferedBorder({required this.chamfer});
  final double chamfer;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  Path _path(Rect rect) {
    final c = chamfer;
    return Path()
      ..moveTo(rect.left + c, rect.top)
      ..lineTo(rect.right - c, rect.top)
      ..lineTo(rect.right, rect.top + c)
      ..lineTo(rect.right, rect.bottom - c)
      ..lineTo(rect.right - c, rect.bottom)
      ..lineTo(rect.left + c, rect.bottom)
      ..lineTo(rect.left, rect.bottom - c)
      ..lineTo(rect.left, rect.top + c)
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _path(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  ShapeBorder scale(double t) => _ChamferedBorder(chamfer: chamfer * t);
}
