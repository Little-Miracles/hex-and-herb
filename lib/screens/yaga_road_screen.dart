// The story is a chain of awaits; every one is followed by a `mounted` check
// (or `_alive`) before `context` or `setState` is used again.
// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/pause_controller.dart';
import '../game/place_store.dart';
import '../game/visit_store.dart';
import '../data/scene_data.dart';
import '../data/story_data.dart';
import '../data/yaga_road_config.dart';
import '../data/yaga_road_texts.dart';
import '../game/audio_state.dart';
import '../game/exit_relay.dart';
import '../game/frame_cache.dart';
import '../game/journal_state.dart';
import '../game/road_plans.dart';
import '../game/road_sfx.dart';
import '../game/rope_round.dart';
import '../game/spell_choice.dart';
import '../game/voice_service.dart';
import '../widgets/book_button.dart';
import '../widgets/dark_life.dart';
import '../widgets/ghost_cross.dart';
import '../widgets/glow_prints.dart';
import '../widgets/hut_glade.dart';
import '../widgets/intro_effects.dart' show DropRipples;
import '../widgets/placeholder_asset.dart';
import '../widgets/cover_frames.dart' show CoverMapper;
import '../widgets/door_burst.dart';
import '../widgets/road_flash.dart';
import '../widgets/road_fog.dart';
import '../widgets/rope_stage.dart';
import '../widgets/spell_cards.dart';
import '../widgets/story_bubble.dart';
import '../widgets/top_bar.dart';
import '../widgets/wizard_view.dart';

/// Route of the hut interior. Task 6.4 adds `Routes.yagaHut`; use it then.
const String _yagaHutRoute = '/yaga-hut';

/// How the road screen was left (the crossroads receives it from `pop`).
enum RoadExit { wrongBack, wizardAnger }

/// Stages of the road, in the order a normal visit goes through them.
enum RoadStage { walk, dark, ropes, glade, wrongFlash, wizardRoad, leaving }

/// Passed in `RouteSettings.arguments`. Default: start with the walk.
class YagaRoadArgs {
  const YagaRoadArgs({this.startAtRopes = false});

  /// Skip the walk and the darkness and start at the ropes.
  final bool startAtRopes;
}

/// The road to Baba Yaga: a small stage machine (see the design document).
///
/// This file holds the loading, walk and dark stages. The ropes, glade,
/// wrong-pull and Wizard stages plug into the hooks marked `TODO(6.2)` and
/// `TODO(6.3)`.
class YagaRoadScreen extends StatefulWidget {
  const YagaRoadScreen({
    super.key,
    this.args,
    @visibleForTesting this.config,
    @visibleForTesting this.random,
    @visibleForTesting this.sfx,
    @visibleForTesting this.frameProbe,
    @visibleForTesting this.ledger,
  });

  /// Where wrong-pull points are taken from. Default: [JournalState.instance].
  final PointsLedger? ledger;

  /// Normally null: the route settings carry the arguments.
  final YagaRoadArgs? args;

  /// Tests pass the config so nothing is read from the asset bundle.
  final YagaRoadConfig? config;

  /// Tests pass a seeded [math.Random].
  final math.Random? random;

  /// Tests pass a [RoadSfx] with a fake backend.
  final RoadSfx? sfx;

  /// Tests replace the "does this frame load" check used for the preload.
  final Future<bool> Function(String path)? frameProbe;

  @override
  State<YagaRoadScreen> createState() => _YagaRoadScreenState();
}

class _BubbleReq {
  _BubbleReq(this.id, this.text, this.lineKey, this.done,
      {this.speaker = 'player', this.anchor});
  final int id;
  final String text;
  final String? lineKey;
  final Completer<void> done;
  final String speaker;

  /// Null: the apprentice's own anchor from [StoryData].
  final SpeakerAnchor? anchor;
}

class _YagaRoadScreenState extends State<YagaRoadScreen>
    with TickerProviderStateMixin {
  static const Color _black = Color(0xFF000000);

  late final AnimationController _fadeIn;
  late final AnimationController _stepAnim; // fog and camera for one step

  YagaRoadConfig? _cfg;
  late final math.Random _random = widget.random ?? math.Random();
  RoadSfx? _sfx;
  bool _ownSfx = false;
  AudioState? _audio;
  AudioState? _fallbackAudio;

  RoadStage _stage = RoadStage.walk;
  bool _loadFailed = false;
  bool _alive = true;

  // Walk.
  int _stepFrom = 0;
  int _stepTo = 0;
  final List<int> _printIdx = []; // footprint points shown so far
  bool _showFog = true;

  // Dark.
  double _darkOpacity = 0;
  final List<GlowPrint> _handPrints = [];
  bool _ghost = false;
  bool _ghostFromLeft = true;
  Completer<void>? _ghostGone;
  Future<void>? _hutLoad;
  bool _hutLoaded = false;
  bool _waitingHut = false;

  // Ropes.
  RopeRound? _rules;
  final RopeStageController _ropeController = RopeStageController();
  bool _ropesActive = true;

  // Glade.
  late final AnimationController _ripple;
  Offset _rippleCentre = const Offset(0.5, 0.5);
  final HutGladeController _hut = HutGladeController();
  SpellChoice? _spell; // the four cards; null until they are shown
  SpellCardId? _spellChosen; // the right card once tapped
  _BubbleReq? _wrongLine; // the apprentice's line after a wrong card
  int? _savedCacheBytes;

  // Wizard's road.
  final GlobalKey<WizardViewState> _wizardKey = GlobalKey<WizardViewState>();
  bool _wizardButtons = false;
  bool _angerEnded = false;
  Size _screenSize = const Size(1, 1);

  // Wrong pull and leaving.
  double _flashOpacity = 0;
  double _leaveOpacity = 0;

  // Bubbles.
  final List<_BubbleReq> _bubbles = [];
  int _bubbleId = 0;

  final Set<Timer> _timers = {};

  bool get _go => mounted && _alive;

  @override
  void initState() {
    super.initState();
    _fadeIn = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1000));
    _stepAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _ripple = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2400));
    PlaceStore.instance.save('/yaga', const {'startAtRopes': true});
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _audio = AudioStateScope.maybeOf(context);
  }

  @override
  void dispose() {
    _alive = false;
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    final sfx = _sfx;
    if (sfx != null) {
      unawaited(sfx.stopAll());
      if (_ownSfx) sfx.dispose();
    }
    final cfg = _cfg;
    if (cfg != null) {
      evictFrames([
        ...numberedFrames(
            cfg.glade.wait.dir, cfg.glade.wait.prefix, cfg.glade.wait.count),
        ...numberedFrames(
            cfg.glade.turn.dir, cfg.glade.turn.prefix, cfg.glade.turn.count),
      ]);
    }
    final saved = _savedCacheBytes;
    if (saved != null) {
      PaintingBinding.instance.imageCache.maximumSizeBytes = saved;
    }
    _fadeIn.dispose();
    _stepAnim.dispose();
    _ripple.dispose();
    super.dispose();
  }

  // ── Small helpers ─────────────────────────────────────────────────────────

  /// A wait that dispose can cancel. Keeps the same pacing with sound off.
  Future<void> _wait(int ms) {
    final c = Completer<void>();
    late final Timer t;
    t = PausableTimer(Duration(milliseconds: math.max(0, ms)), () {
      _timers.remove(t);
      c.complete();
    });
    _timers.add(t);
    return c.future;
  }

  void _after(int ms, VoidCallback fn) {
    late final Timer t;
    t = PausableTimer(Duration(milliseconds: math.max(0, ms)), () {
      _timers.remove(t);
      if (_go) fn();
    });
    _timers.add(t);
  }

  void _play(String name) {
    final sfx = _sfx;
    if (sfx == null) return;
    sfx.play(name).catchError((_) {});
  }

  /// Length of a sound in ms, from the config (also used with sound off).
  int _ms(String sound) => (((_cfg?.sounds[sound]) ?? 0) * 1000).round();

  // ── Start ─────────────────────────────────────────────────────────────────

  Future<void> _begin() async {
    if (!_go) return;
    YagaRoadConfig? cfg = widget.config;
    if (cfg == null) {
      try {
        cfg = await YagaRoadConfig.load();
      } catch (_) {
        cfg = null;
      }
    }
    if (!_go) return;
    if (cfg == null) {
      // Short loading state, then back; saved progress is not touched.
      setState(() => _loadFailed = true);
      await _wait(800);
      if (_go) Navigator.of(context).pop();
      return;
    }
    try {
      await StoryData.instance.load();
      await VoiceService.instance.load();
    } catch (_) {
      // Bubbles still work; they only lose their anchors and voices.
    }
    if (!_go) return;

    final given = widget.sfx;
    _sfx = given ??
        RoadSfx(
            audio: _audio ?? (_fallbackAudio ??= AudioState()),
            seconds: cfg.sounds);
    _ownSfx = given == null;
    _fadeIn.duration =
        Duration(milliseconds: (cfg.road.fadeInSec * 1000).round());
    _stepAnim.duration = Duration(milliseconds: cfg.road.steps.cameraMs);
    setState(() => _cfg = cfg);
    _raiseImageCache(cfg);

    final argsFromRoute = ModalRoute.of(context)?.settings.arguments;
    final args = widget.args ??
        (argsFromRoute is YagaRoadArgs ? argsFromRoute : const YagaRoadArgs());
    if (args.startAtRopes) {
      _enterRopes();
    } else {
      await _runWalk(cfg);
    }
  }

  // ── Walk ──────────────────────────────────────────────────────────────────

  Future<void> _runWalk(YagaRoadConfig cfg) async {
    final steps = cfg.road.steps;
    final plan = WalkPlan(steps.count, cfg.road.footprints.length);
    _fadeIn.forward();
    // The recording is longer than one step: it starts a little before each
    // step (its first footfall is about 200 ms in) and is cut after it.
    for (final at in steps.timesMs) {
      _after(math.max(0, at - steps.footstepsLeadMs), () {
        if (_stage == RoadStage.walk) _play('footsteps');
      });
      _after(math.max(0, at - steps.footstepsLeadMs) + steps.footstepsStopMs,
          () {
        if (_stage == RoadStage.walk) _sfx?.stopAll();
      });
    }
    var elapsed = 0;
    for (var k = 0; k < steps.count; k++) {
      await _wait(steps.timesMs[k] - elapsed);
      if (!_go) return;
      elapsed = steps.timesMs[k];
      final idx = plan.footprintIndexPerStep[k];
      setState(() {
        _stepFrom = k;
        _stepTo = k + 1;
        if (idx != null) _printIdx.add(idx);
      });
      _stepAnim.forward(from: 0);
    }
    await _wait(steps.cameraMs);
    if (!_go) return;
    await _runDark(cfg);
  }

  // ── Dark ──────────────────────────────────────────────────────────────────

  Future<void> _runDark(YagaRoadConfig cfg) async {
    setState(() {
      _stage = RoadStage.dark;
      _darkOpacity = 1;
    });
    _play('candle_out');
    _hutLoad = _preloadAll([
      ...kGhostFrames,
      ...numberedFrames(
          cfg.glade.wait.dir, cfg.glade.wait.prefix, cfg.glade.wait.count),
    ]).then((_) {
      _hutLoaded = true;
    });
    // The turn frames load in the background; nothing waits for them here.
    _startTurnPreload(cfg);

    // The dark is never empty and short: the ghost flies at once, the
    // apprentice speaks and the hand prints glow while it is still around,
    // then the ropes come (all times from the config).
    unawaited(_runGhost(cfg));
    _after(cfg.dark.apprenticeAtMs, () {
      if (_stage != RoadStage.dark) return;
      _play('creak');
      unawaited(_say('apprentice_dark', 'road_apprentice_dark'));
    });
    await _wait(cfg.dark.handPrintsAtMs);
    if (!_go) return;

    _after(cfg.dark.windLeadMs, () => _play('wind_howl'));
    await _runHandPrints(cfg);
    if (!_go) return;

    if (!_hutLoaded) {
      setState(() => _waitingHut = true);
      await _hutLoad;
      if (!_go) return;
      setState(() => _waitingHut = false);
    }
    _enterRopes();
  }

  Future<void> _runHandPrints(YagaRoadConfig cfg) async {
    final hp = cfg.dark.handPrints;
    Offset toOffset(Pt p) => Offset(p.x, p.y);
    final plan = HandPrintPlan.make(
      _random,
      [for (final p in hp.left) toOffset(p)],
      [for (final p in hp.right) toOffset(p)],
      hp,
    );
    var elapsed = 0;
    for (final e in plan.events) {
      await _wait(e.atMs - elapsed);
      if (!_go) return;
      elapsed = e.atMs;
      final pt = e.left ? hp.left[e.pointIndex] : hp.right[e.pointIndex];
      setState(() => _handPrints.add(GlowPrint(
            at: Offset(pt.x, pt.y),
            heightFraction: 0.14,
            rotation:
                (e.left ? -0.25 : 0.25) + (_random.nextDouble() - 0.5) * 0.3,
            hand: true,
            mirror: !e.left,
          )));
    }
    await _wait(cfg.dark.afterPrintsMs);
  }

  Future<void> _runGhost(YagaRoadConfig cfg) async {
    final gone = _ghostGone = Completer<void>();
    setState(() {
      _ghostFromLeft = _random.nextBool();
      _ghost = true;
    });
    // One sound channel: the whoosh follows the candle going out.
    _after(_ms('candle_out'), () {
      if (!_ghost) return;
      _play('ghost_whoosh');
      _after(_ms('ghost_whoosh'), () {
        if (_ghost) _play('laugh_ghost_echo');
      });
    });
    await gone.future;
  }

  void _onGhostGone() {
    if (!_go) return;
    setState(() => _ghost = false);
    final c = _ghostGone;
    if (c != null && !c.isCompleted) c.complete();
  }

  /// Decodes [paths] into the image cache (or asks the test probe).
  Future<void> _preloadAll(List<String> paths) async {
    final probe = widget.frameProbe;
    if (probe != null) {
      for (final p in paths) {
        if (!_go) return;
        await probe(p);
      }
      return;
    }
    if (!_go) return;
    await preloadFrames(context, paths);
  }

  /// The 80 glade frames are far above the default image cache, so it is
  /// raised while this screen is open (0 in the JSON turns this off).
  void _raiseImageCache(YagaRoadConfig cfg) {
    if (_savedCacheBytes != null || cfg.glade.imageCacheMiB <= 0) return;
    final cache = PaintingBinding.instance.imageCache;
    _savedCacheBytes = cache.maximumSizeBytes;
    final wanted = cfg.glade.imageCacheMiB * 1024 * 1024;
    if (wanted > cache.maximumSizeBytes) cache.maximumSizeBytes = wanted;
  }

  // ── Ropes ─────────────────────────────────────────────────────────────────

  /// Enters the ropes stage (also the start point for `startAtRopes`).
  void _enterRopes() {
    final cfg = _cfg;
    if (!_go || cfg == null) return;
    _rules = RopeRound(
      ledger: widget.ledger ?? JournalState.instance,
      pullDistance: cfg.ropes.pullDistance,
      random: _random,
    );
    // The apprentice's dark line must not stay while the ropes are down.
    for (final b in List<_BubbleReq>.of(_bubbles)) {
      _bubbleClosed(b);
    }
    setState(() {
      _stage = RoadStage.ropes;
      _showFog = false;
      _darkOpacity = 0; // the backdrop is plain black from here on
      _ropesActive = true;
    });
    _clearDarkLayers();
    // The hut turn is needed some seconds from now: load it while the
    // player pulls ropes (the walk path already started this in the dark).
    _startTurnPreload(cfg);
  }

  bool _turnPreloadStarted = false;

  void _startTurnPreload(YagaRoadConfig cfg) {
    if (_turnPreloadStarted) return;
    _turnPreloadStarted = true;
    unawaited(_preloadAll(_turnFrames(cfg)));
  }

  List<String> _turnFrames(YagaRoadConfig cfg) => numberedFrames(
      cfg.glade.turn.dir, cfg.glade.turn.prefix, cfg.glade.turn.count);

  // ── Right pull: ripples, glade, spell ─────────────────────────────────────

  void _onRightPull(double ropeX) {
    final cfg = _cfg;
    if (!_go || cfg == null || _stage != RoadStage.ropes) return;
    var y = 0.5;
    for (final r in cfg.ropes.ropes) {
      if (r.x == ropeX) y = r.length;
    }
    setState(() {
      _stage = RoadStage.glade;
      _ropesActive = false;
      _showFog = false;
      _rippleCentre = Offset(ropeX, y.clamp(0.0, 1.0));
    });
    unawaited(_runGlade(cfg));
  }

  Future<void> _runGlade(YagaRoadConfig cfg) async {
    _play('drop_ripple');
    _ripple.duration =
        Duration(milliseconds: (cfg.glade.ringsSec * 1000).round());
    _ripple.forward(from: 0);
    // The turn frames start loading now; HutGlade also loads them itself.
    unawaited(_preloadAll(_turnFrames(cfg)));

    await _wait(
        math.max((cfg.glade.ringsSec * 1000).round(), _ms('drop_ripple')));
    if (!_go) return;
    _play('laugh_witch_cackle');
    await _wait(_ms('laugh_witch_cackle'));
    if (!_go) return;
    await _say('apprentice_hut', 'road_apprentice_hut');
    if (!_go) return;
    setState(() {
      _spell = SpellChoice(
        ledger: widget.ledger ?? JournalState.instance,
        random: _random,
      );
      _spellChosen = null;
    });
  }

  void _onSpellCard(SpellCardId id) {
    final cfg = _cfg;
    final spell = _spell;
    if (!_go || cfg == null || spell == null || _stage != RoadStage.glade) {
      return;
    }
    switch (spell.tap(id)) {
      case SpellTap.ignored:
        return;
      case SpellTap.right:
        // The card glows gold and the others fade; then the hut turns.
        setState(() => _spellChosen = id);
        _after(cfg.glade.spellCards.glowMs, () {
          if (_stage != RoadStage.glade) return;
          setState(() => _spell = null);
          _hut.startTurn();
        });
      case SpellTap.wrong:
        // The card fades away (the choice rebuilds), the hut shakes, the
        // hut creaks and Baba Yaga cackles (one sound channel: in turn).
        setState(() {});
        _hut.wobble();
        _play('creak');
        _after(_ms('creak'), () => _play('laugh_witch_cackle'));
        _sayWrongLine();
    }
  }

  /// One random line of the apprentice; a newer one replaces an older one.
  void _sayWrongLine() {
    final old = _wrongLine;
    if (old != null) _bubbleClosed(old);
    final key = 'apprentice_wrong_${1 + _random.nextInt(3)}';
    final done = Completer<void>();
    final req = _BubbleReq(
        ++_bubbleId, YagaRoadTexts.resolve(key, config: _cfg), null, done);
    _wrongLine = req;
    setState(() => _bubbles.add(req));
  }

  Future<void> _onDoorTap() async {
    final cfg = _cfg;
    if (!_go || cfg == null || _stage == RoadStage.leaving) return;
    setState(() => _stage = RoadStage.leaving);
    // A line still on screen is read to its end before the hut swallows the
    // apprentice; the door was tapped, so nothing else starts meanwhile.
    final speaking = [for (final b in _bubbles) b.done.future];
    if (speaking.isNotEmpty) await Future.wait(speaking);
    if (!_go) return;
    setState(() => _leaveOpacity = 1);
    _play('creak');
    await _wait(cfg.hut.openFadeMs);
    if (!_go) return;
    // The hut's exit result goes on to the crossroads (see ExitRelay).
    ExitRelay.handOver(Navigator.of(context)
        .pushReplacementNamed<Object?, Object?>(_yagaHutRoute));
  }

  // ── Wrong pull ────────────────────────────────────────────────────────────

  void _onWrongPull() {
    final cfg = _cfg;
    if (!_go || cfg == null || _stage != RoadStage.ropes) return;
    // RopeRound has already taken the point; it ignores any further pull.
    VisitStore.instance.bump(VisitStore.wrongRopePulls);
    setState(() {
      _stage = RoadStage.wrongFlash;
      _ropesActive = false; // the candle holds still, input is closed
      _flashOpacity = 1;
    });
    _play('spell_wrong');
    // One sound channel: the laugh follows the spell instead of overlapping.
    _after(_ms('spell_wrong'), () => _play('wrong_path_laugh'));
    unawaited(_finishWrong(cfg));
  }

  Future<void> _finishWrong(YagaRoadConfig cfg) async {
    await _wait(cfg.wrong.flashMs + cfg.wrong.afterFlashMs);
    final rules = _rules;
    if (!_go || rules == null) return;
    switch (rules.chooseWrongOutcome()) {
      case WrongOutcome.crossroads:
        // The route's own fade (fadeBackMs) is the visible way back.
        Navigator.of(context).pop(RoadExit.wrongBack);
      case WrongOutcome.wizardRoad:
        _enterWizardRoad();
    }
  }

  /// Hook for task 6.3: show the Wizard's road (WizardView, apprentice line,
  /// the three buttons). The round is already in its `wizardMenu` phase.
  void _enterWizardRoad() {
    if (!_go) return;
    setState(() {
      _stage = RoadStage.wizardRoad;
      _flashOpacity = 0; // the black flash clears so WizardView shows
      _wizardButtons = false;
      _angerEnded = false;
    });
    unawaited(_runWizardIntro());
  }

  Future<void> _runWizardIntro() async {
    await _say('apprentice_wizard', 'road_apprentice_wizard');
    if (!_go || _stage != RoadStage.wizardRoad) return;
    setState(() => _wizardButtons = true);
  }

  Widget _wizardLayer(YagaRoadConfig cfg) => WizardView(
        key: _wizardKey,
        config: cfg.wizardRoad,
        showButtons: _wizardButtons,
        random: _random,
        onGoOn: _onWizardGoOn,
        onCrossroads: _onWizardCrossroads,
        onBackToYaga: _onWizardBackToYaga,
        onStrike: (_, __) => _play('thunder'),
        onWhirlStart: () => _rules?.wizardAngerDone(), // the one deduction
        onAngerDone: _onAngerDone,
      );

  void _onWizardBackToYaga() {
    final rules = _rules;
    if (!_go || rules == null || _stage != RoadStage.wizardRoad) return;
    // The round starts a new round itself; points stay as they are.
    rules.wizardChoose(WizardChoice.backToYaga);
    setState(() {
      _stage = RoadStage.ropes;
      _wizardButtons = false;
      _flashOpacity = 0;
      _ropesActive = true;
    });
  }

  void _onWizardCrossroads() {
    final rules = _rules;
    if (!_go || rules == null || _stage != RoadStage.wizardRoad) return;
    rules.wizardChoose(WizardChoice.crossroads);
    Navigator.of(context).pop(RoadExit.wrongBack);
  }

  Future<void> _onWizardGoOn() async {
    final cfg = _cfg;
    final rules = _rules;
    if (!_go ||
        cfg == null ||
        rules == null ||
        _stage != RoadStage.wizardRoad) {
      return;
    }
    rules.wizardChoose(WizardChoice.goOn); // no points change here
    setState(() => _wizardButtons = false);
    final b = cfg.wizardRoad.balcony;
    final p = _imageToScreenFraction(b, _screenSize, const Pt(0.5, 0.5));
    // Voice: speaker 'wizard' plays voice_wizard once when typing starts.
    await _say(
      'wizard_angry',
      null,
      speaker: 'wizard',
      anchor: SpeakerAnchor(
        onImage: false,
        x: p.dx,
        y: p.dy,
        side: 'left',
        color: const Color(0xFF5B8CFF),
      ),
    );
    if (!_go) return;
    _wizardKey.currentState?.startAnger(); // thunder only starts from here
  }

  Future<void> _onAngerDone() async {
    final cfg = _cfg;
    if (!_go || cfg == null || _angerEnded) return;
    _angerEnded = true;
    // The dark swirl has ended in black; the route's fade brings the
    // crossroads in.
    await _wait(cfg.wizardRoad.fadeToCrossroadsMs);
    if (!_go) return;
    Navigator.of(context).pop(RoadExit.wizardAnger);
  }

  /// Clears the dark-stage extras.
  void _clearDarkLayers() {
    if (!_go) return;
    setState(() {
      _ghost = false;
      _handPrints.clear();
    });
  }

  // ── Bubbles ───────────────────────────────────────────────────────────────

  /// Shows one bubble and waits until it is done. Default: the apprentice.
  Future<void> _say(String textKey, String? lineKey,
      {String speaker = 'player', SpeakerAnchor? anchor}) async {
    if (!_go) return;
    final done = Completer<void>();
    final req = _BubbleReq(++_bubbleId,
        YagaRoadTexts.resolve(textKey, config: _cfg), lineKey, done,
        speaker: speaker, anchor: anchor);
    setState(() => _bubbles.add(req));
    await done.future;
    if (_go) await _wait(150);
  }

  void _bubbleClosed(_BubbleReq req) {
    if (!mounted || !_bubbles.any((b) => b.id == req.id)) return;
    setState(() => _bubbles.removeWhere((b) => b.id == req.id));
    if (!req.done.isCompleted) req.done.complete();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  /// Screen point of a backdrop point (fractions of the square picture),
  /// given the cover crop with focus [focus], as fractions of the screen.
  Offset _imageToScreenFraction(Pt p, Size size, Pt focus) {
    final side = math.max(size.width, size.height);
    final x = (size.width - side) * focus.x + p.x * side;
    final y = (size.height - side) * focus.y + p.y * side;
    return Offset(x / size.width, y / size.height);
  }

  @override
  Widget build(BuildContext context) {
    final cfg = _cfg;
    return Scaffold(
      backgroundColor: _black,
      body: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        final layout = sceneLayoutFor(size.width / size.height).name;
        _screenSize = size;
        return Stack(fit: StackFit.expand, children: [
          const ColoredBox(color: _black),
          if (cfg != null && _stage == RoadStage.wizardRoad) _wizardLayer(cfg),
          if (cfg != null &&
              (_stage == RoadStage.walk || _stage == RoadStage.dark))
            ..._walkLayers(cfg, size, layout),
          if (cfg != null &&
              (_stage == RoadStage.glade || _stage == RoadStage.leaving))
            _gladeLayer(cfg),
          // Darkness (candle out), then what glows in it.
          RoadFlash(
            key: const Key('road_dark'),
            opacity: _darkOpacity,
            duration: Duration(
                milliseconds: ((cfg?.dark.candleOutSec ?? 0.8) * 1000).round()),
          ),
          // Eyes, fireflies and trees: softer under the ropes, gone when the
          // glade opens. Below the ropes, hand prints, ghost and bubbles.
          if (cfg != null &&
              (_stage == RoadStage.dark ||
                  _stage == RoadStage.ropes ||
                  _stage == RoadStage.wrongFlash))
            DarkLife(
              key: const Key('road_dark_life'),
              config: cfg.dark.life,
              strength:
                  _stage == RoadStage.dark ? 1.0 : cfg.dark.life.ropesStrength,
              keepOut: _stage == RoadStage.dark
                  ? null
                  : (s) => RopeStage.lifeKeepOut(s, cfg.ropes),
            ),
          if (cfg != null &&
              _rules != null &&
              (_stage == RoadStage.ropes || _stage == RoadStage.wrongFlash))
            _ropesLayer(cfg),
          if (_handPrints.isNotEmpty)
            IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  key: const Key('road_handprints'),
                  size: Size.infinite,
                  painter: GlowPrintsPainter(prints: List.of(_handPrints)),
                ),
              ),
            ),
          if (_ghost && cfg != null)
            GhostCross(
              key: const Key('road_ghost'),
              seconds: cfg.dark.ghost.seconds,
              fps: cfg.dark.ghost.fps,
              height: cfg.dark.ghost.height,
              y: cfg.dark.ghost.y,
              fromLeft: _ghostFromLeft,
              onGone: _onGhostGone,
            ),
          if (_bubbles.isNotEmpty)
            BubbleStage(
              entries: [
                for (final b in _bubbles)
                  BubbleEntry(
                    id: b.id,
                    speaker: b.speaker,
                    lineKey: b.lineKey,
                    text: b.text,
                    anchor: b.anchor ?? StoryData.instance.speaker('player'),
                    onDone: () => _bubbleClosed(b),
                  ),
              ],
              avoid: cfg != null && _stage == RoadStage.ropes
                  ? (size) => RopeStage.hitRects(size, cfg.ropes)
                  : null,
            ),
          if (_spell != null && cfg != null)
            SafeArea(
              child: Align(
                alignment: const Alignment(0, -0.3),
                child: SpellCards(
                  key: const Key('road_spell_cards'),
                  choice: _spell!,
                  texts: {
                    SpellCardId.right:
                        YagaRoadTexts.resolve('spell', config: cfg),
                    SpellCardId.wrongFront:
                        YagaRoadTexts.resolve('spell_wrong_front', config: cfg),
                    SpellCardId.wrongMoon:
                        YagaRoadTexts.resolve('spell_wrong_moon', config: cfg),
                    SpellCardId.wrongHop:
                        YagaRoadTexts.resolve('spell_wrong_hop', config: cfg),
                  },
                  cfg: cfg.glade.spellCards,
                  chosen: _spellChosen,
                  onTap: _onSpellCard,
                ),
              ),
            ),
          // Wrong-pull flash and the fade into the hut (below the top bar).
          RoadFlash(
            key: const Key('road_wrong_flash'),
            opacity: _flashOpacity,
            duration: Duration(milliseconds: cfg?.wrong.flashMs ?? 400),
          ),
          if (cfg != null)
            LayoutBuilder(
              builder: (_, c) => DoorBurst(
                key: const Key('road_door_burst'),
                on: _leaveOpacity > 0,
                center: CoverMapper(c.biggest)
                    .toScreen(cfg.glade.door.x, cfg.glade.door.y),
                duration: Duration(milliseconds: cfg.hut.openFadeMs),
              ),
            ),
          // Into the light: the screen ends warm, the hut fades in from it.
          RoadFlash(
            key: const Key('road_leave_fade'),
            opacity: _leaveOpacity,
            color: const Color(0xFFFFE6B0),
            curve: const Interval(0.55, 1, curve: Curves.easeIn),
            duration: Duration(milliseconds: cfg?.hut.openFadeMs ?? 700),
          ),
          if (cfg == null || _loadFailed || _waitingHut)
            const ColoredBox(
              key: Key('road_loading'),
              color: _black,
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF8FD6C8)),
              ),
            ),
          // Last, so fog and flashes never cover the controls.
          const TopBar(bookButton: BookButton()),
        ]);
      }),
    );
  }

  /// Background, camera, footprints and fog of the walk (and the dark stage).
  List<Widget> _walkLayers(YagaRoadConfig cfg, Size size, String layout) {
    final focus = cfg.road.focus[layout] ?? const Pt(0.5, 0.5);
    final steps = cfg.road.steps;
    final align = Alignment(2 * focus.x - 1, 2 * focus.y - 1);
    final prints = [
      for (final i in _printIdx)
        GlowPrint(
          at: _imageToScreenFraction(cfg.road.footprints[i], size, focus),
          heightFraction: 0.07,
          rotation: i.isEven ? -0.12 : 0.12,
        ),
    ];

    double level() {
      final e = Curves.easeInOut.transform(_stepAnim.value);
      return (_stepFrom + (_stepTo - _stepFrom) * e) / steps.count;
    }

    return [
      FadeTransition(
        opacity: _fadeIn,
        child: AnimatedBuilder(
          animation: _stepAnim,
          builder: (_, child) {
            final c = level();
            final scale = 1 + steps.cameraZoom * c;
            // Never lift more than the zoom has grown, so no edge shows.
            final rise = math.min(steps.cameraRise * c * size.height,
                (scale - 1) * size.height / 2);
            return Transform.translate(
              offset: Offset(0, -rise),
              child: Transform.scale(scale: scale, child: child),
            );
          },
          child: Stack(fit: StackFit.expand, children: [
            Image.asset(
              cfg.road.backdrop,
              key: const Key('road_background'),
              fit: BoxFit.cover,
              alignment: align,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, __, ___) => const PlaceholderWidget(
                  label: 'yaga_road_bg.webp', color: Color(0xFF2F4A3A)),
            ),
            IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  key: const Key('road_footprints'),
                  size: Size.infinite,
                  painter: GlowPrintsPainter(prints: prints),
                ),
              ),
            ),
          ]),
        ),
      ),
      if (_showFog)
        AnimatedBuilder(
          animation: _stepAnim,
          builder: (_, __) {
            final e = Curves.easeInOut.transform(_stepAnim.value);
            final from = foggedOpacity(cfg.road.fog.startOpacity,
                cfg.road.fog.reducePerStep, _stepFrom);
            final to = foggedOpacity(
                cfg.road.fog.startOpacity, cfg.road.fog.reducePerStep, _stepTo);
            return FadeTransition(
              opacity: _fadeIn,
              child: RoadFog(
                key: const Key('road_fog'),
                config: cfg.road.fog,
                opacity: from + (to - from) * e,
              ),
            );
          },
        ),
    ];
  }

  Widget _ropesLayer(YagaRoadConfig cfg) => RopeStage(
        key: const Key('road_ropes'),
        config: cfg,
        round: _rules!,
        sfx: _sfx!,
        random: _random,
        active: _ropesActive,
        controller: _ropeController,
        onRightPull: _onRightPull,
        onWrongPull: _onWrongPull,
      );

  /// The ripples open the darkness ring by ring onto the glade.
  Widget _gladeLayer(YagaRoadConfig cfg) => AnimatedBuilder(
        animation: _ripple,
        builder: (context, _) => DropRipples(
          key: const Key('road_ripples'),
          t: _ripple.value,
          centre: _rippleCentre,
          child: HutGlade(
            key: const Key('road_glade'),
            config: cfg.glade,
            controller: _hut,
            frameProbe: widget.frameProbe,
            onTurnStart: () => _play('hut_stomp'),
            onDoorTap: _onDoorTap,
          ),
        ),
      );
}
