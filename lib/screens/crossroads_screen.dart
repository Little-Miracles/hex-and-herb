// The async story checks `_go` (mounted and not leaving) before every use of
// `context`; the lint cannot see through that getter.
// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../game/pause_controller.dart';
import '../data/finale_config.dart';
import '../data/guest_data.dart';
import '../data/guest_layout.dart';
import '../data/play_clear_config.dart';
import '../data/progress_reset.dart';
import '../data/recipe_data.dart';
import '../data/revisit_config.dart';
import '../data/scene_data.dart';
import '../data/story_data.dart';
import '../data/wizard_road_config.dart';
import '../data/yaga_kitchen_config.dart';
import '../data/yaga_road_config.dart';
import '../data/yaga_road_texts.dart';
import '../game/ambient_rules.dart';
import '../game/artifacts_state.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/exit_relay.dart';
import '../game/finale/brew_game.dart';
import '../game/finale/crossroads_ticks.dart';
import '../game/finale/finale_progress.dart';
import '../game/finale/give_game.dart';
import '../game/finale/lab_exit.dart';
import '../game/finale/missing_part.dart';
import '../game/finale/quest_plan.dart';
import '../game/finale/warmth_game.dart';
import '../game/frame_cache.dart';
import '../game/hut_exit.dart';
import '../game/journal_state.dart';
import '../game/kitchen_store.dart';
import '../game/place_store.dart';
import '../game/visit_store.dart';
import '../game/path_choice.dart';
import '../game/road_plans.dart';
import '../game/recipe_store.dart';
import '../game/revisit_decision.dart';
import '../game/voice_service.dart';
import '../game/wizard_return_plan.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/ambient_life.dart';
import '../widgets/book_button.dart';
import '../widgets/book_overlay.dart';
import '../widgets/book_fly_animation.dart';
import '../widgets/book_open_sparkles.dart';
import '../widgets/cover_frames.dart';
import '../widgets/crossroads_props.dart';
import '../widgets/dialogue_label.dart';
import '../widgets/finale/brew_layer.dart';
import '../widgets/finale/dawn_overlay.dart';
import '../widgets/finale/give_layer.dart';
import '../widgets/guest_effects.dart';
import '../widgets/guest_stage.dart';
import '../widgets/light_path_painter.dart';
import '../widgets/play/idle_hint_layer.dart';
import '../widgets/play/play_hud.dart';
import '../widgets/play/pulse_glow.dart';
import '../widgets/path_clip_player.dart';
import '../widgets/recipe_page.dart';
import '../widgets/sign_shake.dart';
import '../widgets/smoke_ring.dart';
import '../widgets/story_bubble.dart';
import '../widgets/swaying_signpost.dart';
import '../widgets/top_bar.dart';
import 'wizard_road_screen.dart' show WizardRoadArgs;
import 'place_args.dart';
import 'yaga_road_screen.dart';

/// The interactive crossroads path-selection screen.
///
/// The backdrop is the last frame of the card players (Dragon and Forest
/// Keeper at the stump), covering the whole screen. Positions come from
/// `assets/data/scenes/crossroads.json`. Three path affordances:
/// - Left   → Wizard's Workshop  ([Routes.wizard])
/// - Right  → Baba Yaga's Hut   ([Routes.yaga])
/// - Centre → the far glowing pumpkin, the wrong path: back to the title
///            (stack cleared so Back doesn't bring the player here).
///
/// When [zoomOut] is true (coming from the intro) the camera starts close on
/// the tablecloth and pulls back to the whole crossroads.
///
/// When [playStory] is true the rules (scene 4) and the first guest, the
/// Water Spirit (scene 5), play after the pull-back; the paths cannot be
/// tapped until they are over.
class CrossroadsScreen extends StatefulWidget {
  const CrossroadsScreen(
      {super.key,
      this.zoomOut = false,
      this.playStory = false,
      @visibleForTesting this.scene,
      this.startUnlocked = false,
      @visibleForTesting this.frameProbe,
      this.onFinale,
      this.openFinaleBook = false,
      this.resume,
      @visibleForTesting this.quest,
      @visibleForTesting this.brewConfig,
      @visibleForTesting this.journal,
      @visibleForTesting this.satchel,
      @visibleForTesting this.finaleProgress,
      @visibleForTesting this.play,
      @visibleForTesting this.onSound});

  final bool zoomOut;
  final bool playStory;

  /// Tests pass the scene so nothing is read from the asset bundle.
  final SceneDef? scene;

  /// The path choice open at once, without the story (tests, and the
  /// "ready at the crossroads" debug jump of 24 Nov).
  final bool startUnlocked;

  /// Tests replace the "does this frame decode" check (see [decodableFrames]).
  final Future<bool> Function(String path)? frameProbe;

  /// Called after the Dragon's dawn line, when the elixir was given. The
  /// finished book is opened from here.
  final VoidCallback? onFinale;

  /// Open the finished book at once (the "Final book" debug jump); the
  /// crossroads goes to dawn when it closes.
  final bool openFinaleBook;

  /// "Continue" from the title: the crossroads opens this scene at once
  /// (the way back from it works as usual) instead of the path choice.
  final Place? resume;

  /// Tests pass the quest, the brew data, the journal, the satchel and the
  /// finale progress; the app reads the shared ones.
  final QuestDef? quest;
  final BrewConfig? brewConfig;
  final JournalState? journal;
  final ArtifactsState? satchel;
  final FinaleProgress? finaleProgress;

  /// Tests pass the shared play rules; the app reads the file.
  final PlayClearConfig? play;

  /// Tests read the asset path of a refusal sound that was started (sound on).
  final void Function(String path)? onSound;

  @override
  State<CrossroadsScreen> createState() => _CrossroadsScreenState();
}

class _CrossroadsScreenState extends State<CrossroadsScreen>
    with TickerProviderStateMixin {
  static const String _cloth = 'assets/images/crossroads/tablecloth_37.webp';

  late final AnimationController _zoom;
  late final AnimationController _pulse;
  late final AnimationController _glow; // a path glows, 0.5 s
  late final AnimationController _mistFade; // the mist spot appears, 0.7 s
  late final AnimationController _mistClock; // its sway, 2.5 s
  // The camera glides in to the stump (1) and back to the whole crossroads (0).
  late final AnimationController _focus;
  final GlobalKey _bookKey = GlobalKey();
  final GlobalKey<GuestStageState> _guestKey = GlobalKey<GuestStageState>();
  SceneDef? _scene;
  AudioState? _audio;

  // The path choice: swaying signs, light path, clip, route.
  PathChoice _paths = PathChoice();
  String? _lifted; // id of the tapped sign
  List<Offset>? _lightPoints; // the light path is running
  List<String>? _clipFrames; // the clip is playing
  double _clipFps = 6;
  bool _hideOverlays = false; // all Code_Overlays are hidden during a clip
  bool _preloaded = false;

  // A done road is refused: the keeper's clip and line, or a shaking sign.
  bool _revisitBusy = false;
  List<String>? _revisitFrames;
  double _revisitFps = RevisitConfig.defaultFps;
  Completer<void>? _revisitClip;
  String? _shakeId; // id of the sign that shakes (no clip to show)
  late final AnimationController _shake;

  bool _leaving = false;
  bool _storyActive = false;
  bool _avoidCard = false; // bubbles keep off the guest card

  // Scene 6: the recipe page, its sparkles, the smoke ring and the flying book.
  static const String _recipeId = 'vodyanoy_elixir';
  static const Alignment _focusAlign = Alignment(0.0, 0.15);
  bool _showRecipe = false;
  bool _showSparkles = false;
  bool _avoidRecipe = false; // bubbles keep off the recipe page
  Rect? _recipeRect;
  Offset? _smokeOrigin;
  int _smokeSerial = 0;
  _FlyRequest? _fly;
  Completer<void>? _recipeWritten;
  Completer<void>? _flyDone;
  String? _glowId;
  Size? _stageSize; // the size the stage was last laid out at

  final List<_BubbleRequest> _bubbles = [];
  int _bubbleId = 0;

  // The finale: the brew and the give step (spec finale-vodyanoy).
  static const String _guestId = 'vodyanoy';
  static const String _guestTaskId = 'guest_vodyanoy';
  QuestDef? _quest;
  BrewConfig? _brewCfg;
  WarmthGame? _warm;
  BrewGame? _brew;
  GiveGame? _give;
  bool _finaleBusy = false;
  bool _brewShown = false; // the cauldron stands in front of the stump
  bool _gaugeShown = false;
  bool _stripShown = false;
  bool _giveShown = false;
  bool _giving = false; // the elixir was tapped with the oil given
  bool _elixirTapped = false;
  bool _hintShown = false;
  bool _tooHotShown = false;
  // The ending: the finished book closed, the stage is empty, it is dawn.
  bool _dawn = false;
  bool _playingAgain = false;
  late final AnimationController _dawnFade; // tint and button, 1.5 s
  late final Animation<double> _dawnButton; // the button shows in 0.6 s
  int _hintSerial = 0;

  // The play rules: the goal line, the sign pulse and the idle hint.
  PlayClearConfig _play = PlayClearConfig.lastGood ?? const PlayClearConfig();
  late final AnimationController _pulseClock; // one clock for every glow
  Set<String> _pulseSigns = const <String>{}; // signs that glow (Keeper line)
  Timer? _signTimer;

  JournalState get _journal => widget.journal ?? JournalState.instance;
  ArtifactsState get _satchel => widget.satchel ?? ArtifactsState.instance;
  FinaleProgress get _finale =>
      widget.finaleProgress ?? FinaleProgress.instance;

  final math.Random _random = math.Random();

  bool get _go => mounted && !_leaving;

  @override
  void initState() {
    super.initState();
    _zoom = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
      value: widget.zoomOut ? 0.0 : 1.0,
    );
    _focus = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _dawnFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _dawnButton = CurvedAnimation(
      parent: _dawnFade,
      curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    _glow = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _mistFade = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
    _mistClock = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2500))
      ..repeat();
    _pulseClock = makePulseClock(this);
    _shake = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 450));
    _satchel.addListener(_rebuild);
    _loadPlay();
    if (widget.startUnlocked) _paths.unlock();
    final given = widget.scene;
    if (given != null) {
      _scene = given;
      WidgetsBinding.instance.addPostFrameCallback((_) => _start(given));
    } else {
      SceneDef.load('assets/data/scenes/crossroads.json').then((def) {
        if (!mounted) return;
        setState(() => _scene = def);
        _start(def);
      });
    }
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _loadPlay() async {
    try {
      final play = widget.play ?? await PlayClearConfig.load();
      if (mounted && play != null) setState(() => _play = play);
    } catch (_) {/* the defaults stay; a missing text shows the marker */}
  }

  Future<void> _start(SceneDef def) async {
    if (widget.resume != null) {
      await _continueInto(widget.resume!);
      return;
    }
    PlaceStore.instance.save(Routes.crossroads);
    // Do not wait forever for a picture that is slow to decode.
    await precacheImage(AssetImage(def.backdrop), context)
        .timeout(const Duration(seconds: 3), onTimeout: () {})
        .catchError((_) {});
    if (!mounted) return;
    if (widget.zoomOut) {
      try {
        await _zoom.forward().orCancel;
      } on TickerCanceled {
        return;
      }
    }
    var storyPlayed = false;
    if (widget.playStory && _go) {
      await _runStory();
      storyPlayed = true;
    } else if (_go) {
      _unlock();
    }
    // The goal line needs the quest texts.
    if (_go) {
      await _ensureFinale();
      if (mounted) setState(() {});
    }
    // Resume the brew or the give step after a reload (nothing happens when
    // the player carries nothing of it).
    if (_go && widget.openFinaleBook) {
      await _ensureFinale();
      if (_go) _openFinaleBook();
    } else if (_go) {
      // The opening story just explained the quest: no missing-part line
      // after it in the same visit.
      await _finaleStep(afterStory: storyPlayed);
    }
  }

  /// The choice is open: signs sway and the clips load quietly.
  void _unlock() {
    _paths.unlock();
    if (mounted) setState(() {});
    _preloadClips();
  }

  Iterable<String> get _allClipFrames =>
      (_scene?.paths.entries ?? const <MapEntry<String, PathDef>>[])
          .where((e) => e.key != PathChoice.centre)
          .expand((e) => e.value.frames);

  void _preloadClips() {
    if (_preloaded || !mounted) return;
    _preloaded = true;
    preloadFrames(context, _allClipFrames.toList()).ignore();
  }

  /// A tap on a sign or on the centre pumpkin.
  void _onSignTap(String? id) {
    // One refusal at a time: no stacking of clips, sounds or bubbles.
    if (id == null || _leaving || _revisitBusy) return;
    _stopSignPulse();
    if (_paths.phase == PathPhase.waiting) {
      final ticks = crossroadsTicks(_satchel);
      final outcome = decideRevisit(
          wizardDone: ticks.star, yagaDone: ticks.herbs, road: id);
      if (outcome != RevisitOutcome.open) {
        _refuse(id, outcome).ignore();
        return;
      }
    }
    switch (_paths.tap(id)) {
      case PathTapResult.ignored:
        return;
      case PathTapResult.openedCentre:
        Navigator.pushNamedAndRemoveUntil(context, Routes.title, (_) => false);
      case PathTapResult.startedLightPath:
        final def = _scene?.paths[id];
        setState(() {
          _lifted = id;
          _lightPoints = def?.light ?? const <Offset>[];
        });
      case PathTapResult.openedShortcut:
        // Back from a road: no light, no clip. The Yaga road goes straight
        // to the ropes, the Wizard's road straight to the star space.
        _openRoute(null, id,
            args: id == PathChoice.wizard
                ? const WizardRoadArgs(startAtStarSpace: true)
                : const YagaRoadArgs(startAtRopes: true));
    }
  }

  /// A tap on a road that is already done: the road stays closed. The keeper
  /// of the road plays his clip and says one line (a fairy-tale warning only;
  /// nothing is taken away). Without a decodable clip the sign shakes.
  Future<void> _refuse(String id, RevisitOutcome outcome) async {
    _revisitBusy = true;
    try {
      await StoryData.instance.load();
      if (!_go) return;
      final cfg = StoryData.instance.revisit;
      final keeper = cfg.keepers[id];
      final all = outcome == RevisitOutcome.refuseAll;
      _playRevisitSound(all ? cfg.soundAll : cfg.soundOne);

      final frames = keeper == null
          ? <String>[]
          : await decodableFrames(context, keeper.frames,
              probe: widget.frameProbe);
      if (!_go) return;
      Completer<void>? clip;
      if (frames.isNotEmpty) {
        clip = _revisitClip = Completer<void>();
        setState(() {
          _revisitFrames = frames;
          _revisitFps = cfg.fps;
          _hideOverlays = true;
        });
      } else {
        _shake.duration = Duration(milliseconds: cfg.shakeMs);
        setState(() => _shakeId = id);
        _shake.forward(from: 0);
      }

      final who =
          keeper?.who ?? (id == PathChoice.wizard ? 'dragon' : 'keeper');
      final lineKey = all ? cfg.lineAll : keeper?.line;
      final text = lineKey == null ? '' : StoryData.instance.line(lineKey);
      final size = _stageSize ?? MediaQuery.of(context).size;
      // The bubble is silent: a voice would replace the sound effect on the
      // single audio player.
      final say = text.isEmpty
          ? Future<void>.value()
          : _sayText('${who}_road', text,
              anchor: _faceAnchor(size, who), voice: false);
      await Future.wait<void>([say, if (clip != null) clip.future]);
    } finally {
      _endRevisitClip();
      if (mounted && _shakeId != null) setState(() => _shakeId = null);
      _revisitBusy = false;
    }
  }

  void _playRevisitSound(String path) {
    final audio = _audio;
    if (path.isEmpty || audio == null || !audio.isSoundOn) return;
    widget.onSound?.call(path);
    AudioService.instance.playOnce(path, audio).ignore();
  }

  /// The keeper's clip is over (or the screen goes away): show the crossroads
  /// again. Safe to call twice.
  void _endRevisitClip() {
    final clip = _revisitClip;
    _revisitClip = null;
    if (_revisitFrames != null) {
      _revisitFrames = null;
      if (mounted) setState(() => _hideOverlays = false);
    }
    if (clip != null && !clip.isCompleted) clip.complete();
  }

  /// The light reached the forest: play the clip, or go straight to the route
  /// when no frame can be shown.
  Future<void> _onLightReached() async {
    final id = _paths.chosen;
    if (id == null || _paths.phase != PathPhase.lifting) return;
    final def = _scene?.paths[id];
    final frames = def == null
        ? <String>[]
        : await decodableFrames(context, def.frames, probe: widget.frameProbe);
    if (!_go) return;
    if (frames.isEmpty) {
      setState(() => _lightPoints = null);
      _paths.clipSkipped();
      await _openRoute(def, id);
      return;
    }
    setState(() {
      _lightPoints = null;
      _clipFrames = frames;
      _clipFps = def!.fps;
      _hideOverlays = true;
    });
    _paths.lightReachedForest();
  }

  Future<void> _onClipFinished() async {
    final id = _paths.chosen;
    if (id == null || _paths.phase != PathPhase.clip) return;
    _paths.clipFinished();
    await _openRoute(_scene?.paths[id], id);
  }

  /// True when Baba Yaga's hut is finished (yarn ball given): her sign then
  /// goes straight into the hut, no ropes. The journal is asked first, so
  /// nothing is read before the base was made.
  Future<bool> _hutFinished() async {
    if (!(_journal.entry(KitchenStore.baseTaskId)?.done ?? false)) return false;
    try {
      final kc = YagaKitchenConfig.lastGood ?? await YagaKitchenConfig.load();
      return (await KitchenStore.instance.open(kc)).finished;
    } catch (_) {
      return false;
    }
  }

  /// "Continue": opens the saved scene right away.
  Future<void> _continueInto(Place place) async {
    if (place.route == Routes.crossroads) {
      PlaceStore.instance.save(Routes.crossroads);
      _unlock();
      await _finaleStep();
      return;
    }
    final id = (place.route == Routes.yaga || place.route == Routes.yagaHut)
        ? PathChoice.yaga
        : PathChoice.wizard;
    _paths.unlock();
    await _openRoute(null, id,
        route: place.route, args: placeArguments(place));
  }

  Future<void> _openRoute(PathDef? def, String id,
      {Object? args, String? route}) async {
    evictFrames(_allClipFrames);
    if (route == null &&
        id == PathChoice.yaga &&
        await _hutFinished()) {
      route = Routes.yagaHut;
      args = null;
    }
    route ??=
        def?.route ?? (id == PathChoice.yaga ? Routes.yaga : Routes.wizard);
    ExitRelay.clear();
    final back = Navigator.pushNamed<Object?>(context, route, arguments: args);
    _paths.routeOpened();
    // A road that replaces itself with the hut or the laboratory completes
    // this future at once with null; the relay waits for the real exit.
    final result = await ExitRelay.settle(await back);
    // Routes may be typed differently; only a RoadExit or a WizardExit means
    // "sent back".
    final exit = result is RoadExit ? result : null;
    final wizardExit = result is WizardExit ? result : null;
    final hutExit = result is HutExit ? result : null;
    final labExit = result is LabExit ? result : null;
    if (!_go) return;
    PlaceStore.instance.save(Routes.crossroads);
    // The player came back: the choice opens again.
    setState(() {
      _paths = PathChoice();
      _lifted = null;
      _lightPoints = null;
      _clipFrames = null;
      _hideOverlays = false;
      _preloaded = false;
      _glowId = null;
    });
    _glow.value = 0;
    if (exit != null) {
      await _runReturn(exit);
    } else if (wizardExit != null) {
      await _runWizardReturn(wizardExit);
    } else if (hutExit == HutExit.leftWithBase) {
      await _runHutReturn();
    } else if (labExit != null) {
      await _runLabReturn(labExit);
    } else {
      _unlock();
      await _finaleStep();
    }
  }

  /// The Yaga road sent the player back: a helper talks, then the Baba Yaga
  /// sign glows and opens the shortcut to the ropes.
  Future<void> _runReturn(RoadExit exit) async {
    _paths.unlock();
    _paths.holdForHelpers();
    if (mounted) setState(() {});
    _preloadClips();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    if (exit == RoadExit.wizardAnger) {
      await _sayText('dragon_road', YagaRoadTexts.resolve('dragon_anger'));
      await _sayText('keeper_road', YagaRoadTexts.resolve('keeper_anger'));
    } else {
      final lines = YagaRoadConfig.lastGood?.wrong.lines ?? const <String>[];
      if (lines.isNotEmpty) {
        final helper = pickOne(_random, const ['dragon_road', 'keeper_road']);
        // Wrong pulls take the lines in order, so three pulls give three
        // different lines.
        final visits = VisitStore.instance;
        await _sayText(
            helper,
            visits.loaded
                ? VisitStore.line(lines, visits.count(VisitStore.wrongRopePulls))!
                : pickOne(_random, lines));
      }
    }
    if (!_go) return;
    _paths.openShortcut(yagaOnly: exit == RoadExit.wizardAnger);
    // The glow is not reversed: it stays until the tap or leaving.
    setState(() => _glowId = 'glow_yaga');
    _glow.forward(from: 0);
    await _finaleStep();
  }

  /// The player left Baba Yaga's hut with the herbal base made: the Dragon or
  /// the Leshy says one line, then the signs work as usual.
  Future<void> _runHutReturn() async {
    _paths.unlock();
    _paths.holdForHelpers();
    if (mounted) setState(() {});
    _preloadClips();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    YagaKitchenConfig? kitchen = YagaKitchenConfig.lastGood;
    try {
      kitchen ??= await YagaKitchenConfig.load();
    } catch (_) {
      kitchen = null; // no line without the data
    }
    if (kitchen != null) {
      final helper = pickOne(_random, const ['dragon_road', 'keeper_road']);
      await _sayText(helper, kitchen.text('back_from_yaga_base'));
    }
    if (!_go) return;
    _paths.releaseHelpers();
    if (mounted) setState(() {});
    await _finaleStep();
  }

  /// The laboratory sent the player back. With the Magician's part a helper
  /// says the line; then the quest decides: the hints, or the brew.
  Future<void> _runLabReturn(LabExit exit) async {
    _paths.unlock();
    _paths.holdForHelpers();
    if (mounted) setState(() {});
    _preloadClips();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    if (exit == LabExit.leftWithEssence && await _ensureFinale()) {
      final helper = pickOne(_random, const ['dragon_road', 'keeper_road']);
      await _sayText(helper, _quest!.text('back_with_essence'));
    }
    if (!_go) return;
    _paths.releaseHelpers();
    if (mounted) setState(() {});
    await _finaleStep();
  }

  /// The Wizard's road sent the player back (a wrong gate, or Baba Yaga's
  /// kick): a helper teases, then the Wizard sign glows and opens the
  /// shortcut to the star space.
  Future<void> _runWizardReturn(WizardExit exit) async {
    _paths.unlock();
    _paths.holdForHelpers();
    if (mounted) setState(() {});
    _preloadClips();
    final visits = VisitStore.instance;
    final plan = WizardReturnPlan.make(_random, exit, WizardRoadConfig.lastGood,
        turn: visits.loaded && exit == WizardExit.yagaKick
            ? visits.count(VisitStore.yagaKicks)
            : null);
    final helper = plan.helper;
    final line = plan.line;
    if (helper != null && line != null) {
      await StoryData.instance.load();
      await VoiceService.instance.load();
      await _sayText(helper, line);
    }
    if (!_go) return;
    _paths.openShortcut(target: PathChoice.wizard);
    // The glow is not reversed: it stays until the tap or leaving.
    setState(() => _glowId = 'glow_wizard');
    _glow.forward(from: 0);
    await _finaleStep();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _audio = AudioStateScope.maybeOf(context);
  }

  @override
  void dispose() {
    _leaving = true;
    for (final b in _bubbles) {
      if (!b.done.isCompleted) b.done.complete();
    }
    for (final c in [_recipeWritten, _flyDone, _revisitClip]) {
      if (c != null && !c.isCompleted) c.complete();
    }
    _signTimer?.cancel();
    _satchel.removeListener(_rebuild);
    _pulseClock.dispose();
    _shake.dispose();
    _warm?.dispose();
    _brew?.dispose();
    _give?.dispose();
    _zoom.dispose();
    _focus.dispose();
    _dawnFade.dispose();
    _pulse.dispose();
    _glow.dispose();
    _mistFade.dispose();
    _mistClock.dispose();
    super.dispose();
  }

  // ── The finale: the brew and the give step ───────────────────────────────

  /// Is there anything of the finale to do? (Cheap: no file is read.)
  bool get _mayHaveFinale =>
      _finale.phase != FinalePhase.none ||
      _journal.has(_guestTaskId) ||
      _satchel.carried.any((i) => const {
            BrewGame.baseId,
            BrewGame.partId,
            GiveGame.elixirId,
          }.contains(i.id));

  /// Reads the quest and the brew data once. False when either is missing:
  /// the crossroads then stays what it was.
  Future<bool> _ensureFinale() async {
    _quest ??= widget.quest;
    _brewCfg ??= widget.brewConfig;
    try {
      await _finale.load();
      _quest ??= await QuestDef.load(_guestId);
      _brewCfg ??= await BrewConfig.load(_guestId);
    } catch (e) {
      debugPrint('[Crossroads] finale data could not be read: $e');
    }
    return _quest != null && _brewCfg != null;
  }

  /// Asks the quest what comes next and does it.
  Future<void> _finaleStep({bool afterStory = false}) async {
    if (!_go || _finaleBusy || !_mayHaveFinale) return;
    _finaleBusy = true;
    try {
      if (!await _ensureFinale() || !_go) return;
      await StoryData.instance.load();
      await VoiceService.instance.load();
      final quest = _quest!;
      switch (QuestPlan(quest, _finale, _satchel).next()) {
        case CrossroadsAction.none:
          return;
        case CrossroadsAction.hintNeedMagician:
          if (!afterStory) {
            await _missingLine(
                MissingPart.herbsOnly, quest.text('need_magician'));
          }
        case CrossroadsAction.hintNeedHerbs:
          if (!afterStory) {
            await _missingLine(MissingPart.starOnly, quest.text('need_herbs'));
          }
        case CrossroadsAction.hintNeedBoth:
          if (!afterStory) {
            await _missingLine(MissingPart.neither, quest.text('need_both'));
          }
        case CrossroadsAction.startBrew:
          await _startBrew(resume: false);
        case CrossroadsAction.resumeBrew:
          await _startBrew(resume: true);
        case CrossroadsAction.startGive:
          await _startGive();
        case CrossroadsAction.finale:
          await _dawnLine();
      }
    } finally {
      _finaleBusy = false;
    }
  }

  /// The Keeper names what is missing; the signs to visit glow with the line
  /// and stop when its bubble closes, on a sign tap, or after the time limit.
  Future<void> _missingLine(MissingPart part, String text) async {
    await _sayText('keeper_road', text,
        onStart: () => _startSignPulse(signsToPulse(part)));
    _stopSignPulse();
  }

  void _startSignPulse(Set<String> signs) {
    _signTimer?.cancel();
    if (!mounted || signs.isEmpty) return;
    setState(() => _pulseSigns = signs);
    _signTimer =
        PausableTimer(Duration(milliseconds: _play.signPulseMaxMs), _stopSignPulse);
  }

  void _stopSignPulse() {
    _signTimer?.cancel();
    _signTimer = null;
    if (mounted && _pulseSigns.isNotEmpty) {
      setState(() => _pulseSigns = const <String>{});
    }
  }

  /// The cauldron appears, the Keeper and then the Dragon say their lines
  /// (not again after a reload), and the warmth gauge opens.
  Future<void> _startBrew({required bool resume}) async {
    final cfg = _brewCfg;
    if (cfg == null || _brewShown) return;
    final warm = _warm = WarmthGame(cfg, _journal);
    final brew = _brew = BrewGame(cfg, _journal, _satchel);
    final progress = _finale;
    final warmed = progress.phase.index >= FinalePhase.warm.index;
    if (warmed) warm.markDone();
    if (progress.baseAdded) {
      brew.restore(baseAdded: true, stirs: progress.stirs);
    }
    brew.addListener(_saveBrew);
    brew.addListener(_rebuild);
    warm.onTooHot = _onTooHot;
    setState(() {
      _brewShown = true;
      _stripShown = warmed;
    });
    if (!resume) {
      progress.advance(FinalePhase.brewStarted);
      // The signs wait while the two lines are said, one after the other.
      _paths.holdForHelpers();
      await _sayText('keeper_road', cfg.text('start_keeper'));
      if (!_go) return;
      await _sayText('dragon_road', cfg.text('start_dragon'));
      if (!_go) return;
      _paths.releaseHelpers();
    }
    if (mounted) setState(() => _gaugeShown = !warmed);
  }

  void _saveBrew() {
    final brew = _brew;
    if (brew == null) return;
    _finale.saveBrew(stirs: brew.stirs, baseAdded: brew.baseAdded);
  }

  /// The red zone: one "Too hot!" line, never two bubbles of it at once.
  void _onTooHot() {
    final cfg = _brewCfg;
    if (cfg == null || _tooHotShown || !_go) return;
    _tooHotShown = true;
    _sayText('keeper_road', cfg.text('too_hot'))
        .whenComplete(() => _tooHotShown = false);
  }

  /// The water is warm: the Dragon says so and the strip slides in.
  void _onWarmDone() {
    final cfg = _brewCfg;
    if (cfg == null || !_go) return;
    _finale.advance(FinalePhase.warm);
    setState(() {
      _gaugeShown = false;
      _stripShown = true;
    });
    _sayText('dragon_road', cfg.text('warm_done')).ignore();
  }

  /// The Magician's part was added: the Keeper says the elixir is ready,
  /// then Vodyanoy's window opens for the give step.
  Future<void> _onMixed() async {
    final cfg = _brewCfg;
    if (cfg == null || !_go) return;
    _finale.advance(FinalePhase.mixed);
    setState(() => _stripShown = false);
    await _sayText('keeper_road', cfg.text('elixir_ready'));
    if (!_go) return;
    await _startGive();
  }

  /// Vodyanoy's window opens again, shivering, with the spoon and the glass.
  Future<void> _startGive() async {
    final cfg = _brewCfg;
    if (cfg == null || _give != null || !_go) return;
    final size = _stageSize ?? MediaQuery.of(context).size;
    final def = _scene?.windows[sceneLayoutFor(size.width / size.height)];
    if (def == null) return;
    // The guest card needs his data (not loaded when the story was skipped).
    await GuestData.instance.load();
    if (!_go) return;
    final give = _give = GiveGame(_journal, _satchel);
    give.addListener(_rebuild);
    if (_finale.oilGiven) give.restore(oilGiven: true);
    // The signs wait for the rest of the story.
    _paths.holdForHelpers();
    setState(() {
      _brewShown = false;
      _gaugeShown = false;
      _stripShown = false;
      _avoidCard = true;
    });
    await _guestKey.currentState?.reopenForGive();
    // The spoon and the glass appear once the window and the card are there.
    if (_go) setState(() => _giveShown = true);
  }

  void _onGiveOil() {
    if (_give?.tapOil() == GiveResult.oilGiven) {
      _finale.saveBrew(oilGiven: true);
    }
  }

  Future<void> _onGiveElixir() async {
    final cfg = _brewCfg;
    final give = _give;
    if (cfg == null || give == null || _giving || !_go) return;
    final size = _stageSize ?? MediaQuery.of(context).size;
    final def = _scene?.windows[sceneLayoutFor(size.width / size.height)];
    if (def == null) return;
    final anchor = _vodyanoyAnchor(size, def);

    if (!give.oilGiven) {
      // The oil comes first: a hint, nothing lost.
      give.tapElixir();
      setState(() => _hintSerial++);
      if (_hintShown) return;
      _hintShown = true;
      await _sayText('vodyanoy', cfg.giveText('elixir_first'), anchor: anchor);
      _hintShown = false;
      return;
    }

    _giving = true;
    setState(() => _elixirTapped = true);
    // He warms up first; the task is completed when the warm frame shows.
    await _guestKey.currentState?.playWarm();
    if (!_go) return;
    give.tapElixir();
    _finale.advance(FinalePhase.given);
    await _sayText('vodyanoy', cfg.giveText('thanks'), anchor: anchor);
    if (!_go) return;
    await _guestKey.currentState?.closeWindow();
    if (!_go) return;
    setState(() {
      _giveShown = false;
      _avoidCard = false;
    });
    await _dawnLine();
  }

  /// The Dragon's dawn line; then the finale hook (the book opens from it).
  Future<void> _dawnLine() async {
    final cfg = _brewCfg;
    if (cfg == null || !_go) return;
    final size = _stageSize ?? MediaQuery.of(context).size;
    await _sayText('dragon_road', cfg.giveText('dawn'),
        anchor: _faceAnchor(size, 'dragon'));
    if (!_go) return;
    _finale.advance(FinalePhase.finale);
    await _wait(500);
    if (!_go) return;
    (widget.onFinale ?? _openFinaleBook)();
  }

  /// The finished book opens on the Recipes tab by itself; closing it brings
  /// the dawn.
  void _openFinaleBook() {
    if (!mounted) return;
    BookOverlay.open(
      context,
      initialTab: BookTab.recipes,
      finale: true,
      onClosed: _enterDawn,
    );
  }

  /// The empty stage with a warm tint and the Play again button.
  void _enterDawn() {
    if (!mounted || _dawn) return;
    for (final b in _bubbles) {
      if (!b.done.isCompleted) b.done.complete();
    }
    setState(() {
      _bubbles.clear();
      _dawn = true;
    });
    _dawnFade.forward();
  }

  /// Play again: forget everything, then the title screen. A failure while
  /// forgetting never stops the player (nothing is shown).
  Future<void> _playAgain() async {
    if (_playingAgain) return;
    _playingAgain = true;
    try {
      await resetAll();
    } catch (_) {/* the title opens anyway */}
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, Routes.title, (_) => false);
  }

  // ── The story: scene 4 (the rules) and scene 5 (the first guest) ──────────

  static const List<String> _ruleSpeakers = [
    'dragon_road',
    'keeper_road',
    'dragon_road',
    'keeper_road',
    'dragon_road',
    'keeper_road',
    'dragon_road',
    'player',
  ];

  Future<void> _wait(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Future<void> _pause(String key) => _wait(StoryData.instance.pauseMs(key));

  Future<void> _say(String speaker, String key,
          {SpeakerAnchor? anchor, VoidCallback? onStart}) =>
      _sayText(speaker, StoryData.instance.line(key),
          lineKey: key, anchor: anchor, onStart: onStart);

  /// A line whose text is not in [StoryData] (the Yaga road texts).
  Future<void> _sayText(String speaker, String text,
      {String? lineKey,
      SpeakerAnchor? anchor,
      VoidCallback? onStart,
      bool voice = true}) async {
    if (!_go) return;
    final done = Completer<void>();
    setState(() => _bubbles.add(_BubbleRequest(
          ++_bubbleId,
          speaker,
          text,
          anchor ?? StoryData.instance.speaker(speaker),
          done,
          lineKey,
          voice: voice,
        )));
    onStart?.call();
    await done.future;
    if (_go) await _wait(150);
  }

  void _bubbleClosed(_BubbleRequest request) {
    if (!mounted || !_bubbles.any((b) => b.id == request.id)) return;
    setState(() => _bubbles.removeWhere((b) => b.id == request.id));
    if (!request.done.isCompleted) request.done.complete();
  }

  /// Makes one path glow softly for a moment.
  void _glowPath(String id) {
    setState(() => _glowId = id);
    _glow.forward(from: 0);
    Future<void>.delayed(const Duration(milliseconds: 3200), () {
      if (mounted) _glow.reverse();
    });
  }

  SpeakerAnchor _vodyanoyAnchor(Size size, GuestWindowDef def) {
    final guest = GuestGeometry.inWindow(size, def);
    final head = GuestGeometry.head(guest);
    return SpeakerAnchor(
      onImage: false,
      x: head.dx / size.width,
      y: head.dy / size.height,
      side: def.bubbleSide,
      color: kTealGlow,
      faceW: guest.width * 0.7 / size.height,
      faceH: guest.height * 0.3 / size.height,
    );
  }

  /// The tail aims at the centre of the face rectangle of [who] (`faces` in
  /// crossroads.json), so its tip lands on the face on every screen shape.
  /// Side and colour stay those of the speaker (`<who>_road`).
  SpeakerAnchor _faceAnchor(Size size, String who) {
    final base = StoryData.instance.speaker('${who}_road');
    final f = _scene?.faces[who];
    if (f == null) return base;
    final face = GuestGeometry.onBackdrop(size, f);
    final centre = _viewPoint(face.center, size);
    final k = _focusScale;
    return SpeakerAnchor(
      onImage: false,
      x: centre.dx / size.width,
      y: centre.dy / size.height,
      side: base.side,
      color: base.color,
      faceW: face.width * k / size.height,
      faceH: face.height * k / size.height,
    );
  }

  /// The camera scale now (1 = the whole crossroads, 1.9 = at the stump).
  double get _focusScale => _scaleAt(_focus.value);

  static double _scaleAt(double t) => 1.0 + 0.9 * Curves.easeInOut.transform(t);

  /// Where a point of the whole crossroads is on screen at camera value [t]
  /// (default: now). Keeps bubble tails and the book on the picture.
  Offset _viewPoint(Offset p, Size size, {double? t}) {
    final k = _scaleAt(t ?? _focus.value);
    final o = Offset(
      size.width / 2 * (1 + _focusAlign.x),
      size.height / 2 * (1 + _focusAlign.y),
    );
    return o + (p - o) * k;
  }

  /// Vodyanoy's waiting place: the bubble sits beside his head.
  SpeakerAnchor _waitAnchor(Size size) {
    final scene = _scene!;
    final layout = sceneLayoutFor(size.width / size.height);
    final item = scene.item(layout, 'guest_wait');
    final win = scene.windows[layout];
    final guest = GuestGeometry.waiting(size, item!);
    final head = _viewPoint(GuestGeometry.head(guest), size);
    return SpeakerAnchor(
      onImage: false,
      x: head.dx / size.width,
      y: head.dy / size.height,
      side: win?.bubbleSide ?? 'right',
      color: kTealGlow,
      faceW: guest.width * 0.7 * _focusScale / size.height,
      faceH: guest.height * 0.3 * _focusScale / size.height,
    );
  }

  /// Where the book lies on screen when the camera is at the stump.
  Rect _recipeRectFor(Size size) {
    final scene = _scene!;
    final layout = sceneLayoutFor(size.width / size.height);
    final candle = scene.stumpProps[layout]?['candle'];
    final base =
        CoverMapper(size).toScreen(candle?.x ?? 0.5, candle?.y ?? 0.55);
    final centre = _viewPoint(base, size, t: 1.0);
    final w = (size.width * 0.5 < size.height * 0.9
            ? size.width * 0.5
            : size.height * 0.9)
        .clamp(200.0, size.width - 16);
    final h = w * 0.62;
    final top = (centre.dy - h / 2)
        .clamp(TopBar.barHeight + 8, (size.height - h - 8).clamp(0.0, 1e9));
    final left = (centre.dx - w / 2).clamp(8.0, (size.width - w - 8));
    return Rect.fromLTWH(left, top, w, h);
  }

  Future<void> _runStory() async {
    await StoryData.instance.load();
    await VoiceService.instance.load();
    await GuestData.instance.load();
    await JournalState.instance.load();
    if (!_go) return;
    setState(() => _storyActive = true);
    await _pause('after_pullback');

    // Scene 4: the rules.
    for (var i = 0; i < _ruleSpeakers.length; i++) {
      if (!_go) return;
      await _say(
        _ruleSpeakers[i],
        'rules_${i + 1}',
        // The Keeper names the right path, the Dragon the left one.
        onStart: switch (i) {
          3 => () => _glowPath('glow_yaga'),
          4 => () => _glowPath('glow_wizard'),
          _ => null,
        },
      );
    }
    if (!_go) return;
    await _pause('before_guest');
    if (!_go) return;

    // Scene 5: the first guest.
    final audio = _audio;
    if (audio != null) {
      // Far away, but still clearly heard.
      VoiceService.instance
          .speakFile('voice_vodyanoy', audio, volume: 0.8)
          .ignore();
    }
    _mistFade.forward(from: 0);
    await _wait(2600);
    await _say('keeper_road', 'guest_hush');
    if (!_go) return;

    final size = _stageSize ?? MediaQuery.of(context).size;
    final def = _scene!.windows[sceneLayoutFor(size.width / size.height)];
    if (def == null) return;
    _mistFade.reverse();
    await _guestKey.currentState?.openWindow();
    if (!_go) return;
    // The card slides in beside him; his bubble keeps off it.
    await _guestKey.currentState?.showCard();
    if (!_go) return;
    _avoidCard = true;
    await _say(
      'vodyanoy',
      'vodyanoy_hello',
      anchor: _vodyanoyAnchor(size, def),
    );
    _avoidCard = false;
    if (!_go) return;
    // The window closes first; only then the Dragon answers, beside himself.
    await _guestKey.currentState?.closeAndWait();
    if (!_go) return;
    await _say('dragon_road', 'dragon_reply',
        anchor: _faceAnchor(size, 'dragon'));
    if (!_go) return;
    await _pause('after_window');
    // The journal adds the task once, even if the scene is replayed.
    JournalState.instance.open('guest_vodyanoy', announce: true);
    if (!_go) return;

    // Scene 6: the recipe is written into the player's book.
    await _runRecipeScene(size);
    if (!_go) return;

    // The camera is back: the two new tasks, then the last two lines.
    JournalState.instance.open('yaga_base', announce: true);
    JournalState.instance.open('magician_essence', announce: true);
    await _say('vodyanoy', 'vodyanoy_hurry', anchor: _waitAnchor(size));
    if (!_go) return;
    await _say('player', 'player_where_first');
    if (!_go) return;

    // No further hint is shown after this point.
    setState(() => _storyActive = false);
    _unlock();
  }

  Future<void> _runRecipeScene(Size size) async {
    await _say('keeper_road', 'keeper_elixir_intro',
        anchor: _faceAnchor(size, 'keeper'));
    if (!_go) return;
    try {
      await _focus.forward().orCancel;
    } on TickerCanceled {
      return;
    }
    await _pause('after_focus');
    if (!_go) return;

    final recipe = RecipeData.instance.recipe(_recipeId);
    if (recipe != null) {
      final written = _recipeWritten = Completer<void>();
      setState(() {
        _recipeRect = _recipeRectFor(size);
        _showRecipe = true;
        _showSparkles = true;
      });
      await written.future;
      if (!_go) return;
      RecipeStore.instance.markKnown(_recipeId);
      _avoidRecipe = true;
    }

    await _say('keeper_road', 'keeper_book_remembers',
        anchor: _faceAnchor(size, 'keeper'));
    if (!_go) return;
    await _say('dragon_road', 'dragon_magician_part',
        anchor: _faceAnchor(size, 'dragon'),
        onStart: () => _puffSmokeRing(size));
    if (!_go) return;
    _avoidRecipe = false;

    if (recipe != null) {
      final from = _recipeRect!;
      setState(() => _showRecipe = false);
      await _flyBook(size, from);
      if (!_go) return;
      await _pause('after_fly');
      if (!_go) return;
    }
    try {
      await _focus.reverse().orCancel;
    } on TickerCanceled {
      return;
    }
  }

  /// A small smoke ring rises from the Dragon's snout.
  void _puffSmokeRing(Size size) {
    final snout = _scene?.snouts['dragon'];
    if (snout == null || !mounted) return;
    final p = CoverMapper(size).toScreen(snout.dx, snout.dy);
    setState(() {
      _smokeOrigin = _viewPoint(p, size);
      _smokeSerial++;
    });
  }

  /// The closed book flies from the page into the Book button.
  Future<void> _flyBook(Size size, Rect from) async {
    final done = _flyDone = Completer<void>();
    setState(() => _fly = _FlyRequest(
          from.center,
          _bookButtonCentre(size),
          from.width * 0.3,
        ));
    await done.future;
    if (mounted) setState(() => _fly = null);
  }

  Offset _bookButtonCentre(Size size) {
    final box = _bookKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize && box.attached) {
      return box.localToGlobal(box.size.center(Offset.zero));
    }
    // Where the button sits in the top bar.
    return Offset(size.width - 8 - 22, TopBar.barHeight / 2);
  }

  List<Rect> _avoidRects(Size size) {
    final scene = _scene;
    final page = _recipeRect;
    if (_avoidRecipe && page != null) return [page];
    final out = <Rect>[];
    final cfg = _brewCfg;
    if (_brewShown && cfg != null) {
      // Bubbles keep off the cauldron and the gauge.
      final r = BrewRects.of(size, cfg);
      out.add(r.cauldron);
      if (_gaugeShown) out.add(r.gauge);
    }
    if (_avoidCard && scene != null) {
      final def = scene.windows[sceneLayoutFor(size.width / size.height)];
      if (def != null) {
        out.add(
            GuestGeometry.card(size, def, GuestGeometry.inWindow(size, def)));
      }
    }
    return out;
  }

  /// The story is over (or skipped) and the camera is back and still.
  bool get _ambientReady =>
      _paths.phase != PathPhase.locked &&
      !_storyActive &&
      _zoom.value >= 1.0 &&
      _focus.value == 0.0 &&
      _bubbles.isEmpty;

  /// Faces of the Dragon, the Forest Keeper and Vodyanoy, in screen pixels.
  List<Rect> _ambientKeepOut(SceneDef scene, Size size, SceneLayout layout) {
    final faces = <Rect>[
      for (final f in scene.faces.values) GuestGeometry.onBackdrop(size, f),
    ];
    final wait = scene.item(layout, 'guest_wait');
    if (wait != null) {
      final guest = GuestGeometry.waiting(size, wait);
      faces.add(Rect.fromCenter(
        center: GuestGeometry.head(guest),
        width: guest.width * 0.7,
        height: guest.height * 0.3,
      ));
    }
    return ambientKeepOut(faces: faces);
  }

  @override
  Widget build(BuildContext context) {
    final scene = _scene;
    return Scaffold(
      backgroundColor: Colors.black,
      body: scene == null
          ? const SizedBox.expand()
          : LayoutBuilder(builder: (context, c) {
              final size = Size(c.maxWidth, c.maxHeight);
              _stageSize = size;
              final mapper = CoverMapper(size);
              final layout = sceneLayoutFor(size.width / size.height);
              final idle = _idleTarget(size, scene, layout);
              final content = Stack(
                fit: StackFit.expand,
                children: [
                  // One camera for the backdrop, the overlays and the guest:
                  // the picture and what stands on it zoom together.
                  AnimatedBuilder(
                    animation: _focus,
                    builder: (_, child) => Transform.scale(
                      scale: _focusScale,
                      alignment: _focusAlign,
                      child: child,
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _camera(scene),
                        AnimatedBuilder(
                          animation: _zoom,
                          builder: (_, child) => Opacity(
                            opacity:
                                ((_zoom.value - 0.75) / 0.25).clamp(0.0, 1.0),
                            child: IgnorePointer(
                              ignoring: _zoom.value < 1.0 || _storyActive,
                              child: child,
                            ),
                          ),
                          child: Offstage(
                            offstage: _hideOverlays || _dawn,
                            child: Stack(
                              children: [
                                // Glows first: they lie under the signposts.
                                for (final item in scene.itemsFor(layout))
                                  if (item.draw == 'pathglow')
                                    _prop(item, mapper),
                                // Missing-part pulse: under the signposts, so the
                                // signs stay tappable.
                                for (final item in scene.itemsFor(layout))
                                  if (item.draw == 'signpost' &&
                                      _pulseSigns.contains(item.id))
                                    _signGlow(item, mapper),
                                for (final item in scene.itemsFor(layout))
                                  if (item.draw != 'pathglow')
                                    _prop(item, mapper),
                              ],
                            ),
                          ),
                        ),
                        // Vodyanoy: the window, the flight and the waiting place.
                        if (!_dawn &&
                            scene.windows[layout] != null &&
                            scene.item(layout, 'guest_wait') != null)
                          Positioned.fill(
                            child: Offstage(
                              offstage: _hideOverlays,
                              child: GuestStage(
                                key: _guestKey,
                                windowDef: scene.windows[layout]!,
                                waitItem: scene.item(layout, 'guest_wait')!,
                                info: GuestData.instance.guest('vodyanoy'),
                                labels: GuestData.instance.labels,
                                stumpProps:
                                    scene.stumpProps[layout] ?? const {},
                                startWaiting: !widget.playStory &&
                                    JournalState.instance.has('guest_vodyanoy'),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Ambient life: only once the story is over and the screen
                  // is at rest; gone during clips and while the book is open.
                  if (_ambientReady && !_dawn)
                    Positioned.fill(
                      child: ValueListenableBuilder<bool>(
                        valueListenable: BookOverlay.isOpenNotifier,
                        builder: (_, bookOpen, __) => AmbientLife(
                          layout: layout,
                          pumpkins: scene.pumpkins[layout] ?? const [],
                          running: ambientRunning(
                            clipPlaying: _clipFrames != null ||
                                _revisitFrames != null ||
                                _paths.phase == PathPhase.clip,
                            bookOpen: bookOpen,
                          ),
                          keepOut: _ambientKeepOut(scene, size, layout),
                        ),
                      ),
                    ),
                  if (!_dawn &&
                      _brewCfg != null &&
                      _warm != null &&
                      _brew != null &&
                      scene.characters['dragon'] != null &&
                      scene.snouts['dragon'] != null)
                    // Keyed: the ambient life above comes and goes, and the
                    // brew must keep its state when the list shifts.
                    Positioned.fill(
                      key: const ValueKey<String>('brew_layer_slot'),
                      child: Offstage(
                        offstage: _hideOverlays,
                        child: BrewLayer(
                          cfg: _brewCfg!,
                          warm: _warm!,
                          brew: _brew!,
                          satchel: _satchel,
                          dragonRect: scene.characters['dragon']!,
                          snout: scene.snouts['dragon']!,
                          showCauldron: _brewShown,
                          showGauge: _gaugeShown,
                          showStrip: _stripShown,
                          onWarmDone: _onWarmDone,
                          onMixed: _onMixed,
                          pulseClock: _pulseClock,
                        ),
                      ),
                    ),
                  if (!_dawn &&
                      _giveShown &&
                      _give != null &&
                      _brewCfg != null &&
                      scene.windows[layout] != null)
                    Positioned.fill(
                      key: const ValueKey<String>('give_layer_slot'),
                      child: GiveLayer(
                        size: size,
                        window: scene.windows[layout]!,
                        cfg: _brewCfg!,
                        game: _give!,
                        onOil: _onGiveOil,
                        onElixir: _onGiveElixir,
                        elixirTapped: _elixirTapped,
                        hintSerial: _hintSerial,
                        pulseClock: _pulseClock,
                      ),
                    ),
                  if (_lightPoints != null)
                    Positioned.fill(
                      child: LightPathAnimation(
                        points: _lightPoints!,
                        onReached: _onLightReached,
                      ),
                    ),
                  if (_clipFrames != null)
                    Positioned.fill(
                      child: PathClipPlayer(
                        frames: _clipFrames!,
                        fps: _clipFps,
                        onFinished: _onClipFinished,
                      ),
                    ),
                  // The keeper's clip: the same layer and fit as a road clip.
                  // Keyed: ambient life above comes and goes, the clip must
                  // not restart when the list shifts.
                  if (_revisitFrames != null)
                    Positioned.fill(
                      key: const ValueKey<String>('revisit_clip_slot'),
                      child: PathClipPlayer(
                        key: const ValueKey<String>('revisit_clip'),
                        frames: _revisitFrames!,
                        fps: _revisitFps,
                        onFinished: _endRevisitClip,
                      ),
                    ),
                  if (_showRecipe && _recipeRect != null)
                    RecipePage(
                      recipe: RecipeData.instance.recipe(_recipeId)!,
                      store: RecipeStore.instance,
                      rect: _recipeRect!,
                      onWritten: () {
                        final c = _recipeWritten;
                        if (c != null && !c.isCompleted) c.complete();
                      },
                    ),
                  if (_showSparkles && _recipeRect != null)
                    Positioned.fromRect(
                      rect: _recipeRect!,
                      child: IgnorePointer(
                        child: BookOpenSparkles(
                          onCompleted: () {
                            if (mounted) setState(() => _showSparkles = false);
                          },
                        ),
                      ),
                    ),
                  if (_smokeOrigin != null)
                    SmokeRing(
                      key: ValueKey<int>(_smokeSerial),
                      origin: _smokeOrigin!,
                      size: size.height * 0.1,
                      onDone: () {
                        if (mounted) setState(() => _smokeOrigin = null);
                      },
                    ),
                  if (_bubbles.isNotEmpty)
                    BubbleStage(
                      entries: [
                        for (final b in _bubbles)
                          BubbleEntry(
                            id: b.id,
                            speaker: b.voice ? b.speaker : null,
                            lineKey: b.key,
                            text: b.text,
                            anchor: b.anchor,
                            onDone: () => _bubbleClosed(b),
                          ),
                      ],
                      avoid: _avoidRects,
                    ),
                  // The goal line sits above the bubbles, under the top bar.
                  ..._goalHud(),
                  if (_fly != null)
                    BookFlyAnimation(
                      stackSize: size,
                      startAnchor: _fly!.from,
                      bookSize: _fly!.side,
                      target: _fly!.to,
                      onCompleted: () {
                        final c = _flyDone;
                        if (c != null && !c.isCompleted) c.complete();
                      },
                    ),
                  if (_dawn)
                    Positioned.fill(child: DawnOverlay(opacity: _dawnFade)),
                  if (_dawn)
                    PlayAgainButton(
                      label: _brewCfg?.text('play_again') ?? kMissingText,
                      opacity: _dawnButton,
                      onTap: _playAgain,
                    ),
                  // Shared top bar: globe + sound (left), book (right).
                  TopBar(
                    bookButton: KeyedSubtree(
                      key: _bookKey,
                      child: const BookButton(),
                    ),
                  ),
                ],
              );
              return IdleHintLayer(
                targetRect: idle,
                onSpeak: _idleSpeak,
                helperBubbleOpen: _bubbles.isNotEmpty,
                active: idle != null && !_dawn && !_hideOverlays,
                config: _play,
                child: content,
              );
            }),
    );
  }

  /// The one sentence under the top bar, or null when nothing is to be said
  /// (the story plays, a clip runs, a step has just ended, it is dawn).
  String? _goalText() {
    final quest = _quest;
    final cfg = _brewCfg;
    if (quest == null || _storyActive || _dawn || _hideOverlays) return null;
    if (_giveShown) {
      // The step is over once the elixir is given, before the thanks end.
      return (_give?.elixirGiven ?? false) ? null : cfg?.text('goal_give');
    }
    // The elixir is made (or being given): no line until it is said.
    if (_give != null || _finale.phase.index >= FinalePhase.mixed.index) {
      return null;
    }
    if (_brewShown && cfg != null) {
      if (_gaugeShown) return cfg.text('goal_warm');
      final brew = _brew;
      if (_stripShown && brew != null) {
        switch (brew.stage) {
          case BrewStage.needBase:
            return cfg.text('goal_herbs');
          case BrewStage.stirring:
            return cfg.text('goal_stir');
          case BrewStage.needPart:
            return cfg.text('goal_starlight');
          case BrewStage.done:
            return null;
        }
      }
      // The Keeper and the Dragon are still speaking: the ticks stay.
      return quest.text('goal_ticks');
    }
    return quest.text('goal_ticks');
  }

  List<Widget> _goalHud() {
    final text = _goalText();
    if (text == null) return const [];
    final t = crossroadsTicks(_satchel);
    return [
      PlayHud(
        key: const Key('crossroads_goal'),
        stepText: text,
        ticks: [t.herbs, t.star],
        config: _play,
      ),
    ];
  }

  /// A soft glow behind a sign, in the box the signpost fills.
  Widget _signGlow(SceneItem item, CoverMapper mapper) {
    final p = mapper.toScreen(item.x, item.y);
    final h = item.size * mapper.side;
    final w = (h < 70 ? 70.0 : h) * 1.6;
    final hh = h < 70 ? 70.0 : h;
    return Positioned(
      left: p.dx - w / 2,
      top: p.dy - hh,
      width: w,
      height: hh,
      child: PulseGlow(
        key: Key('pulse_${item.id}'),
        clock: _pulseClock,
        active: true,
        size: Size(w, hh),
        config: _play,
      ),
    );
  }

  /// What the hand points at in the current brew step; null when no step of
  /// the brew is waiting for the player.
  Rect? _idleTarget(Size size, SceneDef scene, SceneLayout layout) {
    final cfg = _brewCfg;
    if (cfg == null || _storyActive) return null;
    if (_giveShown && _give != null) {
      final win = scene.windows[layout];
      if (win == null) return null;
      final r = GiveLayer.targetRects(size, win, cfg);
      return _give!.oilGiven ? r.glass : r.spoon;
    }
    final brew = _brew;
    if (!_brewShown || brew == null) return null;
    final rects = BrewRects.of(size, cfg);
    if (_gaugeShown) {
      final dragon = scene.characters['dragon'];
      return dragon == null ? null : GuestGeometry.onBackdrop(size, dragon);
    }
    if (!_stripShown) return null;
    switch (brew.stage) {
      case BrewStage.needBase:
      case BrewStage.needPart:
        final id = brew.stage == BrewStage.needBase
            ? BrewGame.baseId
            : BrewGame.partId;
        return BrewLayer.cardRects(
            size, cfg, _satchel, brew, MediaQuery.of(context).padding)[id];
      case BrewStage.stirring:
        return rects.cauldron;
      case BrewStage.done:
        return null;
    }
  }

  /// The idle repeat: the Dragon while the water warms, else the Keeper. The
  /// text is the author's `idle_brew` line (the marker until it is supplied).
  void _idleSpeak() {
    final quest = _quest;
    if (quest == null || !_go) return;
    final helper = _gaugeShown ? 'dragon_road' : 'keeper_road';
    _sayText(helper, quest.text('idle_brew')).ignore();
  }

  /// Backdrop + (while arriving) the tablecloth close-up it pulls back from.
  Widget _camera(SceneDef scene) {
    return AnimatedBuilder(
      animation: _zoom,
      builder: (_, __) {
        final t = Curves.easeInOut.transform(_zoom.value);
        final scale = 1.0 + 0.9 * (1 - t);
        final clothOpacity = (1 - t / 0.6).clamp(0.0, 1.0);
        return Stack(fit: StackFit.expand, children: [
          Transform.scale(
            scale: scale,
            alignment: const Alignment(0.0, 0.15),
            child: CoverImage(path: scene.backdrop),
          ),
          if (clothOpacity > 0)
            Opacity(
              opacity: clothOpacity,
              child: Transform.scale(
                scale: 1.0 - 0.25 * t,
                child: const CoverImage(path: _cloth),
              ),
            ),
        ]);
      },
    );
  }

  Widget _prop(SceneItem item, CoverMapper mapper) {
    final p = mapper.toScreen(item.x, item.y);
    final h = item.size * mapper.side;
    switch (item.draw) {
      case 'pathglow':
        final gh = h;
        final gw = h * 2.2;
        return Positioned(
          left: p.dx - gw / 2,
          top: p.dy - gh / 2,
          width: gw,
          height: gh,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: Listenable.merge([_glow, _pulse]),
              builder: (_, __) => Opacity(
                opacity: _glowId == item.id ? _glow.value : 0.0,
                child: CustomPaint(
                  painter: PathGlowPainter(_pulse.value, HexColors.goldenGlow),
                ),
              ),
            ),
          ),
        );
      case 'mist':
        return Positioned(
          left: p.dx - h / 2,
          top: p.dy - h / 2,
          width: h,
          height: h,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: Listenable.merge([_mistFade, _mistClock]),
              builder: (_, __) => Opacity(
                opacity: _mistFade.value,
                child: CustomPaint(painter: MistSpotPainter(_mistClock.value)),
              ),
            ),
          ),
        );
      case 'signpost':
        final w = (h < 70 ? 70.0 : h) * 1.6;
        final hh = h < 70 ? 70.0 : h;
        return Positioned(
          left: p.dx - w / 2,
          top: p.dy - hh,
          child: SignShake(
            animation: _shake,
            active: _shakeId == item.onTap,
            child: SwayingSignpost(
              swaying: _paths.phase == PathPhase.waiting,
              lifted: _lifted == item.onTap,
              child: DialogueLabel(
                textKey: item.label ?? '',
                fallback: item.labelEn,
                builder: (_, text) => Signpost(
                  label: text,
                  pointsLeft: item.id == 'sign_wizard',
                  height: h,
                  onTap: () => _onSignTap(item.onTap),
                ),
              ),
            ),
          ),
        );
      case 'pumpkin':
        final s = h < 44 ? 44.0 : h;
        return Positioned(
          left: p.dx - s / 2,
          top: p.dy - s * 0.8,
          child: GlowingPumpkin(
            glow: _pulse,
            size: h,
            onTap: () => _onSignTap(item.onTap),
          ),
        );
    }
    return const SizedBox.shrink();
  }
}

class _FlyRequest {
  const _FlyRequest(this.from, this.to, this.side);
  final Offset from;
  final Offset to;
  final double side;
}

class _BubbleRequest {
  _BubbleRequest(
      this.id, this.speaker, this.text, this.anchor, this.done, this.key,
      {this.voice = true});
  final int id;

  /// False: the bubble makes no voice sound.
  final bool voice;
  final String speaker;
  final String? key;
  final String text;
  final SpeakerAnchor anchor;
  final Completer<void> done;
}
