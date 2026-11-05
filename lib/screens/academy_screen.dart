import 'dart:async';

import 'package:flutter/material.dart' hide Text;

import '../data/academy_prefs.dart';
import '../data/academy_texts.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/language_state.dart';
import '../main.dart';
import '../services/translation_service.dart';
import '../theme.dart';
import '../widgets/book_button.dart';
import '../widgets/book_fly_animation.dart';
import '../widgets/book_overlay.dart';
import '../widgets/frame_animation.dart';
import '../widgets/globe_button.dart';
import '../widgets/tr_text.dart';
import '../widgets/typewriter_text.dart';

// ── Asset paths ──────────────────────────────────────────────────────────────

/// The open-scroll backdrop (square, rendered with [BoxFit.cover]).
const String _kBackdrop = 'assets/images/academy/scroll_open_bg.webp';

/// The closed-book sprite used by the rise/fly and the corner button.
const String _kBookImage = 'assets/images/academy/book_closed.webp';

/// The 30 unroll frames (`scroll_unroll_01.webp` … `scroll_unroll_30.webp`).
final List<String> _kUnrollFrames = List.generate(
  30,
  (i) =>
      'assets/images/academy/scroll_unroll_${(i + 1).toString().padLeft(2, '0')}.webp',
);

/// Rustle while the scroll unrolls (2.2).
const String _kRustleSound = 'assets/audio/scroll_unroll.mp3';

/// Chimes loop beneath the typewriter (2.5).
const String _kChimesSound = 'assets/audio/academy_chimes.mp3';

// ── Timing constants ─────────────────────────────────────────────────────────

/// 30 frames over 3.9 s ≈ 7.75 fps (2.1).
const double _kUnrollFps = 7.75;

/// Typing speed inside both 10–60 and 20–60 cps ranges (2.4, 13.1).
const double _kTypeCps = kTypewriterCps; // ~35

/// Longest the screen waits for a translation before typing English (13.2).
const Duration _kTranslationWait = Duration(seconds: 2);

/// Book rise duration (400–800 ms window, 6.1).
const Duration _kRiseDuration = Duration(milliseconds: 500);

/// Book fly duration (400–800 ms window, 6.2).
const Duration _kFlyDuration = Duration(milliseconds: 500);

// ── Scene layout ─────────────────────────────────────────────────────────────

/// The four scene layouts, chosen by aspect ratio (scene-layout.md §2).
enum _Layout { phonePortrait, tabletPortrait, landscape, phoneLandscape }

_Layout _layoutFor(double aspect) {
  if (aspect < 0.65) return _Layout.phonePortrait;
  if (aspect < 1.0) return _Layout.tabletPortrait;
  if (aspect < 1.9) return _Layout.landscape;
  return _Layout.phoneLandscape;
}

/// The parchment text rect, as fractions (0..1) of the backdrop *image*.
///
/// The scroll is the heart of the scene and lives inside the central safe
/// square, so the parchment area is a sub-rectangle of the image near the
/// middle. Each layout gets its own rect (scene-layout.md §2), narrower on
/// tall screens where the cover crop hides the image's left/right edges and
/// wider on wide screens where the top/bottom are cropped instead.
Rect _parchmentImageRect(_Layout layout) {
  switch (layout) {
    case _Layout.phonePortrait:
      return const Rect.fromLTRB(0.34, 0.30, 0.66, 0.72);
    case _Layout.tabletPortrait:
      return const Rect.fromLTRB(0.33, 0.28, 0.67, 0.74);
    case _Layout.landscape:
      return const Rect.fromLTRB(0.32, 0.26, 0.68, 0.76);
    case _Layout.phoneLandscape:
      return const Rect.fromLTRB(0.31, 0.22, 0.69, 0.80);
  }
}

/// Scroll-text font size per layout (kept readable without overflowing).
double _scrollFontSize(_Layout layout) {
  switch (layout) {
    case _Layout.phonePortrait:
      return 15;
    case _Layout.tabletPortrait:
      return 17;
    case _Layout.landscape:
      return 18;
    case _Layout.phoneLandscape:
      return 15;
  }
}

/// Maps an image-space [Rect] (fractions 0..1 of a *square* 1:1 backdrop) to a
/// screen-space [Rect] under [BoxFit.cover], matching exactly how the backdrop
/// is painted so the parchment stays glued to the picture (scene-layout.md §1).
Rect _coverRect(Rect imageFrac, Size screen) {
  // A square source scaled with cover fills the larger screen side; the
  // smaller side is centered and the overflow is cropped symmetrically.
  final double side = screen.width > screen.height ? screen.width : screen.height;
  final double dx = (screen.width - side) / 2; // ≤ 0 (crop) or 0
  final double dy = (screen.height - side) / 2;
  return Rect.fromLTRB(
    dx + imageFrac.left * side,
    dy + imageFrac.top * side,
    dx + imageFrac.right * side,
    dy + imageFrac.bottom * side,
  );
}

// ── Screen states ────────────────────────────────────────────────────────────

/// First-visit state machine plus the returning-visit shortcut.
enum _Phase {
  loading, // precaching assets behind a spinner (14.7, 14.8)
  unroll, // playing the 30-frame unroll + rustle (2.1, 2.2)
  typing, // typewriter + chimes loop (2.4, 2.5)
  rising, // book rises + flies to the corner (6.1, 6.2)
  idle, // scroll fully shown; book button in the corner
  returning, // flag true: open scroll + full text + corner button (Req 3)
}

/// The Academy screen shown between the Title screen and the intro.
///
/// On a first visit it unrolls the scroll, types the welcome text, then flies
/// the player's book into the corner. On a returning visit it shows the open
/// scroll with the full text and the book already in the corner. Covers
/// Requirements 1–6, 8, 13.
class AcademyScreen extends StatefulWidget {
  const AcademyScreen({super.key});

  @override
  State<AcademyScreen> createState() => _AcademyScreenState();
}

class _AcademyScreenState extends State<AcademyScreen> {
  _Phase _phase = _Phase.loading;

  /// Set once the book has flown to the corner (first visit) or immediately on
  /// a returning visit — then the corner [BookButton] is shown.
  bool _bookInCorner = false;

  /// Revealed after the first Book_Overlay close (first visit) or immediately
  /// on a returning visit (8.3, 8.4).
  bool _showContinue = false;

  /// The text the typewriter should reveal: the translation when it arrives in
  /// time, otherwise English (13.1–13.5).
  String _typeText = '';

  /// Guards repeated Skip/parchment taps once the text is fully shown (4.5).
  bool _fullyShown = false;

  final TypewriterController _typeController = TypewriterController();

  /// Listens for a late-arriving translation so the whole typed text can be
  /// swapped to it (13.4).
  VoidCallback? _revisionListener;

  AudioState? _audioState;
  LanguageState? _languageState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  @override
  void dispose() {
    if (_revisionListener != null) {
      TranslationService.instance.revision.removeListener(_revisionListener!);
    }
    if (BookOverlay.onFirstCloseGlobal == _onOverlayFirstClose) {
      BookOverlay.onFirstCloseGlobal = null;
    }
    AudioService.instance.stop();
    super.dispose();
  }

  // ── Lifecycle ────────────────────────────────────────────────────────────

  Future<void> _initialize() async {
    await AcademyTexts.instance.load();
    await _precacheAssets();
    if (!mounted) return;

    final completed = await AcademyPrefs.isCompleted();
    if (!mounted) return;

    if (completed) {
      _enterReturningVisit();
    } else {
      // Reveal Continue when the book is first closed, whichever button opened
      // the overlay (8.1, 8.3).
      BookOverlay.onFirstCloseGlobal = _onOverlayFirstClose;
      setState(() => _phase = _Phase.unroll);
      _startRustle();
    }
  }

  Future<void> _precacheAssets() async {
    final List<Future<void>> futures = [
      precacheImage(const AssetImage(_kBackdrop), context).catchError((_) {}),
      precacheImage(const AssetImage(_kBookImage), context).catchError((_) {}),
      for (final frame in _kUnrollFrames)
        precacheImage(AssetImage(frame), context).catchError((_) {}),
    ];
    await Future.wait(futures);
  }

  /// Returning visit (Req 3): open scroll + full text within 100 ms, book
  /// already in the corner (no fly, no rustle), Continue visible immediately.
  void _enterReturningVisit() {
    _typeText = AcademyTexts.instance.scrollText;
    _fullyShown = true;
    setState(() {
      _phase = _Phase.returning;
      _bookInCorner = true;
      _showContinue = true;
    });
  }

  // ── Audio ──────────────────────────────────────────────────────────────────

  /// Plays the rustle once for the unroll, but only when sound is on and
  /// nothing else is playing (2.2). The single-player [AudioService] already
  /// guarantees no overlap.
  void _startRustle() {
    AudioService.instance.loop(_kRustleSound, _audioState!).ignore();
  }

  /// Stops any current sound (rustle/chimes) before another starts (2.3, 4.4).
  Future<void> _stopSound() => AudioService.instance.stop();

  // ── Unroll → typing ──────────────────────────────────────────────────────

  Future<void> _onUnrollComplete() async {
    await _stopSound(); // 2.3 stop rustle before the chimes
    if (!mounted) return;
    await _beginTyping();
  }

  /// Chooses the text to type (applying the Req 13 translation rules) and
  /// enters the typing phase with the chimes loop beneath it.
  Future<void> _beginTyping() async {
    final english = AcademyTexts.instance.scrollText;
    final code = _languageState!.code;

    if (code == 'en') {
      _typeText = english; // 13.5 type immediately
    } else {
      // Wait up to 2 s for the translation (13.2); type it if it arrives
      // (13.1, 13.3), else type English and swap when it later lands (13.4).
      String resolved = english;
      try {
        resolved = await TranslationService.instance
            .translate(english, code)
            .timeout(_kTranslationWait);
      } on TimeoutException {
        resolved = english;
      } catch (_) {
        resolved = english;
      }
      if (!mounted) return;
      _typeText = resolved;
      if (resolved == english) {
        _listenForLateTranslation(english, code); // 13.4
      }
    }

    if (!mounted) return;
    setState(() => _phase = _Phase.typing);
    AudioService.instance.loop(_kChimesSound, _audioState!).ignore();
  }

  /// After English typing starts, swap the whole text to the translation once
  /// it arrives (13.4). Observed via the translation revision notifier.
  void _listenForLateTranslation(String english, String code) {
    void onRevision() {
      final translated = TranslationService.instance.t(english, code);
      if (translated != english) {
        _typeText = translated;
        _typeController.swapTo(translated);
        final listener = _revisionListener;
        if (listener != null) {
          TranslationService.instance.revision.removeListener(listener);
          _revisionListener = null;
        }
      }
    }

    _revisionListener = onRevision;
    TranslationService.instance.revision.addListener(onRevision);
  }

  // ── Typing finished → rise/fly ─────────────────────────────────────────────

  Future<void> _onTypingFinished() async {
    await _stopSound(); // 2.6 stop chimes within 100 ms
    if (!mounted) return;
    _fullyShown = true;
    setState(() => _phase = _Phase.rising);
  }

  void _onBookFlyCompleted() {
    if (!mounted) return;
    setState(() {
      _phase = _Phase.idle;
      _bookInCorner = true;
    });
  }

  // ── Skip & fast-forward ─────────────────────────────────────────────────────

  /// Skip button: jump straight to the open-scroll end state with full text
  /// (4.2). Stops the chimes/rustle first so no two sounds overlap (4.4).
  Future<void> _onSkip() async {
    if (_fullyShown) return; // 4.5 ignore once fully shown
    await _stopSound();
    if (!mounted) return;

    // Make sure the text to show is resolved (English is always available).
    if (_typeText.isEmpty) {
      _typeText = AcademyTexts.instance.scrollText;
    }
    _fullyShown = true;
    setState(() => _phase = _Phase.rising);
  }

  /// Parchment tap while typing: reveal the whole text at once (4.3). The
  /// typewriter's [TypewriterController.completeNow] fires its onFinished,
  /// which stops the chimes and advances the flow.
  void _onParchmentTap() {
    if (_fullyShown) return; // 4.5
    if (_phase == _Phase.typing) {
      _typeController.completeNow();
    }
  }

  // ── Continue ────────────────────────────────────────────────────────────────

  void _onOverlayFirstClose() {
    if (!mounted) return;
    setState(() => _showContinue = true); // 8.1, 8.3
  }

  void _onContinue() {
    // Routes.academy wiring is a later task; Routes.intro already exists (1.2).
    Navigator.pushReplacementNamed(context, Routes.intro);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    _audioState = AudioStateScope.of(context);
    _languageState = LanguageScope.of(context);

    if (_phase == _Phase.loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final layout = _layoutFor(size.width / size.height);

          return Stack(
            fit: StackFit.expand,
            children: [
              _buildStage(size, layout),
              _buildSkipButton(),
              _buildContinueButton(layout),
              const Positioned(
                top: 8,
                left: 8,
                child: CornerControls(),
              ),
              if (_bookInCorner) const BookButton(),
            ],
          );
        },
      ),
    );
  }

  /// The theatre stage: the square backdrop (unroll frames during the unroll,
  /// the open scroll otherwise) plus the parchment text and the flying book.
  Widget _buildStage(Size size, _Layout layout) {
    final parchmentRect = _coverRect(_parchmentImageRect(layout), size);

    return Stack(
      fit: StackFit.expand,
      children: [
        // ── Backdrop ──────────────────────────────────────────────────────
        if (_phase == _Phase.unroll)
          FrameAnimationWidget(
            frames: _kUnrollFrames,
            fps: _kUnrollFps,
            loop: false,
            fit: BoxFit.cover,
            onComplete: _onUnrollComplete,
            placeholderColor: HexColors.parchment,
            placeholderLabel: 'Scroll',
          )
        else
          Image.asset(
            _kBackdrop,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: HexColors.parchment,
            ),
          ),

        // ── Parchment text ────────────────────────────────────────────────
        // Only shown once the scroll is open (not during the unroll).
        if (_phase != _Phase.unroll)
          Positioned.fromRect(
            rect: parchmentRect,
            child: _buildParchmentText(layout),
          ),

        // ── Book rise + fly (first visit only) ───────────────────────────
        if (_phase == _Phase.rising)
          BookFlyAnimation(
            stackSize: size,
            startAnchor: parchmentRect.center,
            bookSize: parchmentRect.width * 0.5,
            riseDuration: _kRiseDuration,
            flyDuration: _kFlyDuration,
            onCompleted: _onBookFlyCompleted,
          ),
      ],
    );
  }

  /// The scroll text inside the parchment, clipped and scrollable so no pixel
  /// draws on the surrounding scene (5.3, 5.4). During typing it is a
  /// [TypewriterText]; otherwise the full (translating) text.
  Widget _buildParchmentText(_Layout layout) {
    final style = TextStyle(
      color: HexColors.parchmentDark,
      fontSize: _scrollFontSize(layout),
      height: 1.4,
    );

    final Widget textChild;
    if (_phase == _Phase.typing) {
      textChild = TypewriterText(
        text: _typeText,
        charsPerSecond: _kTypeCps,
        controller: _typeController,
        style: style,
        textAlign: TextAlign.center,
        onFinished: _onTypingFinished,
      );
    } else {
      // Full text shown via the translating Text so it follows the language
      // on returning visits and after a skip. When data is unavailable the
      // source is empty, so the parchment renders with no text (5.5).
      textChild = Text(
        AcademyTexts.instance.scrollText,
        style: style,
        textAlign: TextAlign.center,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _onParchmentTap,
      child: ClipRect(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: Center(child: textChild),
        ),
      ),
    );
  }

  /// Skip button anchored to the top edge with a ≥44×44 tap target (4.1).
  /// Only visible while the scroll is unrolling or typing.
  Widget _buildSkipButton() {
    final visible = _phase == _Phase.unroll || _phase == _Phase.typing;
    if (!visible) return const SizedBox.shrink();

    return Positioned(
      top: 8,
      right: 8,
      child: SafeArea(
        child: Material(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: _onSkip,
            child: Container(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: const Text(
                'Skip',
                style: TextStyle(
                  color: HexColors.parchment,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Continue button below the scroll, ≥44×44 tap target (8.1). Shown only
  /// after the first overlay close (first visit) or immediately on a returning
  /// visit (8.3, 8.4).
  Widget _buildContinueButton(_Layout layout) {
    if (!_showContinue) return const SizedBox.shrink();

    return Positioned(
      left: 0,
      right: 0,
      bottom: 24,
      child: SafeArea(
        child: Center(
          child: Material(
            color: HexColors.orange,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: _onContinue,
              child: Container(
                constraints: const BoxConstraints(minWidth: 88, minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                child: const Text(
                  'Continue',
                  style: TextStyle(
                    color: HexColors.parchmentDark,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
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
