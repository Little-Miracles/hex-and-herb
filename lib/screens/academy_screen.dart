import 'dart:async';
import 'dart:math' as math;

import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/material.dart' hide Text;

import '../game/pause_controller.dart';
import '../data/academy_prefs.dart';
import '../data/academy_texts.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/language_state.dart';
import '../game/artifacts_state.dart';
import '../game/journal_state.dart';
import '../game/star_bank.dart';
import '../game/storeroom_state.dart';
import '../main.dart';
import '../services/translation_service.dart';
import '../theme.dart';
import '../widgets/bevel_button.dart';
import '../widgets/book_button.dart';
import '../widgets/book_fly_animation.dart';
import '../widgets/frame_animation.dart';
import '../widgets/panel_scale.dart';
import '../widgets/top_bar.dart';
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

/// How long the chimes take to fade out when the screen is left early (Bugfix
/// 2.3): Skip, Continue, or dispose.
const Duration _kMusicFade = Duration(milliseconds: 1500);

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
/// This is the paper body of the scroll (inside the wooden rollers), with a
/// margin so text stays on the paper. The same rect is shared by all four
/// layouts; _coverRect then clamps it to the visible (cover-cropped) image
/// area so text never lands on a roller or off-screen.
Rect _parchmentImageRect(_Layout layout) {
  return const Rect.fromLTRB(0.36, 0.25, 0.65, 0.74);
}

/// Scroll-text font size: a fraction of the parchment's width (15 px on the
/// 245 px wide parchment of a 390 px phone, at most 1.2 times that).
double _scrollFontSize(Rect parchment) =>
    PanelScale(parchment.width, reference: 245, maxScale: 1.2).px(15);

/// Maps an image-space [Rect] (fractions 0..1 of a *square* 1:1 backdrop) to a
/// screen-space [Rect] under [BoxFit.cover], matching exactly how the backdrop
/// is painted so the parchment stays glued to the picture (scene-layout.md §1).
Rect _coverRect(Rect imageFrac, Size screen) {
  // A square source scaled with cover fills the larger screen side; the
  // smaller side is centered and the overflow is cropped symmetrically.
  final double side =
      screen.width > screen.height ? screen.width : screen.height;
  final double dx = (screen.width - side) / 2; // ≤ 0 (crop) or 0
  final double dy = (screen.height - side) / 2;

  // Portion of the square image actually visible on the smaller screen side.
  final double visibleWFrac = screen.width / side; // ≤ 1
  final double visibleHFrac = screen.height / side; // ≤ 1
  const double margin = 0.01; // sit a touch inside the cropped edge
  final double visibleLeft = (1 - visibleWFrac) / 2 + margin;
  final double visibleRight = 1 - (1 - visibleWFrac) / 2 - margin;
  final double visibleTop = (1 - visibleHFrac) / 2 + margin;
  final double visibleBottom = 1 - (1 - visibleHFrac) / 2 - margin;

  // Clamp the rect to the visible band so no text is placed off-stage.
  double left = imageFrac.left.clamp(visibleLeft, visibleRight);
  double right = imageFrac.right.clamp(visibleLeft, visibleRight);
  double top = imageFrac.top.clamp(visibleTop, visibleBottom);
  double bottom = imageFrac.bottom.clamp(visibleTop, visibleBottom);

  // Guard against an inverted/empty rect if clamping collapses an axis.
  if (left >= right) {
    left = visibleLeft;
    right = visibleRight;
  }
  if (top >= bottom) {
    top = visibleTop;
    bottom = visibleBottom;
  }

  return Rect.fromLTRB(
    dx + left * side,
    dy + top * side,
    dx + right * side,
    dy + bottom * side,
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

/// The speech-bubble line shown beside the landed book. Author's text, copied
/// verbatim; never alter.
const String _kOpenBookLine = 'Open your book';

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

  /// The "Open your book" speech bubble beside the landed book, shown until the
  /// player first taps the book (Req 3).
  bool _showBubble = false;

  /// Whether the Academy page's persistent Continue button is shown. Becomes
  /// true the first time the book is opened, and immediately on a returning
  /// visit. Once true it stays true whether the book is open or closed
  /// (Bugfix 2.5, 2.7).
  bool _continueVisible = false;

  /// The shared [TopBar] lives in the root [Overlay] (not the Scaffold stack)
  /// so it floats above the book dialog's dim barrier and every control in it
  /// works while the book is open (layout addendum req 4). Owned here and
  /// removed in [dispose].
  OverlayEntry? _topBarEntry;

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
    StoreroomState.instance.addListener(_onSatchelChanged);
    StoreroomState.instance.goRequest.addListener(_onReadyToGo);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  /// False until the stage is ready to be seen (see [_revealStage]).
  bool _stageVisible = false;

  /// Shows the stage after two painted frames, so the backdrop is on screen
  /// before (or together with) the text.
  void _revealStage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _stageVisible = true);
      });
    });
  }

  /// True once Continue was pressed (see [dispose]).
  bool _leftViaContinue = false;

  @override
  void dispose() {
    StoreroomState.instance.removeListener(_onSatchelChanged);
    StoreroomState.instance.goRequest.removeListener(_onReadyToGo);
    if (_revisionListener != null) {
      TranslationService.instance.revision.removeListener(_revisionListener!);
    }
    _topBarEntry?.remove();
    _topBarEntry = null;
    // Fade the chimes out smoothly as we leave (Bugfix 2.3). The singleton
    // AudioService outlives this screen, so the ramp finishes safely.
    // Skip it after Continue: the music is already fading, and by the time
    // this screen is disposed the intro has started the footsteps — a second
    // fade here would silence the footsteps (manual fix, 5 Nov).
    if (!_leftViaContinue) AudioService.instance.fadeOut(_kMusicFade);
    super.dispose();
  }

  // ── Lifecycle ────────────────────────────────────────────────────────────

  Future<void> _initialize() async {
    await AcademyTexts.instance.load();
    await ArtifactsState.instance.load();
    await StoreroomState.instance.load();
    if (!mounted) return;
    await _precacheAssets();
    // Wait for the book fonts too, so the scroll text never flashes in a
    // fallback font on a black screen before the backdrop (manual fix, 5 Nov).
    GoogleFonts.cormorantGaramond();
    GoogleFonts.pirataOne();
    try {
      await GoogleFonts.pendingFonts().timeout(const Duration(seconds: 4));
    } catch (_) {/* show anyway */}
    if (!mounted) return;

    final completed = await AcademyPrefs.isCompleted();
    if (!mounted) return;

    // The shared top bar (globe + sound) is present from the start on every
    // visit; the book and Continue slots fill in as the flow progresses.
    _showTopBar();

    if (completed) {
      // Returning visit: everything is already in the satchel.
      ArtifactsState.instance.collectAllGathered();
      StoreroomState.instance.solve();
      // A returning visit asks nothing: Continue is the way out at once.
      StoreroomState.instance.readyDeclined = true;
      _enterReturningVisit();
    } else {
      StoreroomState.instance.reset();
      ArtifactsState.instance.gatherMode = true;
      setState(() => _phase = _Phase.unroll);
      _startRustle();
    }
    _revealStage();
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
  /// already in the corner (no fly, no rustle). Continue now lives inside the
  /// book overlay, so there is no bar and no auto-navigation.
  void _enterReturningVisit() {
    _typeText = AcademyTexts.instance.scrollText;
    _fullyShown = true;
    setState(() {
      _phase = _Phase.returning;
      _bookInCorner = true;
      _continueVisible = true; // Bugfix 2.7: Continue shown immediately
    });
    _refreshTopBar();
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
    // Play the chimes once to their natural end (Bugfix 2.1); not looped.
    AudioService.instance.playOnce(_kChimesSound, _audioState!).ignore();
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
    // Bugfix 2.2: do NOT stop the chimes here. The music keeps playing to its
    // natural end while the book flies and the player opens the book; it is
    // only faded out on Continue or when leaving the screen.
    if (!mounted) return;
    _fullyShown = true;
    setState(() => _phase = _Phase.rising);
  }

  void _onBookFlyCompleted() {
    if (!mounted) return;
    // Landing counts as the Academy being seen; markCompleted is idempotent
    // and the overlay close also persists it (Req 2).
    AcademyPrefs.markCompleted();
    // The starting stars: the Academy trusts the apprentice with 20 for the
    // night, so a mistake costs something from the very first minute. Paid
    // once (the journal keeps one entry).
    JournalState.instance.complete('academy_trust');
    // The stars kept from the last journey come along (27 Nov).
    StarBank.instance.load().then((n) {
      if (n > 0) {
        JournalState.instance.record(StarBank.entryId,
            text: 'Stars kept from your last journey', points: n);
      }
    }).ignore();
    // The first task, so the book says what to do next (the satchel lives on
    // the Artifacts page). No points of its own: the items pay.
    if (!StoreroomState.instance.canContinue) {
      JournalState.instance.open('pack_satchel');
    }
    setState(() {
      _phase = _Phase.idle;
      _bookInCorner = true;
      _showBubble = true; // "Open your book" until the first tap (Req 3)
    });
    _refreshTopBar();
  }

  // ── Skip & fast-forward ─────────────────────────────────────────────────────

  /// Skip button: jump straight to the open-scroll end state with full text
  /// (4.2). Stops the chimes/rustle first so no two sounds overlap (4.4).
  Future<void> _onSkip() async {
    if (_fullyShown) return; // 4.5 ignore once fully shown
    // Fade any current sound (rustle/chimes) out smoothly (Bugfix 2.3).
    await AudioService.instance.fadeOut(_kMusicFade);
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

  // ── Top bar (owned by the Academy page, floats above the book dialog) ───

  /// Inserts the single shared [TopBar] into the root [Overlay] so it floats
  /// above the book dialog's dim barrier and every control in it (globe,
  /// sound, book, Continue) stays tappable while the book is open (layout
  /// addendum req 4). Idempotent.
  void _showTopBar() {
    if (_topBarEntry != null) return;
    final OverlayState overlay = Overlay.of(context, rootOverlay: true);
    // Fade the bar together with this page's route transition, so it never
    // flashes over a black screen while the page slides in or out
    // (manual fix, 5 Nov).
    final Animation<double> routeAnim =
        ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    _topBarEntry = OverlayEntry(
      builder: (_) => FadeTransition(
        opacity: routeAnim,
        child: _buildTopBar(),
      ),
    );
    overlay.insert(_topBarEntry!);
  }

  /// The top bar's book button + optional Continue, rebuilt whenever the
  /// Academy state changes.
  Widget _buildTopBar() {
    return TopBar(
      continueSlot:
          _continueVisible ? _AcademyContinue(onPressed: _onContinue) : null,
      bookButton: _bookInCorner
          ? BookButton(onFirstTap: _onBookFirstTap, onOpen: _onBookOpen)
          : null,
    );
  }

  /// Rebuilds the overlay-hosted top bar after a state change.
  void _refreshTopBar() => _topBarEntry?.markNeedsBuild();

  /// When the book opens, the dialog route is pushed above the overlay. Move
  /// the top bar back on top (after the dialog is inserted) so the whole bar
  /// stays visible and tappable above the dim barrier (layout addendum req 4).
  void _onBookOpen() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _bringBarToFront());
  }

  void _bringBarToFront() {
    final OverlayEntry? entry = _topBarEntry;
    if (entry == null || !mounted) return;
    entry.remove();
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  /// Called the first time the player opens the book (Bugfix 2.5): reveal the
  /// persistent Continue button and keep it from then on.
  void _onBookFirstTap() {
    if (_showBubble) setState(() => _showBubble = false);
  }

  /// Continue shows only while the satchel is packed and the player has
  /// answered "Not yet" to the storeroom's question. It goes away again if
  /// the satchel is no longer packed.
  void _onSatchelChanged() {
    if (!mounted) return;
    final packed = StoreroomState.instance.canContinue;
    if (packed) JournalState.instance.complete('pack_satchel');
    // The two exits take turns (14 Nov): first the storeroom's "ready?"
    // question; Continue shows only after "Not yet".
    final ok = packed && StoreroomState.instance.readyDeclined;
    if (ok == _continueVisible) return;
    setState(() => _continueVisible = ok);
    _refreshTopBar();
  }

  /// "Yes, let's go!" in the storeroom: the same as Continue.
  void _onReadyToGo() {
    if (StoreroomState.instance.canContinue) _onContinue();
  }

  /// Continue (Bugfix 2.8): close the book if open, save the completed flag,
  /// fade the music out, then go to the intro.
  void _onContinue() {
    if (!mounted) return;
    // Close every window on top (the storeroom may lie over the book): a
    // plain close popped only the storeroom, and the book stayed "open", so
    // it could not be opened again at the crossroads (14 Nov).
    Navigator.of(context, rootNavigator: true)
        .popUntil((route) => route is! PopupRoute);
    AcademyPrefs.markCompleted();
    ArtifactsState.instance.gatherMode = false;
    _leftViaContinue = true;
    AudioService.instance.fadeOut(_kMusicFade);
    _topBarEntry?.remove();
    _topBarEntry = null;
    Navigator.pushReplacementNamed(context, Routes.intro);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    _audioState = AudioStateScope.of(context);
    _languageState = LanguageScope.of(context);

    if (_phase == _Phase.loading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      // The whole stage fades in once, after the backdrop and fonts are ready
      // and two frames have been painted (manual fix, 5 Nov).
      body: AnimatedOpacity(
        opacity: _stageVisible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 300),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            final layout = _layoutFor(size.width / size.height);

            return Stack(
              fit: StackFit.expand,
              children: [
                _buildStage(size, layout),
                _buildSkipButton(),
                // The globe, sound, book and Continue all live in the shared
                // TopBar, which the Academy screen hosts in the root overlay so
                // it floats above the book dialog (layout addendum). Only the
                // "Open your book" bubble (pointing up at the book slot) sits on
                // the stage here.
                if (_showBubble) _buildSpeechBubble(size),
              ],
            );
          },
        ),
      ),
    );
  }

  /// The theatre stage: the square backdrop (unroll frames during the unroll,
  /// the open scroll otherwise) plus the parchment text and the flying book.
  /// Centre of the book slot in the top bar, in stack-local coordinates: the
  /// right end of the bar, vertically centred on the bar body below the safe
  /// inset. The book flies UP here and the "Open your book" bubble hangs just
  /// below it (layout addendum req 2).
  Offset _bookSlotCenter(Size size) {
    final double safeTop = MediaQuery.of(context).padding.top;
    final double y = safeTop + TopBar.barHeight / 2;
    final double x = size.width - 32; // near the right edge, inside the bar
    return Offset(x, y);
  }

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
            child: _buildParchmentText(parchmentRect),
          ),

        // ── Book rise + fly (first visit only) ───────────────────────────
        if (_phase == _Phase.rising)
          BookFlyAnimation(
            stackSize: size,
            startAnchor: parchmentRect.center,
            bookSize: parchmentRect.width * 0.5,
            target: _bookSlotCenter(size), // fly UP to the top-bar book slot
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
  Widget _buildParchmentText(Rect parchment) {
    final style = HexColors.inkText(
      fontSize: _scrollFontSize(parchment),
      fontWeight: FontWeight.w600,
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
          padding: EdgeInsets.all(parchment.width * 0.033),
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

  /// The "Open your book" speech bubble, placed just BELOW the top-bar book
  /// slot so its tail points UP at the book button (layout addendum req 2).
  /// Removed on the first tap of the book.
  Widget _buildSpeechBubble(Size size) {
    final Offset slot = _bookSlotCenter(size);
    final parchment = _coverRect(
        _parchmentImageRect(_layoutFor(size.width / size.height)), size);
    final s = PanelScale(size.width, reference: 390, maxScale: 1.2);
    // Hang the bubble just under the bar, its right edge near the book slot.
    return Positioned(
      top: slot.dy + TopBar.barHeight / 2 + 6,
      right: s.px(12),
      child: _SpeechBubble(
        text: _kOpenBookLine,
        fontSize: _scrollFontSize(parchment),
        scale: s,
      ),
    );
  }
}

/// A parchment speech bubble with a small tail pointing UP toward the top-bar
/// book button. Dark readable ink on parchment, in the dialogue.md style.
class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble(
      {required this.text, required this.fontSize, required this.scale});

  final String text;
  final double fontSize;
  final PanelScale scale;

  @override
  Widget build(BuildContext context) {
    final s = scale;
    return CustomPaint(
      painter: _BubbleTailPainter(s.px(18), s.px(14)),
      child: Container(
        constraints: BoxConstraints(maxWidth: s.px(220)),
        margin: EdgeInsets.only(top: s.px(14)), // room for the upward tail
        padding:
            EdgeInsets.symmetric(horizontal: s.px(16), vertical: s.px(10)),
        decoration: BoxDecoration(
          color: HexColors.parchment,
          borderRadius: BorderRadius.circular(s.px(12)),
          border: Border.all(color: HexColors.parchmentDark, width: 1.5),
          boxShadow: const [
            BoxShadow(
                color: Colors.black38, blurRadius: 8, offset: Offset(0, 2)),
          ],
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: HexColors.inkText(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Paints the little triangular tail rising from the TOP-right of the bubble,
/// pointing up toward the top-bar book button.
class _BubbleTailPainter extends CustomPainter {
  _BubbleTailPainter(this.tailW, this.tailH);

  final double tailW;
  final double tailH;

  @override
  void paint(Canvas canvas, Size size) {
    final double baseY = tailH; // the body starts below the tail
    final double x = size.width * 0.72; // toward the right, toward the book

    final fill = Paint()..color = HexColors.parchment;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = HexColors.parchmentDark;

    final path = Path()
      ..moveTo(x, baseY)
      ..lineTo(x + tailW, baseY)
      ..lineTo(x + tailW * 0.3, 0)
      ..close();

    canvas.drawPath(path, fill);
    // Only the two slanted sides get the border (the base sits under the body).
    final border = Path()
      ..moveTo(x + tailW, baseY)
      ..lineTo(x + tailW * 0.3, 0)
      ..lineTo(x, baseY);
    canvas.drawPath(border, stroke);
  }

  @override
  bool shouldRepaint(covariant _BubbleTailPainter oldDelegate) =>
      oldDelegate.tailW != tailW || oldDelegate.tailH != tailH;
}

/// The Academy page's persistent Continue button (Bugfix Fix 3 + layout
/// addendum): a compact [BevelButton] (same style as the title Play — black,
/// silver bevel, pulsing glow) sitting in the top bar to the LEFT of the book
/// button, wrapped in a small horizontal "wiggle".
///
/// When it first appears it shakes a few times (~400 ms) and repeats the
/// wiggle every ~4 seconds until pressed (Bugfix 2.9). It renders inline in
/// the shared [TopBar], which the Academy screen hosts in the root overlay so
/// it stays tappable whether the book is open or closed.
class _AcademyContinue extends StatefulWidget {
  const _AcademyContinue({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_AcademyContinue> createState() => _AcademyContinueState();
}

class _AcademyContinueState extends State<_AcademyContinue>
    with SingleTickerProviderStateMixin {
  /// One shake burst: a few quick left-right shakes over ~400 ms (Bugfix 2.9).
  static const Duration _wiggleDuration = Duration(milliseconds: 400);

  /// Re-run the wiggle on this cadence until pressed (Bugfix 2.9).
  static const Duration _wigglePeriod = Duration(seconds: 4);

  /// Peak horizontal shake, in logical pixels.
  static const double _wiggleAmplitude = 6.0;

  late final AnimationController _wiggle;
  Timer? _repeat;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _wiggle = AnimationController(vsync: this, duration: _wiggleDuration);
    // Wiggle once as soon as it appears, then every ~4 s until pressed.
    WidgetsBinding.instance.addPostFrameCallback((_) => _runWiggle());
    _repeat = PausableTimer.periodic(_wigglePeriod, (_) => _runWiggle());
  }

  void _runWiggle() {
    if (_pressed || !mounted) return;
    _wiggle.forward(from: 0.0);
  }

  @override
  void dispose() {
    _repeat?.cancel();
    _wiggle.dispose();
    super.dispose();
  }

  void _onPressed() {
    _pressed = true;
    _repeat?.cancel();
    widget.onPressed();
  }

  /// A decaying left-right shake: sin wave over three half-cycles, scaled down
  /// by (1 - t) so it settles back to centre.
  double _offsetFor(double t) {
    final double decay = 1.0 - t;
    return math.sin(t * math.pi * 6) * _wiggleAmplitude * decay;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _wiggle,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(_offsetFor(_wiggle.value), 0),
          child: child,
        );
      },
      child: BevelButton(
        label: 'Continue',
        compact: true,
        onPressed: _onPressed,
      ),
    );
  }
}
