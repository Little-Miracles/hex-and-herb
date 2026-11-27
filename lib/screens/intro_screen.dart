// The async story checks `mounted` and `_skipped` (see `_go`) before every
// use of `context`; the lint cannot see through that helper.
// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/scheduler.dart';

import '../game/pause_controller.dart';
import '../data/image_anchors.dart';
import '../data/story_data.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/journal_state.dart';
import '../game/frame_cache.dart';
import '../game/artifacts_state.dart';
import '../game/spell_game.dart';
import '../game/storeroom_state.dart';
import '../game/spell_progress.dart';
import '../game/voice_service.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/book_button.dart';
import '../widgets/candle_timer.dart';
import '../widgets/cover_frames.dart';
import '../widgets/dialogue_label.dart';
import '../widgets/glow_prints.dart';
import '../widgets/panel_scale.dart';
import '../widgets/wick_flame.dart';
import '../widgets/intro_effects.dart';
import '../widgets/sparkle_burst.dart';
import '../widgets/spell_help.dart';
import '../widgets/satchel_pick.dart';
import '../widgets/satchel_button.dart';
import '../widgets/spell_plaques.dart';
import '../widgets/story_bubble.dart';
import '../widgets/top_bar.dart';
import '../widgets/tr_text.dart';
import 'crossroads_screen.dart';
import '../game/points_rules.dart';

// ── Firefly data ─────────────────────────────────────────────────────────────
const List<_FireflyDef> _kFireflies = [
  _FireflyDef(
      bx: 0.12, by: 0.30, ax: 0.06, ay: 0.04, fx: 1.0, fy: 1.3, phase: 0.00),
  _FireflyDef(
      bx: 0.28, by: 0.55, ax: 0.04, ay: 0.07, fx: 0.7, fy: 1.1, phase: 0.17),
  _FireflyDef(
      bx: 0.55, by: 0.20, ax: 0.05, ay: 0.05, fx: 1.4, fy: 0.9, phase: 0.33),
  _FireflyDef(
      bx: 0.70, by: 0.65, ax: 0.07, ay: 0.03, fx: 0.9, fy: 1.5, phase: 0.50),
  _FireflyDef(
      bx: 0.85, by: 0.40, ax: 0.04, ay: 0.06, fx: 1.2, fy: 0.8, phase: 0.67),
  _FireflyDef(
      bx: 0.42, by: 0.75, ax: 0.06, ay: 0.04, fx: 0.8, fy: 1.2, phase: 0.83),
];

@immutable
class _FireflyDef {
  const _FireflyDef({
    required this.bx,
    required this.by,
    required this.ax,
    required this.ay,
    required this.fx,
    required this.fy,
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

// ── Glowing footprints ───────────────────────────────────────────────────────
/// The eight step times (seconds) of footsteps.mp3, so a footprint appears on
/// each step even when the sound is muted. Mirrors STEP_TIMES in
/// tool/make_footsteps.py.
const List<double> _kStepTimesMs = [
  200,
  720,
  1240,
  1760,
  2280,
  2800,
  3320,
  3840,
];

/// Perspective + timing constants for the footprint trail.
const double _kFootVanishX = 0.50; // vanishing point, fraction of width
const double _kFootVanishY = 0.42; // vanishing point, fraction of height
const double _kFootStartY = 0.90; // first print, fraction of height
const double _kFootStartSize = 0.14; // first print height, fraction of height
const double _kFootStartSide = 0.14; // first lateral offset, fraction of width
const double _kFootShrink = 0.78; // each next print is 0.78x the previous
const double _kFootFadeInMs = 150.0; // quick fade in
const double _kFootFadeOutMs = 1600.0; // slow fade out

/// Steps of the intro story. Each step preloads its frames before it starts.
enum IntroStep {
  darkness, // black screen, footsteps, glowing footprints, owl
  ghost, // the ghost flies in, loops and flies away into the footprints
  ripples, // a drop falls; rings clear the dark until the crossroads shows
  arrival, // the player speaks
  candle, // hands lift the candle; the player taps it to light it
  spell, // the candle spell game
  veil, // the scene folds like an accordion
  cards, // the Dragon and the Forest Keeper play cards (loop)
  party, // they jump up and wave
  noticed, // Dragon and Forest Keeper speak
  hands, // the player lifts the book and speaks
  yagaFly, // Baba Yaga cackles across the moonlit sky
  tablecloth, // the book falls, Baba Yaga's tablecloth drops on the stump
}

const String _kWake1 = '$kCrossroadsDir/crossroads_wake_01.webp';

/// Cinematic intro: darkness, ghost guide, ripples, the spell game, the veil,
/// the card players, the tablecloth, then the crossroads.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _BubbleRequest {
  _BubbleRequest(this.id, this.speaker, this.text, this.done, this.key);
  final int id;
  final String speaker;
  final String key;
  final String text;
  final Completer<void> done;
}

class _IntroScreenState extends State<IntroScreen>
    with TickerProviderStateMixin {
  IntroStep _step = IntroStep.darkness;

  late final AnimationController _ambient; // repeating 4 s: fireflies, float
  late final AnimationController _flicker; // repeating 1 s: candle flame
  late final AnimationController _owlBlink;
  late final Animation<double> _owlOpacity;
  late final AnimationController _footsteps; // darkness clock, 5000 ms
  late final AnimationController _ghost; // 2.2 s
  late final AnimationController _ripple; // 3 s
  late final AnimationController _veil; // 2.5 s
  late final AnimationController _handsRise; // 1.2 s
  late final AnimationController _handsDrop; // 0.9 s
  late final AnimationController _yagaFade; // 0.3 s
  late final AnimationController _clothFade; // 0.3 s
  late final AnimationController _candleRise; // 1.2 s
  late final AnimationController _candleLower; // 0.9 s
  late final AnimationController _flash; // 0.6 s, sparkle on lighting
  late final AnimationController _shake; // 0.45 s, wrong tap
  late final Ticker _candleTicker;

  Timer? _owlShowTimer;
  Timer? _frameTimer;
  Timer? _wrongTimer;

  AudioState? _audioState;
  int _oldCacheBytes = 0;
  bool _skipped = false;

  // Preloading (one future per step, started a step ahead).
  Future<void>? _ghostPre;
  Future<void>? _wakePre;
  Future<void>? _playersPre;
  Future<void>? _partyPre;
  Future<void>? _yagaPre;
  Future<void>? _clothPre;

  // Speech bubble.
  final List<_BubbleRequest> _bubbles = [];
  int _bubbleId = 0;

  // Spell game.
  SpellGame? _game;
  final ValueNotifier<double> _candle = ValueNotifier<double>(1);
  final ValueNotifier<int> _wakeFrame = ValueNotifier<int>(1);
  int _wakeTarget = 1;
  int? _wrongIndex;
  bool _burning = false;
  bool _loading = false;
  bool _wakeReady = false;
  bool _candleLit = false; // the flame on the hands' candle
  bool _hintShown = false; // "Tap the candle"
  bool _banner = false; // spell hint banner
  Timer? _bannerTimer;
  Completer<void>? _candleTapped;

  /// Finding the candle in the satchel (14 Nov): the goal line at the
  /// bottom, the "found" signal and the idle reminder.
  String? _goal;
  Completer<void>? _candleFound;
  Timer? _satchelIdle;

  /// The spell from the satchel (14 Nov): true once the player tapped any
  /// plaque; the hint comes after 3 quiet seconds; the scroll is taken out
  /// of the satchel instead of lying on screen.
  bool _spellStarted = false;
  Timer? _spellHint;

  /// True when the satchel was packed in the Academy: the candle and the
  /// spell come out of it. False (the intro opened directly): the old way.
  bool get _fromSatchel {
    final st = StoreroomState.instance;
    return st.loaded && st.canContinue;
  }

  Duration _lastTick = Duration.zero;
  Completer<void>? _spellWon;
  int _wrongStreak = 0; // wrong taps in a row
  bool _scrollOpen = false; // the spell help panel
  bool _scrollPulse = false; // the scroll button pulses until tapped

  bool get _go => mounted && !_skipped;

  @override
  void initState() {
    super.initState();

    _ambient = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 4000))
      ..repeat();
    _flicker = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1000))
      ..repeat();
    _owlBlink = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 950));
    _owlOpacity = _kOwlOpacity.animate(_owlBlink);
    _footsteps = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 5000));
    _ghost = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2200));
    _ripple = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 3000));
    _veil = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2500));
    _handsRise = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200));
    _handsDrop = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _yagaFade = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300));
    _clothFade = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300));
    _candleRise = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200));
    _candleLower = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _flash = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _shake = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 450));
    _candleTicker = createTicker(_onCandleTick);

    // Many 1024 px frames are alive during the spell: allow a bigger cache for
    // the length of the intro (frames are evicted again step by step).
    final cache = PaintingBinding.instance.imageCache;
    _oldCacheBytes = cache.maximumSizeBytes;
    cache.maximumSizeBytes = 400 * 1024 * 1024;

    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _audioState = AudioStateScope.of(context);
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  void _sound(String name) {
    final state = _audioState;
    if (state == null || !_go) return;
    AudioService.instance.play('assets/audio/$name.mp3', state).ignore();
  }

  Future<void> _wait(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// A short calm pause between story steps (length is data).
  Future<void> _pause(String key) => _wait(StoryData.instance.pauseMs(key));

  Future<void> _play(AnimationController c) async {
    try {
      await c.forward(from: 0).orCancel;
    } on TickerCanceled {
      // Disposed (skip or leaving): the caller checks _go.
    }
  }

  void _enter(IntroStep step) {
    if (!_go) return;
    setState(() => _step = step);
  }

  Future<void> _say(String speaker, String key) async {
    if (!_go) return;
    final done = Completer<void>();
    setState(() => _bubbles.add(_BubbleRequest(
        ++_bubbleId, speaker, StoryData.instance.line(key), done, key)));
    await done.future;
    if (_go) await _wait(150);
  }

  void _bubbleClosed(_BubbleRequest request) {
    if (!mounted || !_bubbles.any((b) => b.id == request.id)) return;
    setState(() => _bubbles.removeWhere((b) => b.id == request.id));
    if (!request.done.isCompleted) request.done.complete();
  }

  // ── The story ──────────────────────────────────────────────────────────────

  Future<void> _run() async {
    await StoryData.instance.load();
    await VoiceService.instance.load();
    // Normally collected in the Academy; keeps the spell in the satchel if the
    // intro is opened directly.
    await ArtifactsState.instance.load();
    await ImageAnchors.instance.load();
    ArtifactsState.instance.collectAllGathered();
    if (!_go) return;

    // Start loading the ghost while the player walks in the dark.
    _ghostPre =
        preloadFrames(context, [...kGhostFrames, _kWake1, kHandsCandle]);
    _wakePre = _ghostPre!.then((_) {
      if (!mounted || _skipped) return null;
      return preloadFrames(context, kWakeFrames);
    }).then((_) => _wakeReady = true);

    // 1. Darkness, footsteps, footprints, owl: unchanged.
    _sound('footsteps');
    _footsteps.forward(from: 0.0);
    _owlShowTimer = PausableTimer(const Duration(milliseconds: 2150), () {
      if (_go) _owlBlink.forward(from: 0.0);
    });
    await _wait(5000);
    if (!_go) return;
    JournalState.instance.complete('forest_walk');

    // 2. Ghost guide.
    await _ghostPre;
    if (!_go) return;
    _enter(IntroStep.ghost);
    _sound('ghost_whoosh');
    await _play(_ghost);
    if (!_go) return;

    // 3. Drop and ripples.
    _enter(IntroStep.ripples);
    _sound('drop_ripple');
    await _play(_ripple);
    if (!_go) return;
    JournalState.instance.complete('crossroads_reached');
    await _pause('after_ripples');
    if (!_go) return;

    // 4. The player speaks.
    _enter(IntroStep.arrival);
    await _say('player', 'player_arrival');
    if (!_go) return;
    await _say('player', 'player_dark');
    if (!_go) return;

    // 4a. Too dark: the player takes the candle out of the satchel.
    await _findCandle();
    if (!_go) return;
    await _pause('before_candle');
    if (!_go) return;

    // 4b. The player's turn: light the candle (the timer starts only then).
    await _lightCandle();
    if (!_go) return;

    // 5. The spell game.
    await _runSpell();
    if (!_go) return;
    await _pause('after_spell');
    if (!_go) return;

    // 6. The veil folds.
    _enter(IntroStep.veil);
    _sound('veil_shimmer');
    _partyPre = _playersPre!.then((_) {
      if (!mounted || _skipped) return null;
      return preloadFrames(context, kPartyFrames);
    });
    await _play(_veil);
    if (!_go) return;
    _enter(IntroStep.cards);
    _sound('cards_shuffle');
    _yagaPre = _partyPre!.then((_) {
      if (!mounted || _skipped) return null;
      return preloadFrames(context, [kHandsBook, ...kYagaFlyFrames]);
    });
    await _wait(2800);
    await _partyPre;
    if (!_go) return;
    await _pause('before_notice');
    if (!_go) return;

    // 7. Noticed: they jump up and wave, then speak.
    final partyDone = Completer<void>();
    _partyDone = partyDone;
    _enter(IntroStep.party);
    await partyDone.future;
    if (!_go) return;
    await _pause('after_notice');
    if (!_go) return;
    evictFrames([...kPlayersFrames.take(29), ...kPartyFrames.take(29)]);
    _enter(IntroStep.noticed);
    await _say('dragon', 'dragon_noticed');
    await _say('keeper', 'keeper_noticed');
    await _yagaPre;
    if (!_go) return;
    _enter(IntroStep.hands);
    await _play(_handsRise);
    await _say('player_hands', 'player_apprentice_1');
    await _say('player_hands', 'player_apprentice_2');
    if (!_go) return;

    // 8. Baba Yaga's tablecloth: the book falls, the cloth drops.
    await _play(_handsDrop);
    if (!_go) return;

    // 7b. Baba Yaga flies across the sky, cackling; the cloth loads meanwhile.
    _clothPre = preloadFrames(context, kTableclothFrames);
    await _flyYaga();
    if (!_go) return;
    await _clothPre;
    if (!_go) return;
    final clothDone = Completer<void>();
    _clothDone = clothDone;
    _clothFade.forward(from: 0.0);
    _enter(IntroStep.tablecloth);
    await clothDone.future;
    await _say('keeper_close', 'keeper_tablecloth');
    if (!_go) return;

    // 9. The camera pulls back to the whole crossroads.
    _goCrossroads(zoom: true);
  }

  Future<void> _flyYaga() async {
    final flown = Completer<void>();
    _yagaDone = flown;
    _yagaFade.value = 0;
    _enter(IntroStep.yagaFly);
    // The 7 s sound (cackle, then whooshes and wind) matches the 42 frames at
    // 6 fps; its own tail fades out at the end.
    _sound('yaga_fly');
    _yagaFade.forward();
    await flown.future;
    if (!_go) return;
    // If the flight ran longer or shorter than the sound, it fades out
    // together with her (a no-op when the sound has ended already).
    AudioService.instance
        .fadeOut(_yagaFade.duration ?? const Duration(milliseconds: 300))
        .ignore();
    try {
      await _yagaFade.reverse().orCancel;
    } on TickerCanceled {
      return;
    }
    evictFrames(kYagaFlyFrames);
  }

  Completer<void>? _yagaDone;
  Completer<void>? _partyDone;
  Completer<void>? _clothDone;

  // ── Taking the candle out of the satchel ──────────────────────────────────

  /// The crossroads are dark: the goal line asks what will light the way,
  /// the satchel in the top bar glows, and after 6 quiet seconds the
  /// apprentice wonders aloud. Only the candle ends the step; any other
  /// thing costs a point. Skipped when nothing was packed (the intro opened
  /// directly).
  Future<void> _findCandle() async {
    final st = StoreroomState.instance;
    await st.load();
    if (!_go || !st.canContinue || !st.isInSatchel('candle')) return;
    final found = Completer<void>();
    _candleFound = found;
    setState(() => _goal = StoryData.instance.line('goal_satchel'));
    SatchelButton.takeOver.value = _openSatchel;
    _satchelIdle = PausableTimer(const Duration(seconds: 6), () {
      if (_go && !found.isCompleted) _say('player', 'satchel_idle');
    });
    await found.future;
    _satchelIdle?.cancel();
    SatchelButton.takeOver.value = null;
    if (mounted) setState(() => _goal = null);
  }

  void _openSatchel() {
    final story = StoryData.instance;
    showSatchelPick(
      context,
      title: story.line('satchel_title'),
      onPick: (id) {
        if (id == 'candle') {
          JournalState.instance
              .record('found_candle',
                  text: 'Found the candle', points: PointsRules.introRightItem);
          final found = _candleFound;
          if (found != null && !found.isCompleted) found.complete();
          return null;
        }
        // One action, one number (27 Nov): the right item +5, a wrong -5.
        JournalState.instance
            .deduct(PointsRules.introWrongItem, reason: 'Wrong item');
        final label = StoreroomState.instance.itemById(id)?.label ?? '';
        return '$label — ${story.line('satchel_wrong')}';
      },
    );
  }

  // ── Lighting the candle ────────────────────────────────────────────────────

  Future<void> _lightCandle() async {
    final tapped = Completer<void>();
    _candleTapped = tapped;
    _enter(IntroStep.candle);
    await _play(_candleRise);
    if (!_go) return;
    setState(() => _hintShown = true);
    await tapped.future;
    if (!_go) return;
    await _wait(900); // enjoy the flame
    if (!_go) return;
    setState(() => _hintShown = false);
    await _play(_candleLower);
  }

  void _onCandleTap() {
    final tapped = _candleTapped;
    if (_step != IntroStep.candle || !_hintShown || _candleLit) return;
    setState(() => _candleLit = true);
    JournalState.instance
        .record('candle_lit',
            text: 'Lit the candle', points: PointsRules.candleLit);
    JournalState.instance
        .open('spell'); // the task appears when the candle is lit
    _flash.forward(from: 0.0);
    if (tapped != null && !tapped.isCompleted) tapped.complete();
  }

  // ── The spell game ─────────────────────────────────────────────────────────

  Future<void> _runSpell() async {
    final story = StoryData.instance;
    final game = SpellGame(lines: story.spellLines, decoyPool: story.decoys);
    _game = game;
    SpellProgress.instance.attempts = game.attempt;

    if (!_wakeReady) {
      setState(() => _loading = true);
      await _wakePre;
      if (!_go) return;
      setState(() => _loading = false);
    }

    _wakeFrame.value = 1;
    _wakeTarget = 1;
    _candle.value = 1;
    _spellWon = Completer<void>();
    game.light(); // the candle was lit: the timer starts now
    _enter(IntroStep.spell);
    setState(() => _banner = true);
    _bannerTimer = PausableTimer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _banner = false);
    });
    _spellStarted = false;
    if (_fromSatchel) {
      _spellHint = PausableTimer(const Duration(seconds: 3), () {
        if (_go && !_spellStarted) _remindSpell();
      });
    }
    _lastTick = Duration.zero;
    _candleTicker.start();
    _frameTimer = PausableTimer.periodic(
        const Duration(milliseconds: 125), (_) => _stepWakeFrame());

    await _spellWon!.future;
    _spellHint?.cancel();
    if (SatchelButton.takeOver.value == _openSatchelForSpell) {
      SatchelButton.takeOver.value = null;
    }
    if (!mounted || _skipped) return;

    // Hold the red moon for a moment while the next scene loads.
    evictFrames(kWakeFrames.take(39));
    _playersPre = preloadFrames(context, kPlayersFrames);
    await _wait(1800);
    await _playersPre;
    _frameTimer?.cancel();
    _candleTicker.stop();
  }

  /// Moves the shown crossroads frame toward the target, 8 frames a second
  /// (faster after the candle went out, so the rewind stays short).
  void _stepWakeFrame() {
    if (!mounted) return;
    final diff = _wakeTarget - _wakeFrame.value;
    if (diff == 0) return;
    final step = math.max(1, diff.abs() ~/ 8);
    _wakeFrame.value += diff.sign * math.min(step, diff.abs());
  }

  void _onCandleTick(Duration elapsed) {
    final game = _game;
    if (game == null || _burning) return;
    final dt = (elapsed - _lastTick).inMilliseconds;
    _lastTick = elapsed;
    game.tick(dt);
    _candle.value = game.candleFraction;
    if (game.burnedOut) _onBurnout();
  }

  void _onPlaque(int index) {
    final game = _game;
    if (game == null || _burning || _step != IntroStep.spell) return;
    _spellStarted = true;
    _spellHint?.cancel();
    switch (game.tap(index)) {
      case SpellTap.correct:
        _wrongStreak = 0;
        _sound('spell_line_${game.progress}');
        _wakeTarget = game.frameIndex;
        _candle.value = game.candleFraction;
        setState(() {});
        if (game.won && !(_spellWon?.isCompleted ?? true)) {
          // 30 / 20 / 10 points for the first / second / later try.
          JournalState.instance.complete('spell', attempt: game.attempt);
          setState(() {
            _scrollOpen = false;
            _scrollPulse = false;
          });
          _dismissBubble();
          _spellWon!.complete();
        }
      case SpellTap.wrong:
        _sound('spell_wrong');
        _wakeTarget = game.frameIndex;
        _candle.value = game.candleFraction;
        _wrongTimer?.cancel();
        _shake.forward(from: 0.0);
        setState(() => _wrongIndex = index);
        _wrongTimer = PausableTimer(const Duration(milliseconds: 450), () {
          if (mounted) setState(() => _wrongIndex = null);
        });
        // A wrong word costs a point (provisional, 14 Nov).
        JournalState.instance.deduct(1, reason: 'Wrong word');
        if (game.burnedOut) _onBurnout();
        _onWrongTap();
      case SpellTap.ignored:
        break;
    }
  }

  /// After two wrong taps in a row the player remembers the spell is in the
  /// satchel; the scroll button pulses until it is tapped.
  void _onWrongTap() {
    _wrongStreak++;
    if (_wrongStreak < 2) return;
    _wrongStreak = 0;
    if (_fromSatchel) {
      SatchelButton.takeOver.value = _openSatchelForSpell;
    } else {
      setState(() => _scrollPulse = true);
    }
    if (_bubbles.isEmpty) {
      _say('player_spell', 'forgot_words').ignore();
    }
  }

  /// Nothing tapped for 3 s: the apprentice wonders where the spell is
  /// written, and the satchel glows.
  void _remindSpell() {
    SatchelButton.takeOver.value = _openSatchelForSpell;
    if (_bubbles.isEmpty) _say('player_spell', 'spell_hint').ignore();
  }

  /// The satchel during the spell: taking the scroll out is the right move,
  /// like the candle: +5 the first time, then free; any other thing costs a
  /// point. Points are provisional (14 Nov).
  void _openSatchelForSpell() {
    final story = StoryData.instance;
    showSatchelPick(
      context,
      title: story.line('spell_satchel_title'),
      onPick: (id) {
        if (id == 'crossroads_spell') {
          JournalState.instance
              .record('found_spell',
                  text: 'Found the spell', points: PointsRules.introRightItem);
          if (mounted) setState(() => _scrollOpen = true);
          return null;
        }
        JournalState.instance
            .deduct(PointsRules.introWrongItem, reason: 'Wrong item');
        if (id == 'scroll_2') return story.line('spell_satchel_scroll_2');
        final label = StoreroomState.instance.itemById(id)?.label ?? '';
        return '$label — ${story.line('spell_satchel_wrong')}';
      },
    );
  }

  void _dismissBubble() {
    final requests = List.of(_bubbles);
    if (requests.isEmpty) return;
    if (mounted) setState(_bubbles.clear);
    for (final r in requests) {
      if (!r.done.isCompleted) r.done.complete();
    }
  }

  void _onScrollButton() {
    setState(() {
      _scrollOpen = !_scrollOpen;
      _scrollPulse = false;
    });
  }

  Future<void> _onBurnout() async {
    final game = _game;
    if (game == null || _burning) return;
    _burning = true;
    _sound('candle_out');
    _wakeTarget = 1;
    setState(() {});
    await _wait(1600);
    if (!_go) return;
    game.restart();
    _wrongStreak = 0;
    SpellProgress.instance.attempts = game.attempt;
    _wakeTarget = game.frameIndex;
    _candle.value = 1;
    _lastTick = Duration.zero;
    _candleTicker.stop();
    _candleTicker.start();
    setState(() {
      _burning = false;
      _wrongIndex = null;
    });
    // The candle burned out: it costs a point, and the apprentice thinks of
    // the satchel (provisional points, 14 Nov).
    if (_fromSatchel) {
      JournalState.instance.deduct(1, reason: 'The candle burned out');
      _remindSpell();
    }
  }

  // ── Leaving ────────────────────────────────────────────────────────────────

  void _goCrossroads({required bool zoom}) {
    if (!mounted) return;
    _skipped = true;
    _candleTicker.stop();
    _frameTimer?.cancel();
    // Keep only what the crossroads needs for its pull-back.
    evictFrames([
      ...kWakeFrames,
      ...kPartyFrames,
      ...kPlayersFrames.take(29),
      ...kTableclothFrames.take(36),
      kHandsBook,
      kHandsCandle,
      ...kYagaFlyFrames,
    ]);
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: Routes.crossroads),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, __, ___) =>
            CrossroadsScreen(zoomOut: zoom, playStory: true),
      ),
    );
  }

  void _onSkip() {
    AudioService.instance.stop().ignore();
    _goCrossroads(zoom: false);
  }

  @override
  void dispose() {
    _skipped = true;
    _satchelIdle?.cancel();
    _spellHint?.cancel();
    final scene = SatchelButton.takeOver.value;
    if (scene == _openSatchel || scene == _openSatchelForSpell) {
      SatchelButton.takeOver.value = null;
    }
    for (final c in [
      _ambient,
      _flicker,
      _owlBlink,
      _footsteps,
      _ghost,
      _ripple,
      _veil,
      _handsRise,
      _handsDrop,
      _yagaFade,
      _clothFade,
      _shake,
      _candleRise,
      _candleLower,
      _flash,
    ]) {
      c.dispose();
    }
    _candleTicker.dispose();
    _candle.dispose();
    _wakeFrame.dispose();
    _owlShowTimer?.cancel();
    _frameTimer?.cancel();
    _wrongTimer?.cancel();
    _bannerTimer?.cancel();
    PaintingBinding.instance.imageCache.maximumSizeBytes = _oldCacheBytes;
    super.dispose();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.of(context).padding.top;
    final game = _game;
    final spellOn = _step == IntroStep.spell && game != null;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _sceneLayer(),

          // Ghost guide.
          if (_step == IntroStep.ghost)
            AnimatedBuilder(
              animation: _ghost,
              builder: (_, __) => GhostFlight(t: _ghost.value),
            ),

          // Glowing footprints — darkness only.
          if (_step == IntroStep.darkness)
            AnimatedBuilder(
              animation: _footsteps,
              builder: (_, __) => CustomPaint(
                painter: _FootprintsPainter(
                  elapsedMs: _footsteps.value * 5000.0,
                ),
              ),
            ),

          // Fireflies — while the dark is clearing.
          if (_step.index <= IntroStep.arrival.index)
            AnimatedBuilder(
              animation: _ambient,
              builder: (_, __) => CustomPaint(
                painter: _FireflyPainter(t: _ambient.value),
              ),
            ),

          // Owl eyes.
          AnimatedBuilder(
            animation: _owlOpacity,
            builder: (_, __) {
              final opacity = _owlOpacity.value;
              if (opacity <= 0.0) return const SizedBox.shrink();
              return CustomPaint(painter: _OwlEyesPainter(opacity: opacity));
            },
          ),

          // Spell plaques (lower half) + the melting candle at the bottom.
          if (spellOn) ...[
            SpellPlaques(
              game: game,
              ambient: _ambient,
              shake: _shake,
              wrongIndex: _wrongIndex,
              fadeOut: _burning,
              onTap: _onPlaque,
              showBanner: _banner,
              banner: _bannerBox(),
              candleSlot: _candleSlot(context),
            ),
            _candleTimerWidget(context),
            // The scroll lies in the satchel when it was packed (14 Nov).
            if (!_fromSatchel) _scrollButton(context),
            if (_scrollOpen)
              SpellScrollPanel(
                lines: StoryData.instance.spellLines,
                onClose: () => setState(() => _scrollOpen = false),
              ),
          ],

          // Arrival: the crossroads lie in deep night until the candle is
          // lit: dark rings spread slowly from the crossroads, lighter at
          // its heart, darker towards the edges; the candle lifts the dark
          // in a second (14 Nov).
          if (_step == IntroStep.arrival || _step == IntroStep.candle)
            IgnorePointer(
              child: AnimatedOpacity(
                key: const ValueKey('intro_darkness'),
                opacity: _candleLit ? 0 : 1,
                duration: const Duration(milliseconds: 1000),
                curve: Curves.easeOut,
                child: AnimatedBuilder(
                  animation: _ambient,
                  builder: (_, __) => CustomPaint(
                    size: Size.infinite,
                    painter: _NightRingsPainter(t: _ambient.value),
                  ),
                ),
              ),
            ),
          // The goal line while the candle is still in the satchel.
          if (_goal != null) _goalLine(),

          // The candle in the player's hands.
          if (_step == IntroStep.candle) _candleHandsLayer(),

          // The player's hands with the book.
          if (_step == IntroStep.hands || _step == IntroStep.tablecloth)
            _handsLayer(),

          // Simple loading state while the next frames are decoded.
          if (_loading)
            const Center(
              child: SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  color: HexColors.ghostGlow,
                ),
              ),
            ),

          // Speech bubble.
          if (_bubbles.isNotEmpty)
            BubbleStage(
              entries: [
                for (final b in _bubbles)
                  BubbleEntry(
                    id: b.id,
                    speaker: b.speaker,
                    lineKey: b.key,
                    text: b.text,
                    anchor: StoryData.instance.speaker(b.speaker),
                    onDone: () => _bubbleClosed(b),
                  ),
              ],
              avoid: _avoidRects,
            ),

          // Shared top bar: globe + sound (left), book (right).
          const TopBar(bookButton: BookButton()),

          // Skip — right edge, just under the top bar.
          Positioned(
            top: safeTop + TopBar.barHeight,
            right: 8,
            child: TextButton(
              onPressed: _onSkip,
              child: DialogueLabel(
                textKey: 'intro.skip_button',
                builder: (_, t) => Text(t),
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _isPhone(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return size.width / size.height < 0.65;
  }

  double _candleSide(BuildContext context) => _isPhone(context) ? 130 : 180;

  /// Width the plaque columns keep free for the candle.
  double _candleSlot(BuildContext context) => _isPhone(context) ? 96 : 150;

  /// The lit candle: bottom centre on wide screens; on a portrait phone it
  /// stands at the right, just ABOVE the plaque area (never on the plaques).
  Widget _candleTimerWidget(BuildContext context) {
    final phone = _isPhone(context);
    final timer = ValueListenableBuilder<double>(
      valueListenable: _candle,
      builder: (_, fraction, __) => CandleTimer(
        fraction: fraction,
        flicker: _flicker,
        lit: !_burning,
        size: _candleSide(context),
      ),
    );
    if (phone) {
      final mq = MediaQuery.of(context);
      final plaquesTop = spellPlaquesTop(mq.size, mq.padding.top);
      return Positioned(
        right: 8,
        bottom: mq.size.height - plaquesTop,
        child: timer,
      );
    }
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Align(alignment: Alignment.bottomCenter, child: timer),
    );
  }

  /// The round scroll button beside the candle: to its right on wide screens,
  /// to the left of the candle (above the plaques) on a portrait phone.
  Widget _scrollButton(BuildContext context) {
    final side = _candleSide(context);
    final button = SpellScrollButton(
      clock: _flicker,
      pulse: _scrollPulse,
      onTap: _onScrollButton,
    );
    final mq = MediaQuery.of(context);
    if (_isPhone(context)) {
      final plaquesTop = spellPlaquesTop(mq.size, mq.padding.top);
      return Positioned(
        right: 8 + side + 8,
        bottom: mq.size.height - plaquesTop + 8,
        child: button,
      );
    }
    return Positioned(
      left: mq.size.width / 2 + side / 2 + 4,
      bottom: 12,
      child: button,
    );
  }

  /// Sizes of the small parchment cards of this screen are written for a
  /// 390 px wide screen and follow its width.
  PanelScale _cardScale() => PanelScale(MediaQuery.of(context).size.width,
      reference: 390, maxScale: 1.2);

  Widget _goalLine() {
    final s = _cardScale();
    return Positioned(
      left: s.px(16),
      right: s.px(16),
      bottom: s.px(28),
      child: IgnorePointer(
        child: Center(
          child: DecoratedBox(
            key: const ValueKey('intro_goal_line'),
            decoration: BoxDecoration(
              color: HexColors.parchment,
              borderRadius: BorderRadius.circular(s.px(14)),
              border: Border.all(color: const Color(0xFF6B4A2B), width: 2),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: s.px(16), vertical: s.px(10)),
              child: Text(
                _goal!,
                textAlign: TextAlign.center,
                style: HexColors.inkText(
                    fontSize: s.px(20), fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bannerBox() {
    final s = _cardScale();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HexColors.parchment.withOpacity(0.92),
        borderRadius: BorderRadius.circular(s.px(12)),
        border: Border.all(color: const Color(0xFF6B4A2B), width: 1.5),
      ),
      child: Padding(
        padding:
            EdgeInsets.symmetric(horizontal: s.px(14), vertical: s.px(8)),
        child: Text(
          StoryData.instance.line('spell_banner'),
          textAlign: TextAlign.center,
          style: HexColors.inkText(
              fontSize: s.px(18), fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  /// First-person hands with the unlit candle: rise from the bottom edge (same
  /// slide-up as the book), a pulsing hint above the wick, a code-drawn flame
  /// after the tap, then the hands lower out of the frame.
  ///
  /// The picture and the flame are ONE widget ([ImageWithFlame]) with the
  /// picture's exact aspect ratio; rise, lower and scale move it as a whole,
  /// so the flame always stays on the wick.
  Widget _candleHandsLayer() {
    return LayoutBuilder(builder: (context, c) {
      final strip = c.maxWidth / c.maxHeight < 0.65;
      final side = math.min(c.maxHeight * 0.8, c.maxWidth * 1.2);
      final anchor = ImageAnchors.instance.wick('hands_candle');
      final boxH = side * anchor.height / anchor.width;
      return AnimatedBuilder(
        animation:
            Listenable.merge([_candleRise, _candleLower, _ambient, _flash]),
        builder: (_, __) {
          final rise = Curves.easeOutCubic.transform(_candleRise.value);
          final lower = Curves.easeIn.transform(_candleLower.value);
          final pulse = 0.5 + 0.5 * math.sin(_ambient.value * math.pi * 2 * 2);
          return Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(bottom: strip ? 120 : 0),
              child: Transform.translate(
                offset: Offset(0, ((1 - rise) + lower * 1.2) * boxH),
                child: SizedBox(
                  width: side,
                  child: _WithSleeves(
                    sleeves: kHandsCandleSleeves,
                    child: ImageWithFlame(
                      asset: kHandsCandle,
                      anchor: anchor,
                      flicker: _flicker,
                      lit: _candleLit,
                      // Lighting: the flame grows from tiny to full (the flash
                      // clock, 0.6 s), pivoting on the wick tip.
                      flameScale:
                          0.04 + 0.96 * Curves.easeOut.transform(_flash.value),
                      overlays: (context, size, wick) => Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Tap area around the candle.
                          Positioned(
                            left: size.width * 0.30,
                            top: size.height * 0.10,
                            width: size.width * 0.40,
                            height: size.height * 0.55,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _onCandleTap,
                            ),
                          ),
                          if (_candleLit && _flash.value < 1)
                            Positioned(
                              left: wick.dx - size.width * 0.06,
                              top: wick.dy - size.width * 0.06,
                              child: IgnorePointer(
                                child: SparkleBurst(
                                  t: _flash.value,
                                  radius: size.width * 0.06,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          if (_hintShown && !_candleLit)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: wick.dy - size.width * 0.12 - 8 * pulse,
                              child: IgnorePointer(
                                child: Center(
                                  child: Opacity(
                                    opacity: 0.65 + 0.35 * pulse,
                                    child: Transform.scale(
                                      scale: 0.94 + 0.1 * pulse,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: HexColors.parchment,
                                          borderRadius: BorderRadius.circular(
                                              size.width * 0.03),
                                          border: Border.all(
                                              color: const Color(0xFF6B4A2B),
                                              width: 2),
                                        ),
                                        child: Padding(
                                          padding: EdgeInsets.symmetric(
                                              horizontal: size.width * 0.03,
                                              vertical: size.width * 0.017),
                                          child: Text(
                                            StoryData.instance
                                                .line('candle_hint'),
                                            style: HexColors.inkText(
                                                // 20 px on the 468 px wide
                                                // picture of a 390 px phone.
                                                fontSize: size.width * 0.043,
                                                fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    });
  }

  /// Parts of the scene the player taps; bubbles keep off them when they can.
  List<Rect> _avoidRects(Size size) {
    switch (_step) {
      case IntroStep.spell:
        return [
          Rect.fromLTWH(0, size.height * 0.5, size.width, size.height * 0.5)
        ];
      case IntroStep.candle:
      case IntroStep.hands:
        return [
          Rect.fromLTWH(size.width * 0.25, size.height * 0.5, size.width * 0.5,
              size.height * 0.5),
        ];
      case IntroStep.arrival:
        // The goal line at the bottom stays readable (14 Nov).
        return [
          if (_goal != null)
            Rect.fromLTWH(0, size.height - 120, size.width, 120),
        ];
      default:
        return const [];
    }
  }

  Widget _sceneLayer() {
    switch (_step) {
      case IntroStep.darkness:
      case IntroStep.ghost:
        return const SizedBox.shrink();
      case IntroStep.ripples:
        return AnimatedBuilder(
          animation: _ripple,
          builder: (_, __) => DropRipples(
            t: _ripple.value,
            child: const CoverImage(path: _kWake1),
          ),
        );
      case IntroStep.arrival:
      case IntroStep.candle:
        return const CoverImage(path: _kWake1);
      case IntroStep.spell:
        return ValueListenableBuilder<int>(
          valueListenable: _wakeFrame,
          builder: (_, frame, __) => CoverImage(path: kWakeFrames[frame - 1]),
        );
      case IntroStep.veil:
        return AnimatedBuilder(
          animation: _veil,
          builder: (_, __) => VeilFold(
            t: _veil.value,
            from: kWakeFrames.last,
            to: kPlayersFrames.first,
          ),
        );
      case IntroStep.cards:
        return CoverFrames(
          key: const ValueKey('cards'),
          frames: kPlayersFrames,
          fps: 6,
          loop: true,
        );
      case IntroStep.party:
        return CoverFrames(
          key: const ValueKey('party'),
          frames: kPartyFrames,
          fps: kPartyFps,
          onComplete: () {
            if (!(_partyDone?.isCompleted ?? true)) _partyDone!.complete();
          },
        );
      case IntroStep.noticed:
      case IntroStep.hands:
        return CoverImage(path: kPartyFrames.last);
      case IntroStep.yagaFly:
        return Stack(fit: StackFit.expand, children: [
          CoverImage(path: kPartyFrames.last),
          FadeTransition(
            opacity: _yagaFade,
            child: CoverFrames(
              key: const ValueKey('yaga'),
              frames: kYagaFlyFrames,
              fps: 6,
              onComplete: () {
                if (!(_yagaDone?.isCompleted ?? true)) _yagaDone!.complete();
              },
            ),
          ),
        ]);
      case IntroStep.tablecloth:
        return Stack(fit: StackFit.expand, children: [
          CoverImage(path: kPartyFrames.last),
          FadeTransition(
            opacity: _clothFade,
            child: CoverFrames(
              key: const ValueKey('cloth'),
              frames: kTableclothFrames,
              fps: 8,
              onComplete: () {
                if (!(_clothDone?.isCompleted ?? true)) _clothDone!.complete();
              },
            ),
          ),
        ]);
    }
  }

  /// First-person hands with the book: rise from the bottom edge (ease, 1.2 s),
  /// then tilt a little, sink a little and fade (the book falls). They never
  /// slide out whole: that left bare hands without the robe on screen.
  Widget _handsLayer() {
    return LayoutBuilder(builder: (context, c) {
      final strip = c.maxWidth / c.maxHeight < 0.65;
      final side = math.min(c.maxHeight * 0.8, c.maxWidth * 1.2);
      return AnimatedBuilder(
        animation: Listenable.merge([_handsRise, _handsDrop]),
        builder: (_, __) {
          final rise = Curves.easeOutCubic.transform(_handsRise.value);
          final drop = Curves.easeIn.transform(_handsDrop.value);
          return Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: EdgeInsets.only(bottom: strip ? 190 : 0),
              child: Transform.translate(
                offset: Offset(
                    drop * side * 0.08, ((1 - rise) + drop * 0.3) * side),
                child: Transform.rotate(
                  angle: drop * 0.35,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: (1 - drop).clamp(0.0, 1.0),
                      child: _WithSleeves(
                        sleeves: kHandsBookSleeves,
                        child: Image.asset(
                          kHandsBook,
                          width: side,
                          height: side,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    });
  }
}

/// Paints [sleeves] (as tall as the picture) right under the square
/// picture in [child], so the robe sleeves run on past its bottom edge.
/// Takes no layout space. The picture may be drawn smaller than its box (a
/// narrow screen squeezes it, and contain centres it), so the sleeves are
/// placed under the drawn picture, not under the box.
class _WithSleeves extends StatelessWidget {
  const _WithSleeves({required this.sleeves, required this.child});
  final String sleeves;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(clipBehavior: Clip.none, children: [
      child,
      Positioned.fill(
        child: LayoutBuilder(builder: (context, c) {
          final pic = math.min(c.maxWidth, c.maxHeight);
          return Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: (c.maxWidth - pic) / 2,
              width: pic,
              // One pixel up, so no seam shows between the two pictures.
              top: (c.maxHeight + pic) / 2 - 1,
              height: pic,
              child: IgnorePointer(
                child: Image.asset(
                  sleeves,
                  fit: BoxFit.fill,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          ]);
        }),
      ),
    ]);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Night rings painter
// ─────────────────────────────────────────────────────────────────────────────

/// The night over the crossroads (14 Nov): lighter at the crossroads, darker
/// towards the edges, with soft dark rings that spread slowly outwards from
/// the crossroads. [t] runs 0→1 and repeats.
class _NightRingsPainter extends CustomPainter {
  const _NightRingsPainter({required this.t});
  final double t;

  static const int _rings = 6;
  static const Color _night = Color(0xFF000814);

  @override
  void paint(Canvas canvas, Size size) {
    // The heart of the crossroads: the middle of the path.
    final centre = Offset(size.width / 2, size.height * 0.62);
    final maxR = math.sqrt(
        math.pow(math.max(centre.dx, size.width - centre.dx), 2) +
            math.pow(math.max(centre.dy, size.height - centre.dy), 2));
    final rect = Offset.zero & size;
    // Base: the night deepens with the distance from the crossroads.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            _night.withOpacity(0.22),
            _night.withOpacity(0.62),
            _night.withOpacity(0.9),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Rect.fromCircle(center: centre, radius: maxR)),
    );
    // Rings: each one darker the further out it has spread.
    for (var i = 0; i < _rings; i++) {
      final f = (i + t) / _rings; // 0 at the crossroads, 1 at the edge
      final r = maxR * f;
      if (r < 4) continue;
      final width = maxR * 0.055;
      canvas.drawCircle(
        centre,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.3)
          ..color = _night.withOpacity((0.3 + 0.65 * f) * math.min(1, f * 4)),
      );
    }
  }

  @override
  bool shouldRepaint(_NightRingsPainter old) => old.t != t;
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
      final x = ff.bx * size.width + dx;
      final y = ff.by * size.height + dy;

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

  /// Eye scale: ×3 bigger than the first version (author's request, 5 Nov).
  static const double _k = 3.0;
  static const double _eyeSpacing = 14.0 * _k;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.20;
    final cy = size.height * 0.18;

    final glowPaint = Paint()
      ..color = Color.fromRGBO(255, 220, 60, opacity * 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10 * _k);
    canvas.drawCircle(Offset(cx - _eyeSpacing, cy), 10 * _k, glowPaint);
    canvas.drawCircle(Offset(cx + _eyeSpacing, cy), 10 * _k, glowPaint);

    final irisPaint = Paint()
      ..color = Color.fromRGBO(255, 200, 20, opacity * 0.85)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2 * _k);
    canvas.drawCircle(Offset(cx - _eyeSpacing, cy), 5 * _k, irisPaint);
    canvas.drawCircle(Offset(cx + _eyeSpacing, cy), 5 * _k, irisPaint);

    final pupilPaint = Paint()..color = Color.fromRGBO(10, 5, 0, opacity);
    canvas.drawCircle(Offset(cx - _eyeSpacing, cy), 2 * _k, pupilPaint);
    canvas.drawCircle(Offset(cx + _eyeSpacing, cy), 2 * _k, pupilPaint);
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

      paintGlowBoot(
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

  @override
  bool shouldRepaint(_FootprintsPainter old) => old.elapsedMs != elapsedMs;
}
