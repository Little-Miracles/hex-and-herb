
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/dialogue_service.dart';
import '../game/audio_service.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/placeholder_asset.dart';
import '../widgets/sound_toggle.dart';

// ── Silver palette used throughout this screen ───────────────────────────────
const Color _silverLight  = Color(0xFFE8E8E8);
const Color _silverMid    = Color(0xFFB0B0B8);
const Color _silverDark   = Color(0xFF606068);
const Color _silverText   = Color(0xFFD0D0DC);
const Color _glowColor    = Color(0x88C0C0D8);

/// The first screen the player sees.
///
/// Loads [DialogueService] and precaches the first intro frame, then renders
/// the cover image with a Play button below it. Tapping Play unblocks audio
/// and navigates to the intro sequence.
class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  Future<void> _initialize() async {
    await DialogueService.instance.load();
    await _precacheIntroFirst();
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _precacheIntroFirst() async {
    await precacheImage(
      const AssetImage('assets/images/intro/ghost_glow_01.webp'),
      context,
    );
  }

  void _onPlay() {
    AudioService.instance.allowPlayback();
    Navigator.pushNamed(context, Routes.intro);
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ── Layout: cover image + play button ────────────────────────────
          SafeArea(
            child: Column(
              children: [
                // Cover image — expands to fill available vertical space.
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Image.asset(
                      'assets/images/intro/cover.webp',
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const PlaceholderWidget(
                        color: HexColors.darkPurple,
                        label: 'Cover Art',
                      ),
                    ),
                  ),
                ),

                // Play button — below the cover, centered.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  child: Center(
                    child: _PlayButton(
                      label: DialogueService.instance.get('title.play_button'),
                      onPressed: _onPlay,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Sound toggle — top-left (avoids the debug banner at top-right) ──
          const Positioned(
            top: 8,
            left: 8,
            child: SoundToggleWidget(
              iconSize: 32,
              iconColor: _silverMid,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Play button
// ─────────────────────────────────────────────────────────────────────────────

/// A bespoke "play" button:
/// - Black fill, chamfered-rectangle shape
/// - Thick 3-D silver bevel border drawn by [_BevelBorderPainter]
/// - Pirata One font, silver, ~2× the default button size
/// - Gentle repeating glow pulse via [AnimationController]
class _PlayButton extends StatefulWidget {
  const _PlayButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton>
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
    const chamfer = 12.0;      // size of the corner cut
    const bevel   = 5.0;       // border thickness
    const hPad    = 48.0;
    const vPad    = 20.0;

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
          splashColor: _silverMid.withOpacity(0.3),
          highlightColor: _silverLight.withOpacity(0.1),
          customBorder: const _ChamferedBorder(chamfer: 14),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: hPad,
              vertical: vPad,
            ),
            child: Text(
              widget.label,
              style: GoogleFonts.pirataOne(
                fontSize: 32,
                color: _silverText,
                letterSpacing: 2.0,
                shadows: const [
                  Shadow(
                    color: _glowColor,
                    blurRadius: 8,
                  ),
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
    highlightPaint.color = _silverLight;
    canvas.drawPath(
      Path()
        ..moveTo(rect.left + chamfer, rect.top + bevel / 2)
        ..lineTo(rect.right - chamfer, rect.top + bevel / 2)
        ..lineTo(rect.right - bevel / 2, rect.top + chamfer)
        ..lineTo(rect.right - bevel / 2, rect.bottom - chamfer),
      highlightPaint,
    );

    // Bottom + right + bottom-left diagonal — darker shadow silver
    highlightPaint.color = _silverDark;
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
      ..color = _silverMid;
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
