// The greeting is a chain of awaits; every one is followed by a `_go` check
// (mounted and not disposed) before `context` or `setState` is used again.
// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../game/pause_controller.dart';
import '../game/place_store.dart';
import '../game/visit_store.dart';
import '../data/finale_config.dart';
import '../data/yaga_kitchen_config.dart' show TaskNoteCfg;
import '../data/play_clear_config.dart';
import '../data/scene_data.dart';
import '../data/story_data.dart';
import '../data/wizard_road_config.dart';
import '../data/wizard_road_texts.dart';
import '../game/artifacts_state.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/finale/finale_progress.dart';
import '../game/finale/lab_exit.dart';
import '../game/finale/lab_find_hint.dart';
import '../game/finale/lab_game.dart';
import '../game/finale/lab_steps.dart';
import '../game/finale/telescope_game.dart';
import '../game/finale/telescope_round.dart';
import '../game/frame_cache.dart';
import '../theme.dart';
import '../game/journal_state.dart';
import '../game/lab_plans.dart';
import '../game/recipe_store.dart';
import '../game/voice_service.dart';
import '../game/yaga_kitchen.dart' show GatherResult;
import '../game/yaga_trip.dart';
import '../widgets/apprentice_hands.dart';
import '../widgets/book_button.dart';
import '../widgets/finale/draw_kit.dart' show softGlow;
import '../widgets/finale/lab_geometry.dart';
import '../widgets/finale/lens_wipe.dart';
import '../widgets/finale/starlight_vial.dart';
import '../widgets/finale/stone_catch.dart';
import '../widgets/finale/telescope_view.dart';
import '../widgets/fly_to_book.dart';
import '../widgets/frame_animation.dart';
import '../widgets/glow_mist.dart';
import '../widgets/ingredient_image.dart';
import '../widgets/hut_inside_effects.dart' show coverPoint;
import '../widgets/lab_blast.dart';
import '../widgets/lab_life.dart';
import '../widgets/placeholder_asset.dart';
import '../widgets/play/idle_hint_layer.dart';
import '../widgets/play/item_strip.dart';
import '../widgets/play/lab_spots.dart';
import '../widgets/play/steady_tap.dart';
import '../widgets/play/task_note.dart';
import '../widgets/play/pulse_glow.dart';
import '../widgets/play/table_panel.dart';
import '../widgets/sparkle_burst.dart';
import '../widgets/story_bubble.dart';
import '../widgets/exit_question.dart';
import '../widgets/top_bar.dart';
import '../widgets/tr_text.dart';
import '../game/points_rules.dart';

/// Text keys of the lines and the hint (the texts are in the config file).
abstract class _Key {
  static const String dragHint = 'drag_hint';
  static const String wizardLine = 'lab_wizard';
  static const String apprenticeLine = 'lab_apprentice';
  // Dialogue ids: voice sound, rim colour and the apprentice's line sound.
  static const String wizardSpeaker = 'wizard';
  static const String playerSpeaker = 'player';
  static const String apprenticeSound = 'wizard_lab_apprentice';
}

/// Rim colour of the Wizard's bubble (dialogue rules: the Wizard is blue).
const Color _wizardBlue = Color(0xFF5B8CFF);

/// Width / height of the stand-in box when the Wizard picture is missing.
const double _placeholderAspect = 0.5;

/// Where the Wizard's head is, as a fraction of his height from his feet.
const double _headAt = 0.89;

/// The Wizard's face inside his picture (wizard_greet.webp): a little right
/// of the middle, about a tenth of his height wide. The bubble tail stops at
/// its edge instead of running across it.
const double _faceShiftX = 0.06;
const double _faceW = 0.10;
const double _faceH = 0.13;

/// A thing of the table on its way to its slot in the strip.
class _Flight {
  _Flight(this.id, this.itemId, this.from, this.to, this.size, this.child);
  final int id;
  final String itemId;
  final Offset from, to;
  final Size size;
  final Widget child;
}

class _LabBubble {
  _LabBubble(this.id, this.text, this.done,
      {required this.speaker,
      this.lineKey,
      this.wizard = false,
      this.hands = false,
      this.autoCloseMs});
  final int id;
  final String text;
  final Completer<void> done;
  final String speaker;
  final String? lineKey;

  /// The Wizard's bubble follows him as the picture is panned.
  final bool wizard;

  /// The apprentice speaks from the hands with the book at the bottom.
  final bool hands;

  /// A short remark: closes by itself, with no ✕.
  final int? autoCloseMs;
}

/// The inside of the Wizard's laboratory: a wide picture covering the screen
/// that the player drags to look around, the Wizard stepping out of a glowing
/// mist to greet the apprentice, and the decorative [LabLife]. Nothing here
/// navigates by itself; the Top_Bar is the only control.
///
/// Mirrors the Yaga hut: `Alignment(2 * pos - 1, 0)` is the view, the pan is
/// clamped to 0..1, and the hint fades by itself or at the first drag.
/// How the laboratory is opened. The debug jump skips the greeting and goes
/// straight to the gathering.
class LabArgs {
  const LabArgs({this.skipGreeting = false});
  final bool skipGreeting;
}

class WizardLabScreen extends StatefulWidget {
  const WizardLabScreen({
    super.key,
    this.skipGreeting = false,
    @visibleForTesting this.config,
    @visibleForTesting this.random,
    @visibleForTesting this.labConfig,
    @visibleForTesting this.labGame,
    @visibleForTesting this.artifacts,
    @visibleForTesting this.progress,
    @visibleForTesting this.journal,
    @visibleForTesting this.play,
    @visibleForTesting this.lensClean = false,
  });

  /// Skip the mist and the greeting; the gathering starts at once.
  final bool skipGreeting;

  /// Tests pass the config so nothing is read from the asset bundle.
  final WizardRoadConfig? config;

  /// Tests pass a seeded [math.Random] for the lab life.
  final math.Random? random;

  /// Tests pass the gathering data and rules (with their own ledger), the
  /// satchel and the saved finale progress, so nothing is read from disk.
  final LabConfig? labConfig;
  final LabGame? labGame;
  final ArtifactsState? artifacts;
  final FinaleProgress? progress;

  /// Tests pass a journal for `magician_essence`; the app uses the shared one.
  final JournalState? journal;

  /// Tests pass the shared play rules; the app reads the file.
  final PlayClearConfig? play;

  /// Tests of the rings start with the lens already wiped.
  final bool lensClean;

  @override
  State<WizardLabScreen> createState() => _WizardLabScreenState();
}

class _WizardLabScreenState extends State<WizardLabScreen>
    with TickerProviderStateMixin {
  static const Color _dark = Color(0xFF0B0907);

  /// The three things the recipe needs, in the order of the strip.
  static const List<String> _stripIds = ['lemon', 'flaxseed_oil', 'honey'];

  /// Below this many pixels of hidden picture there is nothing to look at.
  static const double _minRange = 8;

  /// The pan clock runs this long; one visit never gets near it.
  static const int _panTotalMs = 3600 * 1000;

  /// A wrong-turn remark of the Wizard stays this long.
  static const int _wrongTurnMs = 3500;

  late final AnimationController _intro; // mist and Wizard, once
  late final AnimationController _swirl; // mist swirl, looping
  late final AnimationController _panClock; // automatic look-around

  WizardRoadConfig? _cfg;
  late final math.Random _random = widget.random ?? math.Random();
  LabLifePlan? _plan;
  LabIntroTimeline? _timeline;

  /// Where the view is: 0 = left edge of the picture, 1 = right edge.
  final ValueNotifier<double> _pos = ValueNotifier<double>(0.5);
  Size _screen = const Size(1, 1);
  bool _started = false;
  bool _alive = true;
  bool _dragged = false; // the player took over: no more automatic pan
  bool _hintOn = false;
  double _wizardAspect = _placeholderAspect;

  // Panning on its own (portrait screens only).
  double _glideFrom = 0;
  int _glideMs = 0;
  LabPan? _pan;

  bool _askExit = false; // "Back to the crossroads?" is open

  // The gathering of the Magician's part (the finale).
  LabConfig? _lab;
  LabSteps? _steps;
  late final AnimationController _pulseClock; // one clock for every glow
  PlayClearConfig _play = PlayClearConfig.lastGood ?? const PlayClearConfig();
  bool _tableOpen = false; // the items lie in the room (gathering step)
  bool _goalOn = false; // the goal line shows (after the greeting)
  bool _greeted = false; // saved: the greeting was played once
  AnimationController? _viewGlide; // the camera glides to table or telescope
  final GlobalKey _rootKey = GlobalKey();
  final Map<String, GlobalKey> _slotKeys = {
    for (final id in _stripIds) id: GlobalKey(),
  };
  final List<_Flight> _flights = [];
  final Set<String> _flying = <String>{};
  int _serial = 0;

  // The twin-jar trap, the find hint and the chip.
  late final AnimationController _blast; // the explosion, once
  bool _blasting = false;
  bool _sooty = false; // the Wizard is drawn with soot
  // Which sooty clip plays (24 Nov): 1 the smoking book (the first blast),
  // 2 the smoking flask (the second); 0 none.
  int _sootyClip = 0;
  VoidCallback? _afterWave; // what follows his wave instead of going back
  Future<void>? _starlightLine;
  bool _stonesTalk =
      false; // he is telling why the stones matter // his line after the vial, the stones wait
  int _explosions = 0;
  LabFindHint? _findHint;
  String? _twinkleId;
  int _twinkleSerial = 0;
  final GlobalKey _chipKey = GlobalKey();
  AudioState? _audio;

  // The telescope and the starlight vial.
  TelescopeGame? _telescope;
  TelescopeRound? _round;
  bool _telescopeReady = false; // glowing and tappable
  bool _viewOpen = false;
  bool _vialFull = false; // the room is done
  bool _solvedHandled = false;
  bool _vialFlying = false; // the vial is on its way to the satchel
  late bool _lensClean = widget.lensClean; // saved: the lens was wiped (23 Nov)

  // The Wizard's three stones: a pouch in the apprentice's palms (23 Nov).
  late final AnimationController _handsSlide;
  bool _handsOn = false;
  bool _handsOpen = true; // open palms (the pouch) or the book
  bool _pouchInHands = false;
  bool _pouchGiven = false;

  // Catching the stones from the hopping pumpkins (23 Nov).
  bool _stonesOn = false;
  final Set<int> _stonesGot = <int>{};
  static const List<String> _stoneIds = [
    'moonstone',
    'labradorite',
    'rock_crystal'
  ];
  final Map<String, GlobalKey> _stoneSlotKeys = {
    for (final id in _stoneIds) id: GlobalKey(),
  };
  static String _stonePicture(String id) =>
      'assets/images/finale/stone_$id.webp';

  // The way out (23 Nov, as in the hut): the Wizard points to the right and
  // a blue door flies from the top bar to his fingertip.
  bool _pointing = false;
  bool _bookHint = false; // the book button glows: "look in your book"
  bool _bookOn = false; // the book on the desk glows and can be opened
  bool _bookPage = false; // its page with what to find is open
  bool _bookRead = false; // saved: the page was read, the search is on
  Offset? _doorFrom;
  late final AnimationController _doorDrop;
  final GlobalKey _barDoorKey = GlobalKey();
  static const int _pointFrames = 20;
  static const double _pointFps = 8;
  static const double _pointAspect = 369 / 720;
  static const double _pointFeetX = 0.397; // feet centre, fraction of width
  static const Offset _pointTip = Offset(0.99, 0.143);
  static const double _fingerDoorSide = 84;

  /// Grey, a little dim: the door while the Wizard is still talking.
  static const List<double> _greyMatrix = [
    0.25, 0.6, 0.15, 0, 0, //
    0.25, 0.6, 0.15, 0, 0, //
    0.25, 0.6, 0.15, 0, 0, //
    0, 0, 0, 0.7, 0,
  ];

  // A wave of the Wizard's hand when a crystal is caught (video 9, 23 Nov):
  // the camera glides to him, he waves, the camera glides back.
  bool _waving = false;
  double? _waveBackTo;
  // Bumped when the player moves the camera: a return planned before that
  // must not pull the view back (24 Nov: the screen jerked to and fro).
  int _camGen = 0;
  // The Canva wave of 24 Nov: he lifts the root and smiles, then the same
  // frames backwards bring him to his standing pose again.
  static const int _waveFrames = 25;
  static const double _waveAspect = 353 / 735;
  static const double _waveFeetX = 0.483;
  static const double _waveHeightK = 1.02; // the frame is a bit taller
  static final List<String> _waveFiles = [
    for (var i = 1; i <= _waveFrames; i++)
      'assets/images/wizard_road/wizard_wave_${i.toString().padLeft(2, '0')}.webp'
  ];
  static final List<String> _wavePictures = [
    ..._waveFiles,
    ..._waveFiles.reversed.skip(1),
  ];
  // The second blast (24 Nov, Canva): in soot he turns away and reads his
  // smoking book; the frames go there and back, round and round.
  static const int _readFrames = 25;
  static const double _readAspect = 431 / 728;
  static const double _readFeetX = 0.411;
  static const double _readHeightK = 1.01;
  static final List<String> _readFiles = [
    for (var i = 1; i <= _readFrames; i++)
      'assets/images/wizard_road/wizard_sooty_read_${i.toString().padLeft(2, '0')}.webp'
  ];
  static final List<String> _readPictures = [
    ..._readFiles,
    ..._readFiles.reversed.skip(1).take(_readFrames - 2),
  ];
  // The other blast (24 Nov, Canva): in soot, facing us, he coughs out a
  // puff of smoke and comes round; played once, the last frame stays.
  static const int _smokeFrames = 25;
  static const double _smokeAspect = 359 / 737;
  static const double _smokeFeetX = 0.531;
  static const double _smokeHeightK = 1.023;
  static final List<String> _smokeFiles = [
    for (var i = 1; i <= _smokeFrames; i++)
      'assets/images/wizard_road/wizard_sooty_smoke_${i.toString().padLeft(2, '0')}.webp'
  ];
  static final List<String> _smokePictures = _smokeFiles;
  static final List<String> _pointPictures = [
    for (var i = 1; i <= _pointFrames; i++)
      'assets/images/wizard_road/wizard_point_${i.toString().padLeft(2, '0')}.webp'
  ];

  // A poke at the Wizard: a joke and a puff of star sparks.
  late final AnimationController _pokeBurst;
  int _pokes = 0;
  int _idleLines = 0;
  final bool _autoPan = false;
  Timer? _arrowHold; // an arrow is held: the camera keeps going
  String? _lastTapId;
  int _lastTapMs = 0;
  final GlobalKey<TaskNoteState> _noteKey = GlobalKey<TaskNoteState>();
  static const String _stonesId = 'magician_stones';
  static const String _pouchPicture = 'assets/images/finale/stone_pouch.webp';
  JournalState get _journal => widget.journal ?? JournalState.instance;
  ArtifactsState get _satchel => widget.artifacts ?? ArtifactsState.instance;
  FinaleProgress get _progress => widget.progress ?? FinaleProgress.instance;

  final List<_LabBubble> _bubbles = [];
  int _bubbleId = 0;
  final Set<Timer> _timers = {};

  bool get _go => mounted && _alive;

  /// Which visit to the laboratory this is (1 = first; 0 while counters are off).
  int _visit = 0;

  @override
  void initState() {
    super.initState();
    // The laboratory is reached: this trip is over.
    YagaTrip.instance.reset();
    PlaceStore.instance.save('/wizard-lab');
    _visit = VisitStore.instance.bump(VisitStore.wizardLabVisits);
    _intro =
        AnimationController(vsync: this, duration: const Duration(seconds: 1));
    _swirl =
        AnimationController(vsync: this, duration: const Duration(seconds: 9));
    _pulseClock = makePulseClock(this);
    _blast = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: LabBlastTiming.totalMs))
      ..addStatusListener((st) {
        if (st == AnimationStatus.completed && mounted) {
          setState(() => _blasting = false);
        }
      });
    _panClock = AnimationController(
        vsync: this, duration: const Duration(milliseconds: _panTotalMs))
      ..addListener(_panTick);
    _handsSlide = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _pokeBurst = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _doorDrop = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _cfg = widget.config ?? WizardRoadConfig.lastGood;
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      await StoryData.instance.load();
      await VoiceService.instance.load();
      final cfg = _cfg ?? (await WizardRoadConfig.load()).config;
      if (!_go) return;
      setState(() => _cfg = cfg);
    } catch (_) {
      // Without the config the screen stays a dark room with the top bar.
    }
    try {
      final play = widget.play ?? await PlayClearConfig.load();
      if (_go && play != null) setState(() => _play = play);
    } catch (_) {
      // The defaults stay; a missing text shows the author marker.
    }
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
    _arrowHold?.cancel();
    _steps?.removeListener(_gameChanged);
    _steps?.dispose();
    _viewGlide?.dispose();
    _round?.dispose();
    _blast.dispose();
    _handsSlide.dispose();
    _pokeBurst.dispose();
    _doorDrop.dispose();
    _pulseClock.dispose();
    _intro.dispose();
    _swirl.dispose();
    _panClock.dispose();
    _pos.dispose();
    // The ghost frames are big; the next screen does not need them.
    evictFrames(kGhostFrames);
    final life = _cfg?.lab.life;
    if (life != null) {
      evictFrames(
          numberedFrames(life.jackDir, life.jackPrefix, life.jackCount));
    }
    super.dispose();
  }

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

  String _text(String key) => WizardRoadTexts.resolve(key, config: _cfg);

  /// Width of the picture that does not fit the screen, in pixels.
  double _rangeFor(Size size, WizardRoadConfig cfg) =>
      math.max(0.0, size.height * cfg.lab.imageAspect - size.width);

  // ── Start ─────────────────────────────────────────────────────────────────

  void _begin(WizardRoadConfig cfg) {
    if (_started || !_go) return;
    _started = true;
    final lab = cfg.lab;
    _pos.value = lab.pan.startX;
    _plan = LabLifePlan.make(_random, lab.life);
    _timeline = LabIntroTimeline(
      mistInMs: lab.intro.mistInMs,
      wizardFadeMs: lab.intro.wizardFadeMs,
      mistThinMs: lab.intro.mistThinMs,
    );
    _pan = LabPan(
      a: lab.pan.windowX,
      b: lab.pan.cauldronX,
      speedPerSec: lab.pan.speedPerSec,
      pauseMs: lab.pan.pauseMs,
    );
    _resolveWizardSize(lab.wizard.image);
    final range = _rangeFor(_screen, cfg);
    if (range > _minRange) {
      setState(() => _hintOn = true);
      unawaited(_wait(lab.hintMs).then((_) {
        if (_go && _hintOn) setState(() => _hintOn = false);
      }));
    }
    if (!lab.pan.startAfterGreeting) _startPan(cfg);
    unawaited(_greet(cfg));
  }

  /// Learns the Wizard's width / height so his bubble can keep off him.
  void _resolveWizardSize(String path) {
    final stream = AssetImage(path).resolve(ImageConfiguration.empty);
    late final ImageStreamListener l;
    l = ImageStreamListener((info, _) {
      if (_go && info.image.height > 0) {
        _wizardAspect = info.image.width / info.image.height;
      }
      stream.removeListener(l);
    }, onError: (_, __) => stream.removeListener(l));
    stream.addListener(l);
  }

  // ── The greeting ──────────────────────────────────────────────────────────

  /// Mist, then the Wizard, then his line, then the apprentice's. Strictly one
  /// after the other, so two voices never overlap. With the sound off the
  /// same timings run.
  Future<void> _greet(WizardRoadConfig cfg) async {
    final tl = _timeline!;
    _intro.duration = Duration(milliseconds: math.max(1, tl.endMs));
    if (widget.skipGreeting) {
      // Debug jump: the room is shown at once and the gathering starts.
      _intro.value = 1.0;
      _swirl.repeat();
      if (cfg.lab.pan.startAfterGreeting) _startPan(cfg);
      unawaited(_startFinale());
      return;
    }
    // Visit 2 and later: no greeting; one line, then the saved step goes on.
    if (_visit >= 2 && await _revisitReady()) {
      if (!_go) return;
      _intro.value = 1.0;
      _swirl.repeat();
      if (cfg.lab.pan.startAfterGreeting) _startPan(cfg);
      unawaited(_startFinale(silent: true));
      await _sayRevisit();
      return;
    }
    // A saved table step: the greeting was played, the room shows at once.
    if (await _savedAtTable()) {
      if (!_go) return;
      _intro.value = 1.0;
      _swirl.repeat();
      if (cfg.lab.pan.startAfterGreeting) _startPan(cfg);
      unawaited(_startFinale(silent: true));
      return;
    }
    if (!_go) return;
    _intro.forward(from: 0);
    _swirl.repeat();
    await _wait(tl.bubbleStartMs);
    if (!_go) return;
    await _say(_Key.wizardLine, _Key.wizardSpeaker, wizard: true);
    if (!_go) return;
    // The apprentice answers from below: the hands come up with the book,
    // as in Baba Yaga's hut (23 Nov: the bubble pointed at the Wizard).
    setState(() {
      _handsOn = true;
      _handsOpen = false;
    });
    await _handsSlide.forward(from: 0);
    if (!_go) return;
    // "…and a skeleton reading a book!" — the camera shows him (24 Nov),
    // at the right edge, not in the middle under the bubble and the book.
    final imgW = _screen.height * cfg.lab.imageAspect;
    _glideTo(_skeletonX - 0.3 * _screen.width / imgW, 1200);
    await _say(_Key.apprenticeLine, _Key.playerSpeaker,
        lineKey: _Key.apprenticeSound, hands: true);
    if (!_go) return;
    _glideTo(cfg.lab.wizard.anchor.x, 1000);
    await _handsSlide.reverse();
    if (!_go) return;
    setState(() => _handsOn = false);
    // The mist is thinner than the bubbles are long, but make sure.
    final left = tl.endMs - (_intro.value * tl.endMs).round();
    if (left > 0) await _wait(left);
    if (!_go) return;
    if (cfg.lab.pan.startAfterGreeting) _startPan(cfg);
    unawaited(_startFinale());
  }

  /// Shows one bubble and waits until it is done or skipped. [text] is a line
  /// that is not in the road texts (the finale's own file).
  Future<void> _say(String textKey, String speaker,
      {String? lineKey,
      bool wizard = false,
      bool hands = false,
      String? text,
      int? autoCloseMs}) async {
    if (!_go) return;
    final done = Completer<void>();
    final req = _LabBubble(++_bubbleId, text ?? _text(textKey), done,
        speaker: speaker,
        lineKey: lineKey,
        wizard: wizard,
        hands: hands,
        autoCloseMs: autoCloseMs);
    setState(() => _bubbles.add(req));
    await done.future;
    if (_go) await _wait(150);
  }

  void _bubbleClosed(_LabBubble req) {
    if (!mounted || !_bubbles.any((b) => b.id == req.id)) return;
    setState(() => _bubbles.removeWhere((b) => b.id == req.id));
    if (!req.done.isCompleted) req.done.complete();
  }

  // ── The finale: gathering the Magician's part ────────────────────────────

  /// True when the Magician's part was collected before.
  bool _partCollected() => _satchel.isCollected(_partId) || _progress.labDone;

  /// True when this laboratory was greeted before (or is finished), so a
  /// later visit can skip the greeting.
  Future<bool> _revisitReady() async {
    try {
      if (!_progress.loaded) await _progress.load();
      if (!_satchel.loaded) await _satchel.load();
      return _partCollected() || _progress.lab?['greeted'] == true;
    } catch (_) {
      return false;
    }
  }

  /// One line of the Magician: "you already have it" or "welcome back", in
  /// list order. A missing list says nothing.
  Future<void> _sayRevisit() async {
    try {
      final lab = widget.labConfig ?? await LabConfig.load();
      if (lab == null || !_go) return;
      final list =
          lab.revisit[_partCollected() ? 'revisit_done' : 'revisit_progress'];
      final line = VisitStore.line(list ?? const [], _visit - 1);
      if (line != null) {
        await _say('', _Key.wizardSpeaker, wizard: true, text: line);
      }
    } catch (e) {
      debugPrint('[WizardLabScreen] revisit line failed: $e');
    }
  }

  /// True when the saved laboratory is at the table and was greeted before.
  Future<bool> _savedAtTable() async {
    try {
      final p = _progress;
      if (!p.loaded) await p.load();
      final m = p.lab;
      return m != null && m['greeted'] == true && m['step'] == 'table';
    } catch (_) {
      return false;
    }
  }

  /// After the greeting: the Wizard names the three things, the camera glides
  /// to the table and the close-up row opens. [silent] skips his line (the
  /// player was greeted before). Nothing starts when the part is already in
  /// the satchel.
  Future<void> _startFinale({bool silent = false}) async {
    try {
      final lab = _lab ?? widget.labConfig ?? await LabConfig.load();
      if (lab == null || !_go) return;
      setState(() => _lab = lab);
      final progress = _progress;
      if (!progress.loaded) await progress.load();
      if (!_satchel.loaded) await _satchel.load();
      if (!_go) return;
      final game = widget.labGame ??
          (LabGame(lab, JournalState.instance, RecipeStore.instance)
            ..restore(progress.lab));
      final steps = LabSteps(game)..addListener(_gameChanged);
      _steps = steps;
      _telescope ??= TelescopeGame(start: lab.telescopeStart);
      _round ??= TelescopeRound(
        game: _telescope!,
        ledger: game.ledger,
        rules: lab.rules,
        wrongLines: lab.telescopeWrong,
        fastText: lab.text('telescope_fast'),
        lateText: lab.text('telescope_late'),
      );
      if (game.sooty) setState(() => _sooty = true);
      if (progress.lab?['lens'] == true) _lensClean = true;
      if (progress.lab?['book'] == true) _bookRead = true;
      final collected =
          _satchel.isCollected(_partId) || progress.labDone || game.vialFilled;
      if (collected) {
        // The finished state: the vial stands full, nothing to gather.
        _solvedHandled = true;
        setState(() {
          _vialFull = true;
          _goalOn = true;
        });
        // An older save, or the player left before taking the pouch.
        if (!_satchel.isCollected(_stonesId)) {
          unawaited(_wait(silent ? 1800 : 600).then((_) => _startStones()));
        } else {
          // All done before: he only shows the way out.
          unawaited(_wait(silent ? 1800 : 600).then((_) => _pointToDoor()));
        }
        return;
      }
      // The task note waits until the Wizard has finished his deal (23 Nov).
      final talkFirst = !silent && steps.step == LabStepId.table;
      if (!talkFirst) setState(() => _goalOn = true);
      if (steps.step == LabStepId.telescope) {
        // Back after the table: the telescope is waiting.
        _setTelescopeReady(true);
        return;
      }
      if (steps.step != LabStepId.table) return;
      _greeted = true;
      _gameChanged();
      if (!silent) {
        // The talk first (23 Nov, as in Baba Yaga's hut): the recipe, Baba
        // Yaga's half, his deal, then the book on his desk.
        await _say('', _Key.wizardSpeaker,
            wizard: true, text: lab.text('ask_recipe'));
        if (!_go) return;
        await _apprenticeSay(lab.text('apprentice_recipe'));
        if (!_go) return;
        // One line whether Baba Yaga came first or not (24 Nov): every
        // elixir is two halves, and his half is ours to do either way.
        await _say('', _Key.wizardSpeaker,
            wizard: true, text: lab.text('two_halves'));
        if (!_go) return;
        // His deal only; the night sky and the dusty lens come after the
        // search (24 Nov: the lens before the book was the cart before the
        // horse).
        await _say('', _Key.wizardSpeaker,
            wizard: true, text: lab.text('table_ask_2'));
        if (!_go) return;
      }
      if (_bookRead) {
        _openSearch(lab, firstTime: false);
        setState(() => _goalOn = true);
        return;
      }
      // The book on the desk glows; the camera shows it.
      final book = lab.tableBook;
      if (book != Rect.zero) {
        _glideTo(book.center.dx / lab.picture.width, lab.table.glideMs);
      }
      setState(() => _bookOn = true);
      if (!silent) {
        await _say('', _Key.wizardSpeaker,
            wizard: true, text: lab.text('look_book'));
      }
      if (_go) setState(() => _goalOn = true);
    } catch (e) {
      debugPrint('[WizardLabScreen] table could not start: $e');
    }
  }

  static const String _partId = 'magician_part';

  /// The skeleton on the ladder (a fraction of the picture width).
  static const double _skeletonX = 0.647;

  /// The apprentice says [text] from the hands with the book.
  Future<void> _apprenticeSay(String text) async {
    setState(() {
      _handsOn = true;
      _handsOpen = false;
    });
    await _handsSlide.forward(from: 0);
    if (!_go) return;
    await _say('', _Key.playerSpeaker, hands: true, text: text);
    if (!_go) return;
    await _handsSlide.reverse();
    if (_go) setState(() => _handsOn = false);
  }

  /// The book on the desk is tapped: its page opens.
  void _openBookPage() {
    if (!_go || !_bookOn || _bookPage) return;
    setState(() => _bookPage = true);
  }

  /// "Find them": the page closes and the search starts.
  void _bookFind() {
    final lab = _lab;
    if (!_go || lab == null) return;
    setState(() {
      _bookPage = false;
      _bookOn = false;
      _bookRead = true;
    });
    _gameChanged();
    _openSearch(lab, firstTime: true);
  }

  /// The things show in the room. The first time the camera takes the
  /// player to the first group and the Wizard says he helps only once.
  void _openSearch(LabConfig lab, {required bool firstTime}) {
    setState(() => _tableOpen = true);
    _startFindHint(lab);
    if (!firstTime) return;
    final first = lab.groups['fruit'];
    if (first != null) _glideTo(first, lab.table.glideMs);
    final line = lab.texts['first_help'];
    if (line != null) {
      unawaited(_say('', _Key.wizardSpeaker, wizard: true, text: line));
    }
  }

  /// The page of the book: what the Wizard's half needs, and "Find them".
  /// Rubber (25 Nov): pictures, text and padding are fractions of the page
  /// width; the pictures wrap to a new line when a name is too long.
  Widget _bookPageView(LabConfig lab) {
    final pageW = math.min(_screen.width - 32, 420.0);
    final pad = pageW * 0.05;
    final inner = pageW - 2 * pad;
    final cell = inner / _stripIds.length;
    final icon = inner * 0.23;
    const ink = Color(0xFF3A2416);
    return Positioned.fill(
      child: ColoredBox(
        color: const Color(0xB3000000),
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              key: const Key('lab_book_page'),
              width: pageW,
              padding: EdgeInsets.symmetric(
                  horizontal: pad, vertical: pageW * 0.045),
              decoration: BoxDecoration(
                color: const Color(0xFFF3E3C3),
                borderRadius: BorderRadius.circular(pageW * 0.04),
                border: Border.all(color: HexColors.goldenGlow, width: 2),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(lab.text('book_title'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: inner * 0.075,
                        color: ink,
                        fontWeight: FontWeight.w600)),
                SizedBox(height: pageW * 0.03),
                Wrap(
                  alignment: WrapAlignment.center,
                  runSpacing: pageW * 0.02,
                  children: [
                    for (final id in _stripIds)
                      SizedBox(
                        width: cell,
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          IngredientImage(id, size: icon),
                          SizedBox(height: pageW * 0.01),
                          Text(lab.item(id)?.name ?? id,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: TextStyle(
                                  fontSize: inner * 0.047, color: ink)),
                        ]),
                      ),
                  ],
                ),
                SizedBox(height: pageW * 0.03),
                Text(lab.text('book_body'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: inner * 0.053, color: ink)),
                SizedBox(height: pageW * 0.04),
                ElevatedButton(
                  key: const Key('lab_book_find'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E2550),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(44, 44),
                    padding: EdgeInsets.symmetric(
                        horizontal: pageW * 0.07, vertical: pageW * 0.03),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _bookFind,
                  child: Text(lab.text('book_find'),
                      style: TextStyle(fontSize: inner * 0.057)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// The glowing book on the desk and its tap zone.
  Widget _tableBookZone(LabConfig lab, LabCfg cfgLab, Size size, Alignment a) {
    final r = labRectOnScreen(
        size, cfgLab.imageAspect, a, lab.tableBook, lab.picture);
    return Positioned.fromRect(
      rect: r.inflate(10),
      child: Stack(fit: StackFit.expand, children: [
        PulseGlow(
            key: const Key('lab_table_book_glow'),
            clock: _pulseClock,
            active: true,
            size: r.inflate(10).size,
            config: _play),
        SteadyTap(key: const Key('lab_table_book'), onTap: _openBookPage),
      ]),
    );
  }

  void _gameChanged() {
    final steps = _steps;
    if (steps == null) return;
    _progress.saveLab({
      ...steps.toJson(),
      'greeted': _greeted,
      'lens': _lensClean,
      'book': _bookRead,
    });
  }

  /// Glides the camera so [pictureX] (a fraction of the picture width) is in
  /// the middle of the screen. A drag or leaving stops it; nothing else
  /// changes then.
  void _glideTo(double pictureX, int ms) {
    final cfg = _cfg;
    if (!_go || cfg == null) return;
    final size = _screen;
    final range = _rangeFor(size, cfg);
    if (range <= _minRange) return;
    final imgW = size.height * cfg.lab.imageAspect;
    final to = ((pictureX * imgW - size.width / 2) / range).clamp(0.0, 1.0);
    // The look-around is over: the glide takes the camera.
    _dragged = true;
    _panClock.stop();
    final from = _pos.value;
    _viewGlide?.dispose();
    final c = AnimationController(
        vsync: this, duration: Duration(milliseconds: math.max(1, ms)));
    final curve = CurvedAnimation(parent: c, curve: Curves.easeInOut);
    c.addListener(() => _pos.value = from + (to - from) * curve.value);
    _viewGlide = c;
    c.forward();
  }

  /// A thing of the room was tapped: one tap takes it. [rect] is its box in
  /// the coordinates of the screen stack.
  void _spotTap(LabItemDef item, Rect rect) {
    final lab = _lab;
    final steps = _steps;
    if (lab == null || steps == null || !_go || _askExit || _viewOpen) return;
    // The raw pointer and the tap recognizer may both report one tap.
    final now = DateTime.now().millisecondsSinceEpoch;
    if (item.id == _lastTapId && now - _lastTapMs < 400) return;
    _lastTapId = item.id;
    _lastTapMs = now;
    final result = steps.tapItem(item.id);
    switch (result) {
      case GatherResult.right:
        _findHint?.found();
        // He praises clean, not in soot (24 Nov).
        if (_sooty) {
          setState(() {
            _sooty = false;
            _sootyClip = 0;
          });
        }
        _flyItem(item, rect);
        final found = lab.texts['found_${item.id}'];
        if (found != null) _remarkLine(found, _wrongTurnMs);
        if (steps.step != LabStepId.table) {
          // The third thing: he waves, tells about tonight's sky and his
          // dusty lens, then the camera glides to the telescope (24 Nov).
          // The note waits: the telescope task shows after his "thank
          // you" and the words about the sky (24 Nov: it showed first).
          setState(() {
            _tableOpen = false;
            _goalOn = false;
          });
          _afterWave = () => _toTelescope(lab);
        }
        _waveAtCatch();
      case GatherResult.wrong:
        if (item.trap) {
          _explode(lab);
        } else {
          _remarkLine(lab.text(item.lineKey ?? ''), lab.wrongBubbleMs);
        }
      case GatherResult.wrongAgain:
        // Every decoy tap gets the remark; only the first one costs a point.
        if (!item.trap) {
          _remarkLine(lab.text(item.lineKey ?? ''), lab.wrongBubbleMs);
        }
      case GatherResult.ignored:
        break;
    }
  }

  /// The taken thing flies to its slot in the chip.
  void _flyItem(LabItemDef item, Rect rect) {
    final to = _slotCenter(item.id) ??
        Offset(_screen.width / 2,
            MediaQuery.of(context).padding.top + TopBar.barHeight + 60);
    setState(() {
      _flying.add(item.id);
      _flights.add(_Flight(++_serial, item.id, rect.center, to, rect.size,
          TablePanel.itemArt(item, rect.shortestSide)));
    });
  }

  // ── The twin jar ──────────────────────────────────────────────────────────

  /// The twin jar goes off: flash, smoke, shake, the bang; the Wizard is
  /// sooty from now on and says his line a moment later.
  void _explode(LabConfig lab) {
    // The camera rolls to the Wizard so the bang is seen (23 Nov), and back
    // after his line.
    final cfg = _cfg;
    if (cfg != null) {
      _waveBackTo ??= _pos.value;
      _glideTo(cfg.lab.wizard.anchor.x, 350);
      final gen = _camGen;
      unawaited(_wait(LabBlastTiming.totalMs + 2600).then((_) {
        if (_go && !_waving && gen == _camGen) _returnCamera();
      }));
    }
    final audio = _audio;
    if (audio != null && audio.isSoundOn) {
      AudioService.instance.playOnce('assets/audio/bam.mp3', audio).ignore();
    }
    setState(() {
      _sooty = true;
      // The first blast: the smoking book; the next: the smoking flask.
      _sootyClip = _explosions == 0 ? 1 : 2;
      _blasting = true;
    });
    for (final p in _explosions == 0 ? _readFiles : _smokeFiles) {
      precacheImage(AssetImage(p), context).ignore();
    }
    _blast.forward(from: 0);
    final lines = lab.explosion;
    if (lines.isEmpty) return;
    final line = lines[_explosions % lines.length];
    _explosions++;
    for (final b in List.of(_bubbles)) {
      if (b.wizard) _bubbleClosed(b);
    }
    unawaited(_wait(LabBlastTiming.flashMs + 450).then((_) {
      if (_go) return _say('', _Key.wizardSpeaker, wizard: true, text: line);
    }));
    // He coughs after both blasts (25 Nov): once the bang (0.94 s) is over,
    // so the one player does not cut it off.
    unawaited(_wait(_coughAfterMs).then((_) {
      final a = _audio;
      if (_go && a != null && a.isSoundOn) {
        AudioService.instance.playOnce(_coughSound, a).ignore();
      }
    }));
  }

  static const String _coughSound = 'assets/audio/wizard_cough.mp3';
  static const int _coughAfterMs = 1000;

  // ── The find hint ─────────────────────────────────────────────────────────

  /// One tick a second of play time (a [PausableTimer], so the pause button
  /// stops it). After the idle time one needed thing twinkles, once.
  void _startFindHint(LabConfig lab) {
    if (_findHint != null) return;
    _findHint = LabFindHint(afterMs: lab.hintAfterMs, random: _random);
    final t = PausableTimer.periodic(const Duration(seconds: 1), (_) {
      final steps = _steps;
      if (!_go || steps == null || !_tableOpen || _askExit || _viewOpen) return;
      final missing = [
        for (final id in lab.required)
          if (!steps.game.found.contains(id)) id
      ];
      final id = _findHint!.advance(1000, missing);
      if (id == null) return;
      // The Wizard grumbles while the thing twinkles (lines in order).
      final grumble = lab.texts['idle_table_${_idleLines % 3 + 1}'];
      _idleLines++;
      if (grumble != null && !_bubbles.any((b) => b.wizard)) {
        _remarkLine(grumble, _wrongTurnMs);
      }
      setState(() {
        _twinkleId = id;
        _twinkleSerial++;
      });
      unawaited(_wait(1300).then((_) {
        if (_go && _twinkleId == id) setState(() => _twinkleId = null);
      }));
    });
    _timers.add(t);
  }

  /// Centre of a strip slot in the coordinates of the screen stack.
  Offset? _slotCenter(String id) {
    final root = _rootKey.currentContext?.findRenderObject();
    final slot = _slotKeys[id]?.currentContext?.findRenderObject();
    if (root is! RenderBox || slot is! RenderBox) return null;
    if (!slot.hasSize || !slot.attached) return null;
    return root
        .globalToLocal(slot.localToGlobal(slot.size.center(Offset.zero)));
  }

  void _flightDone(_Flight f) {
    if (!mounted) return;
    setState(() {
      _flights.removeWhere((e) => e.id == f.id);
      _flying.remove(f.itemId);
    });
  }

  /// After the search: the Wizard's night sky and the dusty lens, then the
  /// camera goes to the telescope and it glows.
  Future<void> _toTelescope(LabConfig lab) async {
    if (!_go) return;
    // His word about the find first, then "thank you" (24 Nov: both
    // bubbles at once).
    for (var i = 0; i < 40 && _bubbles.any((b) => b.wizard); i++) {
      await _wait(200);
      if (!_go) return;
    }
    // The new task shows when he has finished (24 Nov: "wipe" was on the
    // note while he was still saying it).
    setState(() => _goalOn = false);
    final line = lab.texts['table_ask'];
    if (line != null) {
      await _say('', _Key.wizardSpeaker, wizard: true, text: line);
    }
    if (!_go) return;
    setState(() => _goalOn = true);
    _glideTo(lab.table.telescopeX, lab.table.toTelescopeMs);
    _setTelescopeReady(true);
  }

  void _setTelescopeReady(bool on) {
    if (!_go || _vialFull) return;
    setState(() => _telescopeReady = on);
  }

  void _openTelescope() {
    if (!_go || !_telescopeReady || _viewOpen || _vialFull) return;
    for (final b in List.of(_bubbles)) {
      if (b.wizard) _bubbleClosed(b);
    }
    setState(() => _viewOpen = true);
  }

  /// Closing early keeps the telescope step and its glow.
  void _closeTelescope() {
    if (!_go || _vialFlying) return;
    setState(() => _viewOpen = false);
  }

  /// The vial is full: the task, the satchel card and the Wizard's line,
  /// once. The vial flies to the satchel; when it lands the close-up closes
  /// and the room is done.
  void _starlightCaught() {
    if (!_go || _solvedHandled) return;
    _solvedHandled = true;
    _steps?.starlightCaught();
    _journal.complete('magician_essence');
    _satchel.collect(_partId);
    _progress.advance(FinalePhase.labDone);
    setState(() {
      _telescopeReady = false;
      _vialFlying = true;
      _goalOn = false;
    });
    final lab = _lab;
    if (lab != null) {
      // The +20 rises first, then his line; the stones wait for it
      // (24 Nov: two bubbles at once said "go" and "catch").
      _starlightLine = () async {
        await _wait(1400);
        if (!_go) return;
        await _say('', _Key.wizardSpeaker,
            wizard: true, text: lab.text('starlight'));
      }();
    }
  }

  void _vialLanded() {
    if (!_go) return;
    setState(() {
      _vialFlying = false;
      _viewOpen = false;
      _vialFull = true;
    });
    final line = _starlightLine;
    _starlightLine = null;
    if (line == null) {
      _startStones();
    } else {
      unawaited(line.then((_) => _startStones()));
    }
  }

  /// The pumpkins run off with the Wizard's stones: the catching starts.
  void _startStones() {
    final lab = _lab;
    if (!_go || lab == null || _stonesOn || _stonesTalk || _pouchGiven) {
      return;
    }
    if (_satchel.isCollected(_stonesId)) return;
    _stonesTalk = true;
    // Why the stones first, then the chase and its task (24 Nov: the task
    // came before any word about the stones).
    setState(() => _goalOn = false);
    unawaited(() async {
      await _say('', _Key.wizardSpeaker,
          wizard: true, text: lab.text('stones_lost'));
      _stonesTalk = false;
      if (!_go || _satchel.isCollected(_stonesId)) return;
      setState(() {
        _stonesOn = true;
        _stonesGot.clear();
        _goalOn = true;
      });
    }());
  }

  /// A crystal is caught: +5 (they are hard to catch; 27 Nov), it flies to
  /// its slot in the note.
  void _stoneCaught(int i, Offset at) {
    final lab = _lab;
    if (!_go || lab == null) return;
    final id = _stoneIds[i];
    _journal.record('lab_stone_$id',
        text: lab.text('stone_caught_$id'), points: PointsRules.crystalCaught);
    final to = _stoneSlotCenter(id) ?? Offset(_screen.width / 2, 120);
    setState(() {
      _stonesGot.add(i);
      _flights.add(_Flight(++_serial, '', at, to, const Size(48, 48),
          Image.asset(_stonePicture(id), fit: BoxFit.contain)));
    });
    _waveAtCatch();
  }

  /// A pumpkin got away with its crystal: −5 (one action, one number), and
  /// it comes back.
  void _stoneMissed() {
    final lab = _lab;
    if (!_go || lab == null) return;
    _journal.deduct(PointsRules.crystalMissed);
    _remarkLine(lab.text('stone_missed'), _wrongTurnMs);
  }

  /// All three are caught: the pouch comes up in the palms.
  void _stonesDone() {
    final lab = _lab;
    if (!_go || lab == null || !_stonesOn) return;
    setState(() => _stonesOn = false);
    _givePouch();
    final line = lab.texts['stones_give'];
    if (line != null) {
      unawaited(_say('', _Key.wizardSpeaker, wizard: true, text: line));
    }
  }

  Offset? _stoneSlotCenter(String id) {
    final root = _rootKey.currentContext?.findRenderObject();
    final slot = _stoneSlotKeys[id]?.currentContext?.findRenderObject();
    if (root is! RenderBox || slot is! RenderBox) return null;
    if (!slot.hasSize || !slot.attached) return null;
    return root
        .globalToLocal(slot.localToGlobal(slot.size.center(Offset.zero)));
  }

  /// The lens is clean: the rings of the telescope show.
  void _lensWiped() {
    if (!_go) return;
    setState(() => _lensClean = true);
    _gameChanged();
  }

  // ── The Wizard's stones ───────────────────────────────────────────────────

  /// The pouch with the three stones comes up in the apprentice's palms and
  /// waits there, glowing, for a tap (like Baba Yaga's yarn ball).
  void _givePouch() {
    if (!_go || _pouchGiven || _satchel.isCollected(_stonesId)) return;
    _pouchGiven = true;
    setState(() {
      _handsOn = true;
      _handsOpen = true;
    });
    _handsSlide.forward(from: 0).then((_) {
      if (_go) setState(() => _pouchInHands = true);
    });
  }

  /// The tap: the pouch flies to the satchel and the hands go down.
  void _takePouch() {
    if (!_go || !_pouchInHands) return;
    _satchel.collect(_stonesId);
    final from = _pouchSpot(_screen);
    final safeTop = MediaQuery.of(context).padding.top;
    final to = Offset(_screen.width - 8 - 22, safeTop + TopBar.barHeight / 2);
    setState(() {
      _pouchInHands = false;
      _flights.add(_Flight(++_serial, '', from, to, const Size(96, 100),
          Image.asset(_pouchPicture, fit: BoxFit.contain)));
    });
    _handsSlide.reverse().then((_) {
      if (!_go) return;
      setState(() => _handsOn = false);
      _pointToDoor();
    });
  }

  /// The Wizard raises his hand towards the door; when the arm is out the
  /// door icon flies down to his fingertip.
  void _pointToDoor() {
    if (!_go || _pointing) return;
    for (final p in _pointPictures) {
      precacheImage(AssetImage(p), context).ignore();
    }
    final cfg = _cfg;
    if (cfg != null) _glideTo(cfg.lab.wizard.anchor.x, 900);
    setState(() {
      _waving = false;
      _pointing = true;
    });
  }

  /// The camera goes to the Wizard and he waves; then it goes back.
  void _waveAtCatch() {
    final cfg = _cfg;
    if (!_go || cfg == null || _pointing) return;
    for (final p in _waveFiles) {
      precacheImage(AssetImage(p), context).ignore();
    }
    _waveBackTo ??= _pos.value;
    _glideTo(cfg.lab.wizard.anchor.x, 700);
    if (_sooty) {
      // The waving frames are of the clean Wizard: in soot he only shows
      // himself for a moment (24 Nov: the clean frames flashed).
      unawaited(_wait(1600).then((_) => _waveDone()));
      return;
    }
    setState(() => _waving = true);
  }

  void _waveDone() {
    if (!_go) return;
    setState(() => _waving = false);
    final next = _afterWave;
    if (next != null) {
      _afterWave = null;
      _waveBackTo = null;
      next();
      return;
    }
    _returnCamera();
  }

  /// The camera goes back to where the player was looking.
  void _returnCamera() {
    final back = _waveBackTo;
    _waveBackTo = null;
    final cfg = _cfg;
    if (back == null || cfg == null || _pointing) return;
    // Back to where the player was looking (as a picture fraction).
    final size = _screen;
    final range = _rangeFor(size, cfg);
    final imgW = size.height * cfg.lab.imageAspect;
    if (range <= _minRange) return;
    _glideTo((back * range + size.width / 2) / imgW, 700);
  }

  void _pointDone() {
    if (!_go || _doorFrom != null) return;
    final root = _rootKey.currentContext?.findRenderObject();
    final box = _barDoorKey.currentContext?.findRenderObject();
    final from = root is RenderBox && box is RenderBox && box.hasSize
        ? root.globalToLocal(box.localToGlobal(box.size.center(Offset.zero)))
        : Offset(_screen.width - 120, 40);
    setState(() => _doorFrom = from);
    _doorDrop.forward(from: 0);
  }

  /// The pointing Wizard's box on screen: same feet and height as the
  /// standing picture.
  Rect _pointRect(Size size, WizardRoadConfig cfg, double pos) {
    final box = _wizardBox(size, cfg, pos);
    final w = box.height * _pointAspect;
    return Rect.fromLTWH(
        box.foot.dx - _pointFeetX * w, box.foot.dy - box.height, w, box.height);
  }

  /// His fingertip: the door covers the end of the twig. Kept on screen.
  Offset _fingerTip(Size size, WizardRoadConfig cfg, double pos) {
    final r = _pointRect(size, cfg, pos);
    final p =
        r.topLeft + Offset(_pointTip.dx * r.width, _pointTip.dy * r.height);
    const half = _fingerDoorSide / 2;
    return Offset((p.dx + half - 18).clamp(half + 4, size.width - half - 4),
        p.dy.clamp(120.0, size.height - half - 4));
  }

  /// The big blue door at the Wizard's fingertip; a tap leaves.
  Widget _fingerDoor(WizardRoadConfig cfg, Size size) {
    final from = _doorFrom;
    if (from == null) return const SizedBox.shrink();
    const side = _fingerDoorSide;
    return AnimatedBuilder(
      key: const Key('lab_finger_door'),
      animation: Listenable.merge([_doorDrop, _pulseClock, _pos]),
      builder: (_, __) {
        final to = _fingerTip(size, cfg, _pos.value);
        final t = Curves.easeInOutCubic.transform(_doorDrop.value);
        final c = Offset.lerp(from, to, t)!;
        final grow = 0.5 + 0.5 * t;
        // Grey and still while he talks; it wakes when he is done (24 Nov).
        final quiet = !_bubbles.any((b) => b.wizard);
        final pulse = t < 1 || !quiet
            ? 1.0
            : 1 + 0.05 * math.sin(_pulseClock.value * 2 * math.pi);
        return Positioned(
          left: c.dx - side / 2,
          top: c.dy - side / 2,
          width: side,
          height: side,
          child: Transform.scale(
            scale: grow * pulse,
            child: ColorFiltered(
              colorFilter: quiet
                  ? const ColorFilter.mode(Colors.transparent, BlendMode.dst)
                  : const ColorFilter.matrix(_greyMatrix),
              child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    PulseGlow(
                        clock: _pulseClock,
                        active: t >= 1 && !_askExit && quiet,
                        size: const Size(side, side),
                        config: _play),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: quiet ? _leave : null,
                      child: Container(
                        width: side,
                        height: side,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const RadialGradient(colors: [
                            Color(0xFF34479E),
                            Color(0xFF141C4A),
                          ]),
                          border:
                              Border.all(color: HexColors.goldenGlow, width: 3),
                          boxShadow: const [
                            BoxShadow(
                                color: Color(0xAA000000),
                                blurRadius: 10,
                                offset: Offset(0, 3)),
                          ],
                        ),
                        child: const Icon(Icons.meeting_room_rounded,
                            size: 52, color: HexColors.goldenGlow),
                      ),
                    ),
                  ]),
            ),
          ),
        );
      },
    );
  }

  double _handsHeight(Size size) => size.height * 0.5;

  /// The apprentice's bubble sits over the book in the hands.
  SpeakerAnchor _handsAnchor(Size size) {
    final base = StoryData.instance.speaker('player_hands');
    const y = 1 - (1 - ApprenticeHands.bookTop) * 0.5;
    return SpeakerAnchor(
        onImage: false, x: base.x, y: y, side: base.side, color: base.color);
  }

  Offset _pouchSpot(Size size) =>
      Offset(size.width / 2, size.height - _handsHeight(size) * 0.55 - 30);

  /// A tap on the Wizard: one of his jokes (in order) and star sparks.
  void _poke() {
    final lab = _lab;
    if (!_go || lab == null || !_goalOn || _viewOpen || _askExit) return;
    final line = lab.texts['poke_${_pokes % 4 + 1}'];
    _pokes++;
    _pokeBurst.forward(from: 0);
    if (line != null) _remarkLine(line, _wrongTurnMs);
  }

  /// A short Wizard remark: closes by itself, no ✕. It takes the place of the
  /// Wizard bubble still showing (the ask, the hint or an older remark), so
  /// there is one Wizard bubble at a time and two voices never overlap.
  void _remarkLine(String text, int ms) {
    for (final b in List.of(_bubbles)) {
      if (b.wizard) _bubbleClosed(b);
    }
    final req = _LabBubble(++_bubbleId, text, Completer<void>(),
        speaker: _Key.wizardSpeaker, wizard: true, autoCloseMs: ms);
    setState(() => _bubbles.add(req));
  }

  /// Yes: back to the crossroads. Nothing is lost (points and the journal live
  /// elsewhere). Only a done laboratory tells the crossroads the starlight
  /// comes with the player.
  void _leave() {
    if (!_go) return;
    _alive = false;
    final done = _vialFull ||
        _vialFlying ||
        (_steps?.exitResult ?? LabExit.left) == LabExit.leftWithEssence;
    Navigator.of(context).pop(done ? LabExit.leftWithEssence : LabExit.left);
  }

  // ── Pan and drag ──────────────────────────────────────────────────────────

  /// Starts the look-around between the window and the cauldron, on screens
  /// narrower than they are tall, until the player drags.
  void _startPan(WizardRoadConfig cfg) {
    // 23 Nov: the room swinging to and fro while the Wizard talked looked
    // aimless; the camera now moves only on purpose (glides, arrows, drag).
    if (!_autoPan) return;
    if (!_go || _dragged || _panClock.isAnimating) return;
    if (_screen.width / _screen.height >= 1.0) return;
    if (_rangeFor(_screen, cfg) <= _minRange) return;
    final pan = cfg.lab.pan;
    _glideFrom = _pos.value;
    _glideMs =
        ((pan.windowX - _glideFrom).abs() / pan.speedPerSec * 1000).round();
    _panClock.forward(from: 0);
  }

  void _panTick() {
    final pan = _pan;
    if (pan == null || _dragged) return;
    final ms = (_panClock.value * _panTotalMs).round();
    if (ms < _glideMs) {
      // First go to the window at the pan speed, then back and forth.
      _pos.value = _glideFrom + (pan.a - _glideFrom) * (ms / _glideMs);
    } else {
      _pos.value = pan.positionAt(ms - _glideMs);
    }
  }

  void _dragStart(DragStartDetails _) {
    // The player takes over: the pan stops for good and the hint goes.
    _dragged = true;
    _panClock.stop();
    _playerMoved();
    // A glide to the table or the telescope stops too; the step stays.
    _viewGlide?.stop();
    if (_hintOn) setState(() => _hintOn = false);
  }

  void _dragUpdate(DragUpdateDetails d, double range) {
    if (range <= _minRange) return;
    _pos.value = LabPan.dragged(_pos.value, d.delta.dx, range);
  }

  // ── Geometry ──────────────────────────────────────────────────────────────

  Alignment _alignment(double pos, double range) =>
      Alignment(range <= _minRange ? 0 : 2 * pos - 1, 0);

  /// The Wizard's feet, his height and his box on screen for [pos].
  ({Offset foot, double height, Rect rect}) _wizardBox(
      Size size, WizardRoadConfig cfg, double pos) {
    final lab = cfg.lab;
    final a = _alignment(pos, _rangeFor(size, cfg));
    final foot = coverPoint(size, lab.imageAspect, a, lab.wizard.anchor);
    final pictureH =
        math.max(size.width, size.height * lab.imageAspect) / lab.imageAspect;
    final h = lab.wizard.heightFraction * pictureH;
    final w = h * _wizardAspect;
    return (
      foot: foot,
      height: h,
      rect: Rect.fromLTWH(foot.dx - w / 2, foot.dy - h, w, h),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cfg = _cfg;
    return Scaffold(
      backgroundColor: _dark,
      body: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        // A resize stops a glide that was planned for the old size.
        if (size != _screen) _viewGlide?.stop();
        _screen = size;
        if (cfg != null && !_started) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _begin(cfg));
        }
        final started = cfg != null && _started;
        final steps = _steps;
        final lab = _lab;
        final content = Stack(key: _rootKey, fit: StackFit.expand, children: [
          const ColoredBox(color: _dark),
          if (cfg != null) _shaken(_scene(cfg, size, started)),
          if (_blasting) BlastFlash(t: _blast),
          if (_stonesOn && !_viewOpen && !_askExit)
            Positioned.fill(
              child: StoneCatch(
                key: const Key('lab_stone_catch'),
                stones: [for (final id in _stoneIds) _stonePicture(id)],
                onCaught: _stoneCaught,
                onMissed: _stoneMissed,
                onAllDone: _stonesDone,
              ),
            ),
          if (cfg != null) _hint(cfg),
          for (final f in _flights)
            FlyToBook(
              key: ValueKey('lab_flight_${f.id}'),
              from: f.from,
              to: f.to,
              size: f.size,
              duration: Duration(milliseconds: lab?.table.flyMs ?? 800),
              onDone: () => _flightDone(f),
              child: f.child,
            ),
          if (started && _bubbles.isNotEmpty && !_viewOpen)
            _bubbleLayer(cfg, size),
          // The goal line sits above the bubbles, under the top bar. While
          // the telescope is open its own hint is the only line at the top.
          // The note steps aside while the hands are up (on a phone it
          // would sit under them).
          if (started &&
              _goalOn &&
              !_viewOpen &&
              !_handsOn &&
              steps != null &&
              lab != null)
            _hud(lab, steps),
          // First the dusty lens is wiped, then the rings (23 Nov).
          if (_viewOpen && !_lensClean && _lab != null)
            Positioned.fill(
              child: LensWipe(
                hint: _lab!.text('lens_hint'),
                taskTitle: _lab!.texts['task_title'] ?? 'Task',
                onDone: _lensWiped,
                onClose: _closeTelescope,
              ),
            ),
          if (_viewOpen && _lensClean && _telescope != null && _lab != null)
            TelescopeView(
              key: const Key('telescope_view'),
              game: _telescope!,
              round: _round,
              stars: _lab!.stars,
              vialLabel: _lab!.text('vial_label'),
              hint: _lab!.texts['telescope_hint'] ?? '',
              taskTitle: _lab!.texts['task_title'] ?? 'Task',
              ringTapDeg: _lab!.ringTapDeg,
              onClose: _closeTelescope,
              onSolved: _starlightCaught,
              onWrongLine: (line) => _remarkLine(line, _wrongTurnMs),
            ),
          // While the telescope is open the bubbles go over it, so the
          // Wizard's lines can be read.
          if (started && _bubbles.isNotEmpty && _viewOpen)
            _bubbleLayer(cfg, size),
          if (_vialFlying && lab != null) _vialFlight(lab, size),
          if (_handsOn)
            ApprenticeHands(
                slide: _handsSlide,
                open: _handsOpen,
                height: _handsHeight(size)),
          // The arrows show while the player looks around on their own.
          if (cfg != null &&
              started &&
              _goalOn &&
              !_viewOpen &&
              !_handsOn &&
              !_bookPage &&
              !_stonesOn &&
              !_pointing)
            Positioned.fill(child: _panArrows(cfg, size)),
          if (_handsOn && _pouchInHands) _heldPouch(size),
          if (_bookPage && lab != null) _bookPageView(lab),
          if (cfg != null && _doorFrom != null) _fingerDoor(cfg, size),
          if (_askExit)
            ExitQuestion(
              question: _text('exit_question'),
              confirm: _text('exit_yes'),
              cancel: _text('exit_stay'),
              onConfirm: _leave,
              onCancel: () => setState(() => _askExit = false),
            ),
          // Last, so nothing covers the controls.
          TopBar(
            bookButton: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                PulseGlow(
                    key: const Key('lab_book_hint'),
                    clock: _pulseClock,
                    active: _bookHint,
                    size: const Size(84, 84),
                    config: _play),
                BookButton(onOpen: () {
                  if (_bookHint) setState(() => _bookHint = false);
                }),
              ],
            ),
            exitButton: SizedBox(
              key: _barDoorKey,
              width: 44,
              height: 44,
              child: _doorFrom != null
                  ? const SizedBox.shrink()
                  : Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        PulseGlow(
                            key: const Key('lab_bar_door_pulse'),
                            clock: _pulseClock,
                            active: _vialFull && !_askExit,
                            size: const Size(44, 44),
                            config: _play),
                        // Done (the vial is full): the door leads straight out,
                        // as in the hut (19 Nov). Before that the question stays.
                        ExitDoorButton(
                            onTap: () => _vialFull
                                ? _leave()
                                : setState(() => _askExit = true)),
                      ],
                    ),
            ),
          ),
        ]);
        // After 6 s without input the hand shows the next thing to tap.
        return ValueListenableBuilder<double>(
          valueListenable: _pos,
          child: content,
          builder: (_, __, child) => IdleHintLayer(
            targetRect: _idleTarget(size),
            onSpeak: _idleSpeak,
            helperBubbleOpen: _bubbles.any((b) => b.wizard),
            // Not while the things are hidden in the room: a hand or the
            // repeated line would give them away. The 30 s twinkle helps there.
            active: _goalOn && !_askExit && !_viewOpen && !_tableOpen,
            config: _play,
            child: child!,
          ),
        );
      }),
    );
  }

  /// The full vial flies from the close-up to the satchel (the book button).
  Widget _vialFlight(LabConfig lab, Size size) {
    final safeTop = MediaQuery.of(context).padding.top;
    final from = TelescopeView.vialOnScreen(size, safeTop);
    final to = Offset(size.width - 8 - 22, safeTop + TopBar.barHeight / 2);
    final w = math.max(from.width, 24.0), h = math.max(from.height, 40.0);
    return FlyToBook(
      key: const Key('lab_vial_flight'),
      from: from.center,
      to: to,
      size: Size(w, h),
      duration: Duration(milliseconds: lab.vialFlyMs),
      onDone: _vialLanded,
      child: StarlightVial(width: w, height: h, fill: 1),
    );
  }

  // ── The table step ────────────────────────────────────────────────────────

  /// The explosion shakes the picture (not the controls).
  Widget _shaken(Widget scene) => AnimatedBuilder(
        animation: _blast,
        child: scene,
        builder: (_, child) => Transform.translate(
          offset: _blasting
              ? labBlastShake((_blast.value * LabBlastTiming.totalMs).round())
              : Offset.zero,
          child: child,
        ),
      );

  String _goalText(LabConfig lab, LabSteps steps) {
    if (_stonesOn) return lab.text('goal_stones');
    // The vial is full but the stones are still to come (24 Nov: "done,
    // go back" showed before the pumpkins ran off).
    if (_vialFull && !_satchel.isCollected(_stonesId)) {
      return lab.text('goal_stones');
    }
    if (_vialFull) return _play.text('goal_done');
    switch (steps.step) {
      case LabStepId.table:
        return lab.text(_tableOpen ? 'goal_table' : 'goal_book');
      case LabStepId.telescope:
        return lab.text('goal_telescope');
      case LabStepId.done:
        return _play.text('goal_done');
    }
  }

  /// The task note, as in Baba Yaga's hut (23 Nov): "Task" and what to do
  /// now, the three things under it while they are being looked for. The
  /// player can drag or fold it.
  Widget _hud(LabConfig lab, LabSteps steps) => Positioned.fill(
        child: AnimatedBuilder(
          animation: steps,
          builder: (_, __) {
            final showStrip =
                (steps.step == LabStepId.table && !_vialFull && _tableOpen) ||
                    _flying.isNotEmpty;
            return TaskNote(
              key: _noteKey,
              cfg: const TaskNoteCfg(),
              title: lab.texts['task_title'] ?? 'Task',
              body: _goalText(lab, steps),
              windowHint: lab.texts['task_window_hint'] ?? '',
              strip: _stonesOn
                  ? _stoneStrip(lab)
                  : showStrip
                      ? KeyedSubtree(key: _chipKey, child: _strip(lab, steps))
                      : null,
            );
          },
        ),
      );

  /// The pouch lies in the palms, glowing and breathing, until it is tapped.
  Widget _heldPouch(Size size) {
    final c = _pouchSpot(size);
    return Positioned(
      key: const Key('held_pouch'),
      left: c.dx - 60,
      top: c.dy - 60,
      width: 120,
      height: 120,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _takePouch,
        child: Stack(alignment: Alignment.center, children: [
          PulseGlow(
              clock: _pulseClock,
              active: true,
              size: const Size(120, 120),
              config: _play),
          AnimatedBuilder(
            animation: _pulseClock,
            builder: (_, child) => Transform.scale(
                scale: 1 + 0.08 * math.sin(_pulseClock.value * 2 * math.pi),
                child: child),
            child: Image.asset(_pouchPicture,
                width: 96, height: 100, fit: BoxFit.contain),
          ),
        ]),
      ),
    );
  }

  /// Screens narrower than this push the chip below the floating points text.
  static const double _narrowWidth = 600;
  static const double _narrowChipDrop = 190;

  /// The chip's box on screen (measured when it stands, else estimated).
  Rect? _chipRect(Size size) {
    if (!_goalOn || _viewOpen || _handsOn) return null;
    final steps = _steps;
    if (steps == null) return null;
    final box = (_noteKey.currentState?.boxKey ?? _chipKey)
        .currentContext
        ?.findRenderObject();
    final root = _rootKey.currentContext?.findRenderObject();
    if (box is RenderBox && root is RenderBox && box.attached && box.hasSize) {
      return (root.globalToLocal(box.localToGlobal(Offset.zero)) & box.size)
          .inflate(6);
    }
    final top = MediaQuery.of(context).padding.top +
        TopBar.barHeight +
        _play.goalTopGapPx +
        44 +
        _play.goalGapPx +
        (size.width < _narrowWidth ? _narrowChipDrop : 0);
    return Rect.fromLTWH(8, top, 290, 62);
  }

  /// The three crystals: grey until caught.
  Widget _stoneStrip(LabConfig lab) => ItemStrip(
        key: const Key('lab_stone_strip'),
        counterTemplate: lab.text('table_counter'),
        slots: [
          for (var i = 0; i < _stoneIds.length; i++)
            ItemStripSlot(
              id: _stoneIds[i],
              found: _stonesGot.contains(i),
              landingKey: _stoneSlotKeys[_stoneIds[i]],
            ),
        ],
        slotBuilder: (context, id, size) => Image.asset(_stonePicture(id),
            width: size - 6, height: size - 6, fit: BoxFit.contain),
      );

  Widget _strip(LabConfig lab, LabSteps steps) => ItemStrip(
        key: const Key('lab_strip'),
        counterTemplate: lab.text('table_counter'),
        slots: [
          for (final id in _stripIds)
            ItemStripSlot(
              id: id,
              // A thing lights up when it has landed in its slot.
              found: steps.game.found.contains(id) && !_flying.contains(id),
              landingKey: _slotKeys[id],
            ),
        ],
        slotBuilder: (context, id, size) {
          final item = lab.item(id);
          if (item == null) return const SizedBox.shrink();
          return TablePanel.itemArt(item, size - 6);
        },
      );

  // ── The idle hint ─────────────────────────────────────────────────────────

  /// What the hand points at: the next needed thing on the table, then the
  /// telescope, then the door.
  Rect? _idleTarget(Size size) {
    final cfg = _cfg;
    final lab = _lab;
    final steps = _steps;
    if (cfg == null || lab == null || steps == null) return null;
    final a = _alignment(_pos.value, _rangeFor(size, cfg));
    if (_vialFull || steps.step == LabStepId.done) {
      return labRectOnScreen(
          size, cfg.lab.imageAspect, a, lab.doorRect, lab.picture);
    }
    if (steps.step == LabStepId.telescope) {
      if (!_telescopeReady) return null;
      return labRectOnScreen(
          size, cfg.lab.imageAspect, a, lab.telescopeRect, lab.picture);
    }
    // The gathering has no pointing hand (the layer is off then).
    return null;
  }

  void _idleSpeak() {
    final lab = _lab;
    final steps = _steps;
    if (lab == null || steps == null || _askExit || _viewOpen) return;
    // No "the door is behind you" while the stones are being caught.
    if (_stonesOn || (_vialFull && !_satchel.isCollected(_stonesId))) return;
    final step = _vialFull ? LabStepId.done : steps.step;
    // Before the rings the lens waits to be wiped (24 Nov).
    final key = step == LabStepId.telescope && !_lensClean
        ? 'idle_lens'
        : 'idle_${step.name}';
    unawaited(_say('', _Key.wizardSpeaker, wizard: true, text: lab.text(key)));
  }

  Widget _scene(WizardRoadConfig cfg, Size size, bool started) {
    final range = _rangeFor(size, cfg);
    final lab = cfg.lab;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: _dragStart,
      onHorizontalDragUpdate: (d) => _dragUpdate(d, range),
      child: ValueListenableBuilder<double>(
        valueListenable: _pos,
        builder: (_, pos, __) {
          final a = _alignment(pos, range);
          return Stack(fit: StackFit.expand, children: [
            Image.asset(
              lab.backdrop,
              key: const Key('lab_picture'),
              fit: BoxFit.cover,
              alignment: a,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, __, ___) => PlaceholderWidget(
                  key: const Key('lab_picture_placeholder'),
                  label: lab.backdrop.split('/').last,
                  color: const Color(0xFF1B2140)),
            ),
            if (started && _plan != null)
              LabLife(
                key: const Key('lab_life'),
                config: lab,
                plan: _plan!,
                pos: _pos,
                quiet: _bubbles.isNotEmpty,
              ),
            if (started && _goalOn) _pokeZone(cfg, size, pos),
            if (started && _bookOn && !_tableOpen && _lab != null)
              _tableBookZone(_lab!, lab, size, a),
            if (started && _tableOpen && _steps != null && _lab != null)
              _spots(_lab!, lab, size, a),
            if (started) _mist(cfg, size, a),
            if (_blasting && started) _smoke(cfg, size, pos),
            if (started) _wizard(cfg, size, pos),
            if (started) _pokeSparks(cfg, size, pos),
            if (started && _lab != null) _telescopeZone(_lab!, lab, size, a),
            if (started && _lab != null) _doorZone(_lab!, lab, size, a),
          ]);
        },
      ),
    );
  }

  /// The things of the room, at their spots; they follow the picture.
  Widget _spots(LabConfig lab, LabCfg cfgLab, Size size, Alignment a) {
    final steps = _steps!;
    return Positioned.fill(
      child: AnimatedBuilder(
        animation: steps,
        builder: (_, __) => LabSpots(
          lab: lab,
          screen: size,
          imageAspect: cfgLab.imageAspect,
          alignment: a,
          found: steps.game.found,
          penalised: steps.game.penalised,
          onTap: _spotTap,
          twinkleId: _twinkleId,
          twinkleSerial: _twinkleSerial,
        ),
      ),
    );
  }

  /// One step of an arrow: the camera glides a part of the screen that way.
  /// The player looks around: no planned way back is kept.
  void _playerMoved() {
    _camGen++;
    _waveBackTo = null;
  }

  void _arrowStep(int dir) {
    final cfg = _cfg;
    if (!_go || cfg == null) return;
    _playerMoved();
    final size = _screen;
    final range = _rangeFor(size, cfg);
    if (range <= _minRange) return;
    final imgW = size.height * cfg.lab.imageAspect;
    final centre = (_pos.value * range + size.width / 2) / imgW;
    _glideTo((centre + dir * 0.45 * size.width / imgW).clamp(0.0, 1.0), 450);
  }

  /// Holding an arrow keeps the camera moving.
  void _arrowDown(int dir) {
    _arrowStep(dir);
    _arrowHold?.cancel();
    _arrowHold = Timer.periodic(const Duration(milliseconds: 420), (_) {
      if (_go) _arrowStep(dir);
    });
  }

  void _arrowUp() {
    _arrowHold?.cancel();
    _arrowHold = null;
  }

  /// The golden arrows at the screen edges, only where there is more room.
  Widget _panArrows(WizardRoadConfig cfg, Size size) {
    return ValueListenableBuilder<double>(
      valueListenable: _pos,
      builder: (_, pos, __) {
        final range = _rangeFor(size, cfg);
        if (range <= _minRange) return const SizedBox.shrink();
        Widget arrow(int dir, IconData icon) => Positioned(
              key: Key(dir < 0 ? 'lab_arrow_left' : 'lab_arrow_right'),
              left: dir < 0 ? 4 : null,
              right: dir > 0 ? 4 : null,
              top: size.height * 0.5 - 32,
              width: 52,
              height: 64,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => _arrowDown(dir),
                onPointerUp: (_) => _arrowUp(),
                onPointerCancel: (_) => _arrowUp(),
                child: AnimatedBuilder(
                  animation: _pulseClock,
                  builder: (_, child) => Transform.translate(
                      offset: Offset(
                          dir * 4 * math.sin(_pulseClock.value * math.pi * 2),
                          0),
                      child: child),
                  child: Icon(icon,
                      size: 52,
                      color: HexColors.goldenGlow,
                      shadows: const [
                        Shadow(color: Colors.black, blurRadius: 10)
                      ]),
                ),
              ),
            );
        return Stack(children: [
          if (pos > 0.01) arrow(-1, Icons.chevron_left_rounded),
          if (pos < 0.99) arrow(1, Icons.chevron_right_rounded),
        ]);
      },
    );
  }

  /// The Wizard can be tapped (under the things of the room, so they win).
  Widget _pokeZone(WizardRoadConfig cfg, Size size, double pos) {
    final box = _wizardBox(size, cfg, pos);
    return Positioned.fromRect(
      rect: box.rect.deflate(box.rect.width * 0.15),
      child: SteadyTap(key: const Key('lab_wizard_poke'), onTap: _poke),
    );
  }

  /// Star sparks round the Wizard's head after a poke ("he sneezes stars").
  Widget _pokeSparks(WizardRoadConfig cfg, Size size, double pos) {
    final box = _wizardBox(size, cfg, pos);
    final head = Offset(
        box.foot.dx + box.height * cfg.lab.wizard.aspect * _faceShiftX,
        box.foot.dy - box.height * _headAt);
    final r = box.height * 0.18;
    return Positioned(
      left: head.dx - r,
      top: head.dy - r,
      width: 2 * r,
      height: 2 * r,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _pokeBurst,
          builder: (_, __) => _pokeBurst.isAnimating
              ? SparkleBurst(
                  t: _pokeBurst.value,
                  radius: r,
                  color: const Color(0xFFFFE9A8))
              : const SizedBox.shrink(),
        ),
      ),
    );
  }

  /// The dark puff at the Wizard.
  Widget _smoke(WizardRoadConfig cfg, Size size, double pos) {
    final box = _wizardBox(size, cfg, pos);
    return Positioned.fill(
      child: BlastSmoke(
        t: _blast,
        at: box.foot - Offset(0, box.height * 0.55),
        size: box.height * 0.6,
      ),
    );
  }

  /// The telescope: a soft pulsing glow once the Wizard has asked for it, and
  /// a tap zone (at least 44 x 44) that opens the close-up. Before that a tap
  /// does nothing.
  Widget _telescopeZone(LabConfig lab, LabCfg cfgLab, Size size, Alignment a) {
    final r = labRectOnScreen(
        size, cfgLab.imageAspect, a, lab.telescopeRect, lab.picture);
    final glow = labRectOnScreen(
        size, cfgLab.imageAspect, a, lab.telescopeGlow, lab.picture);
    final zone = Rect.fromCenter(
        center: r.center,
        width: math.max(r.width, kMinHit),
        height: math.max(r.height, kMinHit));
    final glowing = _telescopeReady && !_viewOpen && !_vialFull;
    return Positioned.fill(
      child: Stack(children: [
        if (glowing)
          Positioned.fromRect(
            rect: glow,
            child: PulseGlow(
              key: const Key('lab_telescope_glow'),
              clock: _pulseClock,
              active: true,
              size: glow.size,
              config: _play,
              painterBuilder: (fade, pulse) => _TelescopeGlow(fade, pulse),
            ),
          ),
        Positioned.fromRect(
          rect: zone,
          child: SteadyTap(
              key: const Key('lab_telescope_zone'), onTap: _openTelescope),
        ),
      ]),
    );
  }

  /// The door of the laboratory: a tappable zone (at least 44 x 44) that asks
  /// "Back to the crossroads?".
  Widget _doorZone(LabConfig lab, LabCfg cfgLab, Size size, Alignment a) {
    final r =
        labRectOnScreen(size, cfgLab.imageAspect, a, lab.doorRect, lab.picture);
    final zone = Rect.fromCenter(
        center: r.center,
        width: math.max(r.width, kMinHit),
        height: math.max(r.height, kMinHit));
    return Positioned.fromRect(
      rect: zone,
      child: Stack(fit: StackFit.expand, children: [
        // The door glows while the laboratory is done; it stays tappable.
        PulseGlow(
            key: const Key('lab_door_pulse'),
            clock: _pulseClock,
            // Not while his blue door waits at his finger (23 Nov: too much
            // was blinking at once).
            active: _vialFull && !_askExit && _doorFrom == null,
            size: zone.size,
            config: _play),
        SteadyTap(
          key: const Key('lab_door_zone'),
          // Like the top-bar door: straight out once the vial is full.
          onTap: () => _vialFull ? _leave() : setState(() => _askExit = true),
        ),
      ]),
    );
  }

  /// The glowing mist on the rug; it thins away once the Wizard has appeared.
  Widget _mist(WizardRoadConfig cfg, Size size, Alignment a) {
    final lab = cfg.lab;
    final tl = _timeline!;
    final pictureH =
        math.max(size.width, size.height * lab.imageAspect) / lab.imageAspect;
    final d = lab.mist.size * pictureH;
    final c = coverPoint(size, lab.imageAspect, a, lab.mist.anchor);
    return Positioned(
      left: c.dx - d / 2,
      top: c.dy - d / 2,
      width: d,
      height: d,
      child: AnimatedBuilder(
        animation: _intro,
        builder: (_, __) {
          final t = (_intro.value * tl.endMs).round();
          return GlowMist(
            key: const Key('lab_mist'),
            progress: _swirl,
            diameter: d,
            opacity: tl.mistOpacity(t),
          );
        },
      ),
    );
  }

  /// The Wizard, feet on the rug, fading in out of the mist.
  Widget _wizard(WizardRoadConfig cfg, Size size, double pos) {
    final tl = _timeline!;
    final box = _wizardBox(size, cfg, pos);
    final sooty = _sooty && (_lab?.wizardSooty.isNotEmpty ?? false);
    final image = sooty ? _lab!.wizardSooty : cfg.lab.wizard.image;
    if (_waving && !_pointing) {
      final box = _wizardBox(size, cfg, pos);
      final h = box.height * _waveHeightK;
      final w = h * _waveAspect;
      final r =
          Rect.fromLTWH(box.foot.dx - _waveFeetX * w, box.foot.dy - h, w, h);
      return Positioned.fromRect(
        rect: r,
        child: IgnorePointer(
          child: FrameAnimationWidget(
            key: const Key('lab_wizard_wave'),
            frames: _wavePictures,
            fps: 12,
            loop: false,
            onComplete: _waveDone,
            width: r.width,
            height: r.height,
            loading: Image.asset(image, fit: BoxFit.fitHeight),
          ),
        ),
      );
    }
    if (sooty && _sootyClip > 0 && !_pointing) {
      final read = _sootyClip == 1;
      final h = box.height * (read ? _readHeightK : _smokeHeightK);
      final w = h * (read ? _readAspect : _smokeAspect);
      final feetX = read ? _readFeetX : _smokeFeetX;
      final r = Rect.fromLTWH(box.foot.dx - feetX * w, box.foot.dy - h, w, h);
      return Positioned.fromRect(
        rect: r,
        child: IgnorePointer(
          child: FrameAnimationWidget(
            key: Key(read ? 'lab_wizard_sooty_read' : 'lab_wizard_sooty_smoke'),
            frames: read ? _readPictures : _smokePictures,
            fps: 8,
            loop: read, // the cough plays once
            width: r.width,
            height: r.height,
            loading: Image.asset(image, fit: BoxFit.fitHeight),
          ),
        ),
      );
    }
    if (_pointing) {
      final r = _pointRect(size, cfg, pos);
      return Positioned.fromRect(
        rect: r,
        child: IgnorePointer(
          child: FrameAnimationWidget(
            key: const Key('lab_wizard_point'),
            frames: _pointPictures,
            fps: _pointFps,
            loop: false,
            onComplete: _pointDone,
            width: r.width,
            height: r.height,
            loading: Image.asset(image, fit: BoxFit.fitHeight),
          ),
        ),
      );
    }
    return Positioned(
      left: box.foot.dx,
      top: box.foot.dy,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -1),
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _intro,
            builder: (_, child) {
              final t = (_intro.value * tl.endMs).round();
              return Opacity(opacity: tl.wizardOpacity(t), child: child);
            },
            child: SizedBox(
              height: box.height,
              child: Image.asset(
                image,
                key: Key(sooty ? 'lab_wizard_sooty' : 'lab_wizard_sprite'),
                fit: BoxFit.fitHeight,
                errorBuilder: (_, __, ___) => PlaceholderWidget(
                  key: const Key('lab_wizard_placeholder'),
                  label: image.split('/').last,
                  color: const Color(0xFF3B4FA0),
                  width: box.height * _placeholderAspect,
                  height: box.height,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hint(WizardRoadConfig cfg) {
    return IgnorePointer(
      child: SafeArea(
        child: Align(
          alignment: const Alignment(0, -0.7),
          child: AnimatedOpacity(
            key: const Key('lab_drag_hint'),
            opacity: _hintOn ? 1 : 0,
            duration: const Duration(milliseconds: 500),
            child: Text(
              _text(_Key.dragHint),
              textAlign: TextAlign.center,
              style: bubbleTextStyle(),
            ),
          ),
        ),
      ),
    );
  }

  /// Places the bubbles keep off besides the Wizard: the counter chip and,
  /// while it is open, the telescope.
  List<Rect> _avoidRects(Size size) {
    final chip = _chipRect(size);
    return [
      if (chip != null) chip,
      if (_viewOpen)
        TelescopeView.layoutFor(size, MediaQuery.of(context).padding.top).stage,
    ];
  }

  /// Bubbles follow the Wizard as the picture is panned and keep off him.
  Widget _bubbleLayer(WizardRoadConfig cfg, Size size) {
    final layout = sceneLayoutFor(size.width / size.height).name;
    final side = cfg.lab.wizard.bubbleSideFor(layout);
    return ValueListenableBuilder<double>(
      valueListenable: _pos,
      builder: (_, pos, __) {
        final box = _wizardBox(size, cfg, pos);
        final head = Offset(
          ((box.foot.dx + box.height * cfg.lab.wizard.aspect * _faceShiftX) /
                  size.width)
              .clamp(0.0, 1.0),
          ((box.foot.dy - box.height * _headAt) / size.height).clamp(0.0, 1.0),
        );
        return BubbleStage(
          entries: [
            for (final b in _bubbles)
              BubbleEntry(
                id: b.id,
                speaker: b.speaker,
                lineKey: b.lineKey,
                text: b.text,
                autoCloseMs: b.autoCloseMs,
                showClose: b.autoCloseMs == null,
                anchor: b.wizard
                    ? SpeakerAnchor(
                        onImage: false,
                        x: head.dx,
                        y: head.dy,
                        faceW: box.height * _faceW / size.height,
                        faceH: box.height * _faceH / size.height,
                        side: side,
                        color: _wizardBlue,
                      )
                    : b.hands
                        ? _handsAnchor(size)
                        : StoryData.instance.speaker(b.speaker),
                onDone: () => _bubbleClosed(b),
              ),
          ],
          // The apprentice's bubble keeps to the book, not away from the
          // Wizard (23 Nov: pushed off him it sat at his mouth).
          avoid: (_) => [
            if (!_bubbles.any((b) => b.hands)) box.rect,
            ..._avoidRects(size)
          ],
        );
      },
    );
  }
}

/// The soft violet-blue pulse around the telescope: additive, fades to
/// nothing at its edge. [fade] and [pulse] are 0..1 (see [PulseGlow]).
class _TelescopeGlow extends CustomPainter {
  const _TelescopeGlow(this.fade, this.pulse);
  final double fade, pulse;

  @override
  void paint(Canvas canvas, Size size) {
    if (fade <= 0) return;
    final k = 0.55 + 0.45 * pulse;
    softGlow(canvas, size.center(Offset.zero), size.longestSide * 0.55,
        const Color(0xFF9C8CFF).withOpacity((0.35 + 0.4 * k) * fade));
  }

  @override
  bool shouldRepaint(_TelescopeGlow oldDelegate) =>
      oldDelegate.fade != fade || oldDelegate.pulse != pulse;
}
