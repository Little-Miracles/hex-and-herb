import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../data/dialogue_service.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/frame_animation.dart';
import '../widgets/globe_button.dart';
import '../widgets/tr_text.dart';

// ── Firefly data ─────────────────────────────────────────────────────────────
const List<_FireflyDef> _kFireflies = [
  _FireflyDef(bx: 0.12, by: 0.30, ax: 0.06, ay: 0.04, fx: 1.0, fy: 1.3, phase: 0.00),
  _FireflyDef(bx: 0.28, by: 0.55, ax: 0.04, ay: 0.07, fx: 0.7, fy: 1.1, phase: 0.17),
  _FireflyDef(bx: 0.55, by: 0.20, ax: 0.05, ay: 0.05, fx: 1.4, fy: 0.9, phase: 0.33),
  _FireflyDef(bx: 0.70, by: 0.65, ax: 0.07, ay: 0.03, fx: 0.9, fy: 1.5, phase: 0.50),
  _FireflyDef(bx: 0.85, by: 0.40, ax: 0.04, ay: 0.06, fx: 1.2, fy: 0.8, phase: 0.67),
  _FireflyDef(bx: 0.42, by: 0.75, ax: 0.06, ay: 0.04, fx: 0.8, fy: 1.2, phase: 0.83),
];

@immutable
class _FireflyDef {
  const _FireflyDef({
    required this.bx, required this.by,
    required this.ax, required this.ay,
    required this.fx, required this.fy,
    required this.phase,
  });
  final double bx, by, ax, ay, fx, fy, phase;
}

// ── Owl-eye blink TweenSequence ───────────────────────────────────────────────
final TweenSequence<double> _kOwlOpacity = TweenSequence([
  TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 10),
  TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.0), weight: 10),
  TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 8),
  TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 8),
  TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 8),
  TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 8),
  TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 18),
]);

// ── Party frames (party_01 … party_30) ───────────────────────────────────────
final List<String> _kPartyFrames = List.generate(
  30,
  (i) => 'assets/images/intro/party_${(i + 1).toString().padLeft(2, '0')}.webp',
);

// ── Glowing footprints ───────────────────────────────────────────────────────
/// The eight step times (seconds) of footsteps.mp3, so a footprint appears on
/// each step even when the sound is muted. Mirrors STEP_TIMES in
/// tool/make_footsteps.py.
const List<double> _kStepTimesMs = [
  200, 720, 1240, 1760, 2280, 2800, 3320, 3840,
];

/// Perspective + timing constants for the footprint trail.
const double _kFootVanishX   = 0.50;  // vanishing point, fraction of width
const double _kFootVanishY   = 0.42;  // vanishing point, fraction of height
const double _kFootStartY    = 0.90;  // first print, fraction of height
const double _kFootStartSize = 0.14;  // first print height, fraction of height
const double _kFootStartSide = 0.14;  // first lateral offset, fraction of width
const double _kFootShrink    = 0.78;  // each next print is 0.78x the previous
const double _kFootFadeInMs  = 150.0; // quick fade in
const double _kFootFadeOutMs = 1600.0;// slow fade out

/// Sequential steps of the intro cinematic.
enum IntroStep {
  darkness,    // black screen + footsteps audio (5000 ms)
  ghostReveal, // ghost fades in (1000 ms)
  sceneReveal, // crossroads bg fades in (2000 ms)
  party,       // party_01–30 plays once at 6 fps (~5 s) → fadeToPath
  fadeToPath,  // 500 ms fade-out → CrossroadsScreen
}

/// Cinematic intro: darkness → ghost reveal → scene reveal → party → crossroads.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with TickerProviderStateMixin {
  IntroStep _step = IntroStep.darkness;

  late final AnimationController _ghostFade; // 0→1, 1000 ms
  late final AnimationController _sceneFade; // 0→1, 2000 ms
  late final AnimationController _exitFade;  // 1→0,  500 ms
  late final AnimationController _ambient;   // repeating 4 s — fireflies
  late final AnimationController _owlBlink;  // forward-once, 950 ms
  late final Animation<double>   _owlOpacity;
  late final AnimationController _footsteps; // darkness clock, 5000 ms

  Timer? _darknessTimer;
  Timer? _owlShowTimer;
  Timer? _owlHideTimer;

  AudioState? _audioState;

  @override
  void initState() {
    super.initState();

    _ghostFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..addStatusListener(_onGhostFadeStatus);

    _sceneFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..addStatusListener(_onSceneFadeStatus);

    _exitFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      value: 1.0,
    )..addStatusListener(_onExitFadeStatus);

    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();

    _owlBlink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _owlOpacity = _kOwlOpacity.animate(_owlBlink);

    // Runs across the whole darkness step; its value * 5000 is the elapsed
    // milliseconds used to time and fade the footprints.
    _footsteps = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5000),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) => _enterDarkness());
  }

  // ── State machine ──────────────────────────────────────────────────────────

  void _enterDarkness() {
    AudioService.instance
        .play('assets/audio/footsteps.mp3', _audioState!)
        .ignore();

    // Glowing footprints walk away on the same timing as the audio, so they
    // appear whether or not the sound is muted.
    _footsteps.forward(from: 0.0);

    _darknessTimer = Timer(const Duration(milliseconds: 5000), () {
      if (!mounted) return;
      _advance(IntroStep.ghostReveal);
    });

    _owlShowTimer = Timer(const Duration(milliseconds: 2150), () {
      if (!mounted) return;
      _owlBlink.forward(from: 0.0);
    });
  }

  void _onGhostFadeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _advance(IntroStep.sceneReveal);
  }

  void _onSceneFadeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      AudioService.instance
          .play('assets/audio/crowd_laughter.mp3', _audioState!)
          .ignore();
      _advance(IntroStep.party);
    }
  }

  void _onExitFadeStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) {
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, Routes.crossroads);
    }
  }

  void _advance(IntroStep next) {
    if (!mounted) return;
    setState(() => _step = next);
    switch (next) {
      case IntroStep.ghostReveal:
        _ghostFade.forward(from: 0.0);
      case IntroStep.sceneReveal:
        _sceneFade.forward(from: 0.0);
      case IntroStep.party:
        break; // FrameAnimationWidget.onComplete drives the next advance
      case IntroStep.fadeToPath:
        _exitFade.reverse(from: 1.0);
      case IntroStep.darkness:
        break;
    }
  }

  // ── Skip & cleanup ─────────────────────────────────────────────────────────

  void _stopAllControllers() {
    _ghostFade.stop();
    _sceneFade.stop();
    _exitFade.stop();
    _footsteps.stop();
    _darknessTimer?.cancel();  _darknessTimer = null;
    _owlShowTimer?.cancel();   _owlShowTimer  = null;
    _owlHideTimer?.cancel();   _owlHideTimer  = null;
  }

  void _onSkip() {
    _stopAllControllers();
    Navigator.pushReplacementNamed(context, Routes.crossroads);
  }

  @override
  void dispose() {
    _ghostFade.dispose();
    _sceneFade.dispose();
    _exitFade.dispose();
    _ambient.dispose();
    _owlBlink.dispose();
    _footsteps.dispose();
    _darknessTimer?.cancel();
    _owlShowTimer?.cancel();
    _owlHideTimer?.cancel();
    super.dispose();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    _audioState = AudioStateScope.of(context);

    return Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedBuilder(
        animation: _exitFade,
        builder: (context, child) => Opacity(
          opacity: _exitFade.value,
          child: child,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // ── Crossroads bg — fades in during sceneReveal ──────────────
            AnimatedBuilder(
              animation: _sceneFade,
              builder: (_, __) => Opacity(
                opacity: _sceneFade.value,
                child: FrameAnimationWidget(
                  frames: const ['assets/images/intro/crossroads_bg.webp'],
                  fps: 4,
                  loop: false,
                  placeholderColor: HexColors.deepPurple,
                  placeholderLabel: 'Crossroads Scene',
                ),
              ),
            ),

            // ── Ghost — fades in during ghostReveal, stays after ─────────
            if (_step != IntroStep.darkness)
              AnimatedBuilder(
                animation: _ghostFade,
                builder: (_, __) => Opacity(
                  opacity: _ghostFade.value,
                  child: FrameAnimationWidget(
                    frames: const [
                      'assets/images/intro/ghost_glow_01.webp',
                      'assets/images/intro/ghost_glow_02.webp',
                      'assets/images/intro/ghost_glow_03.webp',
                      'assets/images/intro/ghost_glow_04.webp',
                    ],
                    fps: 6,
                    loop: false,
                    placeholderColor: Colors.white,
                    placeholderLabel: 'Ghost',
                  ),
                ),
              ),

            // ── Party — plays once (30 frames, 6 fps), full-screen cover ─
            if (_step == IntroStep.party)
              FrameAnimationWidget(
                frames: _kPartyFrames,
                fps: 6,
                loop: false,
                fit: BoxFit.cover,
                onComplete: () => _advance(IntroStep.fadeToPath),
                placeholderColor: HexColors.ghostGlowDim,
                placeholderLabel: 'Party Animation',
              ),

            // ── Glowing footprints — darkness only ───────────────────────
            if (_step == IntroStep.darkness)
              AnimatedBuilder(
                animation: _footsteps,
                builder: (_, __) => CustomPaint(
                  painter: _FootprintsPainter(
                    elapsedMs: _footsteps.value * 5000.0,
                  ),
                ),
              ),

            // ── Fireflies — whole intro ───────────────────────────────────
            AnimatedBuilder(
              animation: _ambient,
              builder: (_, __) => CustomPaint(
                painter: _FireflyPainter(t: _ambient.value),
              ),
            ),

            // ── Owl eyes ─────────────────────────────────────────────────
            AnimatedBuilder(
              animation: _owlOpacity,
              builder: (_, __) {
                final opacity = _owlOpacity.value;
                if (opacity <= 0.0) return const SizedBox.shrink();
                return CustomPaint(
                  painter: _OwlEyesPainter(opacity: opacity),
                );
              },
            ),

            // ── Corner controls — top-right ───────────────────────────────
            const Positioned(
              top: 8,
              right: 8,
              child: CornerControls(),
            ),

            // ── Skip button — bottom-right ────────────────────────────────
            Positioned(
              bottom: 16,
              right: 16,
              child: TextButton(
                onPressed: _onSkip,
                child: Text(
                  DialogueService.instance.get('intro.skip_button'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Firefly painter
// ─────────────────────────────────────────────────────────────────────────────

class _FireflyPainter extends CustomPainter {
  const _FireflyPainter({required this.t});
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    for (final ff in _kFireflies) {
      final angle = t * math.pi * 2;
      final dx = math.sin(angle * ff.fx) * ff.ax * size.width;
      final dy = math.cos(angle * ff.fy) * ff.ay * size.height;
      final x  = ff.bx * size.width  + dx;
      final y  = ff.by * size.height + dy;

      final twinkle = (math.sin((t + ff.phase) * math.pi * 2) + 1) / 2;
      final opacity = 0.25 + twinkle * 0.65;

      paint.color = Color.fromRGBO(180, 230, 80, opacity);
      canvas.drawCircle(Offset(x, y), 3.5, paint);
    }
  }

  @override
  bool shouldRepaint(_FireflyPainter old) => old.t != t;
}

// ─────────────────────────────────────────────────────────────────────────────
// Owl eyes painter
// ─────────────────────────────────────────────────────────────────────────────

class _OwlEyesPainter extends CustomPainter {
  const _OwlEyesPainter({required this.opacity});
  final double opacity;

  static const double _eyeSpacing = 14.0;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width  * 0.20;
    final cy = size.height * 0.18;

    final glowPaint = Paint()
      ..color = Color.fromRGBO(255, 220, 60, opacity * 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawCircle(Offset(cx - _eyeSpacing, cy), 10, glowPaint);
    canvas.drawCircle(Offset(cx + _eyeSpacing, cy), 10, glowPaint);

    final irisPaint = Paint()
      ..color = Color.fromRGBO(255, 200, 20, opacity * 0.85)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas.drawCircle(Offset(cx - _eyeSpacing, cy), 5, irisPaint);
    canvas.drawCircle(Offset(cx + _eyeSpacing, cy), 5, irisPaint);

    final pupilPaint = Paint()
      ..color = Color.fromRGBO(10, 5, 0, opacity);
    canvas.drawCircle(Offset(cx - _eyeSpacing, cy), 2, pupilPaint);
    canvas.drawCircle(Offset(cx + _eyeSpacing, cy), 2, pupilPaint);
  }

  @override
  bool shouldRepaint(_OwlEyesPainter old) => old.opacity != opacity;
}

// ─────────────────────────────────────────────────────────────────────────────
// Glowing footprints painter
// ─────────────────────────────────────────────────────────────────────────────

/// Draws up to eight glowing boot prints walking away into the dark, one per
/// step time. Each print appears at its step time, fades in quickly, holds,
/// then fades out slowly, so a short trail of 2–3 prints is visible at once.
///
/// Perspective: the first print is large near the bottom centre; every next
/// print is [_kFootShrink]× smaller and higher, converging on the vanishing
/// point ([_kFootVanishX], [_kFootVanishY]). Left/right feet alternate and the
/// lateral offset shrinks with the size. All sizes are fractions of the screen
/// height, so the trail looks right on every layout.
class _FootprintsPainter extends CustomPainter {
  const _FootprintsPainter({required this.elapsedMs});

  final double elapsedMs;

  @override
  void paint(Canvas canvas, Size size) {
    for (var k = 0; k < _kStepTimesMs.length; k++) {
      final opacity = _opacityFor(k);
      if (opacity <= 0.0) continue;

      final shrink = math.pow(_kFootShrink, k).toDouble();
      final vx = _kFootVanishX * size.width;
      final vy = _kFootVanishY * size.height;

      // Position converges geometrically toward the vanishing point: the gap
      // below it shrinks by _kFootShrink each step, so prints bunch up as they
      // recede.
      final gap0 = (_kFootStartY - _kFootVanishY) * size.height;
      final y = vy + gap0 * shrink;

      // Alternate left (even) and right (odd) foot; lateral offset shrinks too.
      final side = k.isEven ? -1.0 : 1.0;
      final x = vx + side * _kFootStartSide * size.width * shrink;

      final printHeight = _kFootStartSize * size.height * shrink;
      // Rotate each foot slightly outward (toes splayed).
      final rotation = side * 0.18;

      _drawBoot(
        canvas,
        center: Offset(x, y),
        height: printHeight,
        rotation: rotation,
        opacity: opacity,
      );
    }
  }

  /// Fade curve for print [k]: 0 before its step, quick fade in over
  /// [_kFootFadeInMs], full, then a slow linear fade out over [_kFootFadeOutMs].
  double _opacityFor(int k) {
    final age = elapsedMs - _kStepTimesMs[k];
    if (age < 0) return 0.0;
    if (age < _kFootFadeInMs) return age / _kFootFadeInMs;
    final fadeOutAge = age - _kFootFadeInMs;
    if (fadeOutAge >= _kFootFadeOutMs) return 0.0;
    return 1.0 - fadeOutAge / _kFootFadeOutMs;
  }

  /// Draws one boot print (rounded sole + a smaller separate heel) centred on
  /// [center], [height] tall, rotated by [rotation] radians, as a soft blue-teal
  /// glow (the same [HexColors.ghostGlow] used by the book).
  void _drawBoot(
    Canvas canvas, {
    required Offset center,
    required double height,
    required double rotation,
    required double opacity,
  }) {
    final width = height * 0.42;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    // Blurred halo behind the print.
    final halo = Paint()
      ..color = HexColors.ghostGlow.withOpacity(0.35 * opacity)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, height * 0.18);
    // Brighter core.
    final core = Paint()
      ..color = HexColors.ghostGlow.withOpacity(0.85 * opacity)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, height * 0.04);

    // Sole: a rounded capsule covering the top ~62% of the print.
    final soleRect = Rect.fromLTWH(
      -width / 2,
      -height / 2,
      width,
      height * 0.62,
    );
    final sole = RRect.fromRectAndCorners(
      soleRect,
      topLeft: Radius.circular(width * 0.5),
      topRight: Radius.circular(width * 0.5),
      bottomLeft: Radius.circular(width * 0.3),
      bottomRight: Radius.circular(width * 0.3),
    );

    // Heel: a smaller rounded block near the bottom, slightly narrower.
    final heelWidth = width * 0.8;
    final heelRect = Rect.fromLTWH(
      -heelWidth / 2,
      height * 0.22,
      heelWidth,
      height * 0.28,
    );
    final heel = RRect.fromRectAndRadius(heelRect, Radius.circular(heelWidth * 0.4));

    for (final paint in [halo, core]) {
      canvas.drawRRect(sole, paint);
      canvas.drawRRect(heel, paint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(_FootprintsPainter old) => old.elapsedMs != elapsedMs;
}
