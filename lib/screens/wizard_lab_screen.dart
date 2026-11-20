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
import '../game/journal_state.dart';
import '../game/lab_plans.dart';
import '../game/recipe_store.dart';
import '../game/voice_service.dart';
import '../game/yaga_kitchen.dart' show GatherResult;
import '../game/yaga_trip.dart';
import '../widgets/book_button.dart';
import '../widgets/finale/draw_kit.dart' show softGlow;
import '../widgets/finale/lab_geometry.dart';
import '../widgets/finale/starlight_vial.dart';
import '../widgets/finale/telescope_view.dart';
import '../widgets/fly_to_book.dart';
import '../widgets/glow_mist.dart';
import '../widgets/hut_inside_effects.dart' show coverPoint;
import '../widgets/lab_blast.dart';
import '../widgets/lab_life.dart';
import '../widgets/placeholder_asset.dart';
import '../widgets/play/idle_hint_layer.dart';
import '../widgets/play/item_strip.dart';
import '../widgets/play/lab_spots.dart';
import '../widgets/play/play_hud.dart';
import '../widgets/play/pulse_glow.dart';
import '../widgets/play/table_panel.dart';
import '../widgets/story_bubble.dart';
import '../widgets/exit_question.dart';
import '../widgets/top_bar.dart';
import '../widgets/tr_text.dart';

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
      this.autoCloseMs});
  final int id;
  final String text;
  final Completer<void> done;
  final String speaker;
  final String? lineKey;

  /// The Wizard's bubble follows him as the picture is panned.
  final bool wizard;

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
    _intro = AnimationController(vsync: this, duration: const Duration(seconds: 1));
    _swirl = AnimationController(vsync: this, duration: const Duration(seconds: 9));
    _pulseClock = makePulseClock(this);
    _blast = AnimationController(
        vsync: this, duration: const Duration(milliseconds: LabBlastTiming.totalMs))
      ..addStatusListener((st) {
        if (st == AnimationStatus.completed && mounted) {
          setState(() => _blasting = false);
        }
      });
    _panClock = AnimationController(
        vsync: this, duration: const Duration(milliseconds: _panTotalMs))
      ..addListener(_panTick);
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
    _steps?.removeListener(_gameChanged);
    _steps?.dispose();
    _viewGlide?.dispose();
    _round?.dispose();
    _blast.dispose();
    _pulseClock.dispose();
    _intro.dispose();
    _swirl.dispose();
    _panClock.dispose();
    _pos.dispose();
    // The ghost frames are big; the next screen does not need them.
    evictFrames(kGhostFrames);
    final life = _cfg?.lab.life;
    if (life != null) {
      evictFrames(numberedFrames(life.jackDir, life.jackPrefix, life.jackCount));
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
    await _say(_Key.apprenticeLine, _Key.playerSpeaker,
        lineKey: _Key.apprenticeSound);
    if (!_go) return;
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
      String? text,
      int? autoCloseMs}) async {
    if (!_go) return;
    final done = Completer<void>();
    final req = _LabBubble(++_bubbleId, text ?? _text(textKey), done,
        speaker: speaker,
        lineKey: lineKey,
        wizard: wizard,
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
  bool _partCollected() =>
      _satchel.isCollected(_partId) || _progress.labDone;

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
      final list = lab.revisit[
          _partCollected() ? 'revisit_done' : 'revisit_progress'];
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
      final collected = _satchel.isCollected(_partId) ||
          progress.labDone ||
          game.vialFilled;
      if (collected) {
        // The finished state: the vial stands full, nothing to gather.
        _solvedHandled = true;
        setState(() {
          _vialFull = true;
          _goalOn = true;
        });
        return;
      }
      setState(() => _goalOn = true);
      if (steps.step == LabStepId.telescope) {
        // Back after the table: the telescope is waiting.
        _setTelescopeReady(true);
        return;
      }
      if (steps.step != LabStepId.table) return;
      _greeted = true;
      _gameChanged();
      setState(() => _tableOpen = true);
      _startFindHint(lab);
      _glideTo(lab.table.tableX, lab.table.glideMs);
      if (!silent) {
        await _say('', _Key.wizardSpeaker,
            wizard: true, text: lab.text('table_ask'));
      }
    } catch (e) {
      debugPrint('[WizardLabScreen] table could not start: $e');
    }
  }

  static const String _partId = 'magician_part';

  void _gameChanged() {
    final steps = _steps;
    if (steps == null) return;
    _progress.saveLab({...steps.toJson(), 'greeted': _greeted});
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
    final result = steps.tapItem(item.id);
    switch (result) {
      case GatherResult.right:
        _findHint?.found();
        _flyItem(item, rect);
        if (steps.step != LabStepId.table) {
          // The third thing: the camera glides to the telescope and it starts
          // to glow.
          setState(() => _tableOpen = false);
          _glideTo(lab.table.telescopeX, lab.table.toTelescopeMs);
          _setTelescopeReady(true);
        }
      case GatherResult.wrong:
        if (item.trap) {
          _explode(lab);
        } else {
          _remarkLine(lab.text(item.lineKey ?? ''), lab.wrongBubbleMs);
        }
      case GatherResult.wrongAgain:
        // Every decoy tap gets the remark; only the first one costs a point.
        if (!item.trap) _remarkLine(lab.text(item.lineKey ?? ''), lab.wrongBubbleMs);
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
    final audio = _audio;
    if (audio != null && audio.isSoundOn) {
      AudioService.instance.playOnce('assets/audio/bam.mp3', audio).ignore();
    }
    setState(() {
      _sooty = true;
      _blasting = true;
    });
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
  }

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
    return root.globalToLocal(slot.localToGlobal(slot.size.center(Offset.zero)));
  }

  void _flightDone(_Flight f) {
    if (!mounted) return;
    setState(() {
      _flights.removeWhere((e) => e.id == f.id);
      _flying.remove(f.itemId);
    });
  }

  void _setTelescopeReady(bool on) {
    if (!_go || _vialFull) return;
    setState(() => _telescopeReady = on);
  }

  void _openTelescope() {
    if (!_go || !_telescopeReady || _viewOpen || _vialFull) return;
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
    });
    final lab = _lab;
    if (lab != null) {
      unawaited(_say('', _Key.wizardSpeaker,
          wizard: true, text: lab.text('starlight')));
    }
  }

  void _vialLanded() {
    if (!_go) return;
    setState(() {
      _vialFlying = false;
      _viewOpen = false;
      _vialFull = true;
    });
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
    if (!_go || _dragged || _panClock.isAnimating) return;
    if (_screen.width / _screen.height >= 1.0) return;
    if (_rangeFor(_screen, cfg) <= _minRange) return;
    final pan = cfg.lab.pan;
    _glideFrom = _pos.value;
    _glideMs = ((pan.windowX - _glideFrom).abs() / pan.speedPerSec * 1000).round();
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
    final pictureH = math.max(size.width, size.height * lab.imageAspect) /
        lab.imageAspect;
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
          if (started && _goalOn && !_viewOpen && steps != null && lab != null)
            _hud(lab, steps),
          if (_viewOpen && _telescope != null && _lab != null)
            TelescopeView(
              key: const Key('telescope_view'),
              game: _telescope!,
              round: _round,
              stars: _lab!.stars,
              vialLabel: _lab!.text('vial_label'),
              hint: _lab!.texts['telescope_hint'] ?? '',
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
            bookButton: const BookButton(),
            exitButton: SizedBox(
              width: 44,
              height: 44,
              child: Stack(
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
                      onTap: () =>
                          _vialFull ? _leave() : setState(() => _askExit = true)),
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
    if (_vialFull) return _play.text('goal_done');
    switch (steps.step) {
      case LabStepId.table:
        return lab.text('goal_table');
      case LabStepId.telescope:
        return lab.text('goal_telescope');
      case LabStepId.done:
        return _play.text('goal_done');
    }
  }

  /// The goal line, and under it the three things while the table is open.
  Widget _hud(LabConfig lab, LabSteps steps) => AnimatedBuilder(
        animation: steps,
        builder: (_, __) {
          final showStrip =
              (steps.step == LabStepId.table && !_vialFull) || _flying.isNotEmpty;
          return PlayHud(
            stepText: _goalText(lab, steps),
            config: _play,
            strip: showStrip ? _chip(lab, steps) : null,
          );
        },
      );

  /// The counter chip sits on the left under the goal line, away from the
  /// middle where the floating "+5" text rises and where the Wizard talks. On
  /// a narrow screen the text covers the whole width at the top, so the chip
  /// waits below it.
  Widget _chip(LabConfig lab, LabSteps steps) => Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(
              left: 8, top: _screen.width < _narrowWidth ? _narrowChipDrop : 0),
          child: KeyedSubtree(key: _chipKey, child: _strip(lab, steps)),
        ),
      );

  /// Screens narrower than this push the chip below the floating points text.
  static const double _narrowWidth = 600;
  static const double _narrowChipDrop = 190;

  /// The chip's box on screen (measured when it stands, else estimated).
  Rect? _chipRect(Size size) {
    if (!_goalOn || _viewOpen || _vialFull) return null;
    final steps = _steps;
    if (steps == null || steps.step != LabStepId.table) return null;
    final box = _chipKey.currentContext?.findRenderObject();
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
    final step = _vialFull ? LabStepId.done : steps.step;
    unawaited(_say('', _Key.wizardSpeaker,
        wizard: true, text: lab.text('idle_${step.name}')));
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
            if (started && _tableOpen && _steps != null && _lab != null)
              _spots(_lab!, lab, size, a),
            if (started) _mist(cfg, size, a),
            if (_blasting && started) _smoke(cfg, size, pos),
            if (started) _wizard(cfg, size, pos),
            if (started && _lab != null) _vial(_lab!, lab, size, a),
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

  /// The starlight vial on the table: empty until the telescope is solved.
  Widget _vial(LabConfig lab, LabCfg cfgLab, Size size, Alignment a) {
    final r = labRectOnScreen(
        size, cfgLab.imageAspect, a, lab.vialRect, lab.picture);
    return Positioned.fromRect(
      rect: r,
      child: IgnorePointer(
        child: StarlightVial(
          key: const Key('lab_vial'),
          width: r.width,
          height: r.height,
          fill: _vialFull ? 1 : 0,
        ),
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
          child: GestureDetector(
            key: const Key('lab_telescope_zone'),
            behavior: HitTestBehavior.opaque,
            onTap: _openTelescope,
          ),
        ),
      ]),
    );
  }

  /// The door of the laboratory: a tappable zone (at least 44 x 44) that asks
  /// "Back to the crossroads?".
  Widget _doorZone(LabConfig lab, LabCfg cfgLab, Size size, Alignment a) {
    final r = labRectOnScreen(
        size, cfgLab.imageAspect, a, lab.doorRect, lab.picture);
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
            active: _vialFull && !_askExit,
            size: zone.size,
            config: _play),
        GestureDetector(
          key: const Key('lab_door_zone'),
          behavior: HitTestBehavior.opaque,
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
    final pictureH = math.max(size.width, size.height * lab.imageAspect) /
        lab.imageAspect;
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
                    : StoryData.instance.speaker(b.speaker),
                onDone: () => _bubbleClosed(b),
              ),
          ],
          avoid: (_) => [box.rect, ..._avoidRects(size)],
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
