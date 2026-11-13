// The greeting is a chain of awaits; every one is followed by a `_go` check
// (mounted and not disposed) before `context` or `setState` is used again.
// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../data/finale_config.dart';
import '../data/scene_data.dart';
import '../data/story_data.dart';
import '../data/wizard_road_config.dart';
import '../data/wizard_road_texts.dart';
import '../game/artifacts_state.dart';
import '../game/finale/finale_progress.dart';
import '../game/finale/lab_exit.dart';
import '../game/finale/lab_game.dart';
import '../game/finale/telescope_game.dart';
import '../game/frame_cache.dart';
import '../game/journal_state.dart';
import '../game/lab_plans.dart';
import '../game/recipe_store.dart';
import '../game/voice_service.dart';
import '../game/yaga_kitchen.dart' show GatherResult;
import '../game/yaga_trip.dart';
import '../widgets/book_button.dart';
import '../widgets/finale/draw_kit.dart' show softGlow;
import '../widgets/finale/lab_items_layer.dart';
import '../widgets/finale/progress_chip.dart';
import '../widgets/finale/starlight_vial.dart';
import '../widgets/finale/telescope_view.dart';
import '../widgets/glow_mist.dart';
import '../widgets/hut_inside_effects.dart' show coverPoint;
import '../widgets/lab_life.dart';
import '../widgets/placeholder_asset.dart';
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

  @override
  State<WizardLabScreen> createState() => _WizardLabScreenState();
}

class _WizardLabScreenState extends State<WizardLabScreen>
    with TickerProviderStateMixin {
  static const Color _dark = Color(0xFF0B0907);

  /// Below this many pixels of hidden picture there is nothing to look at.
  static const double _minRange = 8;

  /// The pan clock runs this long; one visit never gets near it.
  static const int _panTotalMs = 3600 * 1000;

  late final AnimationController _intro; // mist and Wizard, once
  late final AnimationController _swirl; // mist swirl, looping
  late final AnimationController _panClock; // automatic look-around
  late final AnimationController _glowPulse; // the telescope, 2 s a cycle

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
  LabGame? _game;
  bool _gathering = false; // the six items are on the shelves
  bool _askedOnce = false;
  Timer? _hintTimer;

  // The telescope and the starlight vial.
  TelescopeGame? _telescope;
  bool _telescopeReady = false; // glowing and tappable
  bool _viewOpen = false;
  bool _vialFull = false;
  bool _solvedHandled = false;
  JournalState get _journal => widget.journal ?? JournalState.instance;
  ArtifactsState get _satchel => widget.artifacts ?? ArtifactsState.instance;
  FinaleProgress get _progress => widget.progress ?? FinaleProgress.instance;

  final List<_LabBubble> _bubbles = [];
  int _bubbleId = 0;
  final Set<Timer> _timers = {};

  bool get _go => mounted && _alive;

  @override
  void initState() {
    super.initState();
    // The laboratory is reached: this trip is over.
    YagaTrip.instance.reset();
    _intro = AnimationController(vsync: this, duration: const Duration(seconds: 1));
    _swirl = AnimationController(vsync: this, duration: const Duration(seconds: 9));
    _glowPulse = AnimationController(
        vsync: this, duration: const Duration(seconds: 2));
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
  }

  @override
  void dispose() {
    _alive = false;
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    _hintTimer?.cancel();
    _game?.removeListener(_gameChanged);
    _intro.dispose();
    _swirl.dispose();
    _panClock.dispose();
    _glowPulse.dispose();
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
    t = Timer(Duration(milliseconds: math.max(0, ms)), () {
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

  /// After the greeting: the Wizard asks once and the six items are on the
  /// shelves. Nothing starts when the part is already in the satchel.
  Future<void> _startFinale() async {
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
      game.addListener(_gameChanged);
      _game = game;
      _telescope ??= TelescopeGame(start: lab.telescopeStart);
      final collected = _satchel.isCollected(_partId) ||
          progress.labDone ||
          game.vialFilled;
      if (collected) {
        // The finished state: the vial stands full, nothing to gather.
        _solvedHandled = true;
        setState(() => _vialFull = true);
        return;
      }
      if (game.stage == LabStage.telescope) {
        // Back after the gathering: the telescope is waiting.
        _setTelescopeReady(true);
        return;
      }
      if (game.stage != LabStage.gathering) return;
      setState(() => _gathering = true);
      _armHint(lab);
      if (!_askedOnce) {
        _askedOnce = true;
        await _say('', _Key.wizardSpeaker,
            wizard: true, text: lab.text('ask'));
      }
    } catch (e) {
      debugPrint('[WizardLabScreen] gathering could not start: $e');
    }
  }

  static const String _partId = 'magician_part';

  void _gameChanged() => _progress.saveLab(_game!.toJson());

  /// 20 seconds after the step started or after the last right item, the
  /// Wizard hints once; the count starts again with the next right item.
  void _armHint(LabConfig lab) {
    _hintTimer?.cancel();
    _hintTimer = null;
    final game = _game;
    if (game == null || game.stage != LabStage.gathering) return;
    _hintTimer = Timer(Duration(seconds: lab.hintAfterSec), () {
      _hintTimer = null;
      if (!_go || _game?.stage != LabStage.gathering) return;
      unawaited(_say('', _Key.wizardSpeaker,
          wizard: true, text: lab.text('hint')));
    });
  }

  /// The layer reports what a taken item meant.
  void _taken(LabItemDef item, GatherResult result) {
    final lab = _lab;
    final game = _game;
    if (lab == null || game == null || !_go) return;
    switch (result) {
      case GatherResult.right:
        if (game.stage == LabStage.gathering) {
          _armHint(lab);
        } else {
          _hintTimer?.cancel();
          _hintTimer = null;
          // The telescope glows only once the line is over.
          unawaited(_say('', _Key.wizardSpeaker,
                  wizard: true, text: lab.text('found_all'))
              .then((_) => _setTelescopeReady(true)));
        }
      case GatherResult.wrong:
        _remarkLine(lab.text(item.lineKey ?? ''), lab.wrongBubbleMs);
      case GatherResult.wrongAgain:
      case GatherResult.ignored:
        break;
    }
  }

  void _setTelescopeReady(bool on) {
    if (!_go || _vialFull) return;
    setState(() => _telescopeReady = on);
    if (on) {
      _glowPulse.repeat();
    } else {
      _glowPulse.stop();
    }
  }

  void _openTelescope() {
    if (!_go || !_telescopeReady || _viewOpen || _vialFull) return;
    _glowPulse.stop();
    setState(() => _viewOpen = true);
  }

  void _closeTelescope() {
    if (!_go) return;
    setState(() => _viewOpen = false);
    if (_telescopeReady && !_vialFull) _glowPulse.repeat();
  }

  /// The vial is full: the task, the satchel card and the Wizard's line, once.
  void _starlightCaught() {
    if (!_go || _solvedHandled) return;
    _solvedHandled = true;
    _game?.fillVial();
    _glowPulse.stop();
    setState(() {
      _viewOpen = false;
      _vialFull = true;
      _telescopeReady = false;
    });
    _journal.complete('magician_essence');
    _satchel.collect(_partId);
    _progress.advance(FinalePhase.labDone);
    final lab = _lab;
    if (lab != null) {
      unawaited(_say('', _Key.wizardSpeaker,
          wizard: true, text: lab.text('starlight')));
    }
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
  /// elsewhere). With the Magician's part in the satchel the crossroads is
  /// told so.
  void _leave() {
    if (!_go) return;
    _alive = false;
    final withPart = _satchel.carried.any((i) => i.id == _partId);
    Navigator.of(context)
        .pop(withPart ? LabExit.leftWithEssence : LabExit.left);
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
        _screen = size;
        if (cfg != null && !_started) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _begin(cfg));
        }
        final started = cfg != null && _started;
        return Stack(fit: StackFit.expand, children: [
          const ColoredBox(color: _dark),
          if (cfg != null) _scene(cfg, size, started),
          if (cfg != null) _hint(cfg),
          if (started && _gathering && _game != null && _lab != null)
            _progressChip(_lab!, _game!),
          if (started && _bubbles.isNotEmpty) _bubbleLayer(cfg, size),
          if (_viewOpen && _telescope != null && _lab != null)
            TelescopeView(
              key: const Key('telescope_view'),
              game: _telescope!,
              stars: _lab!.stars,
              vialLabel: _lab!.text('vial_label'),
              onClose: _closeTelescope,
              onSolved: _starlightCaught,
            ),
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
            exitButton:
                ExitDoorButton(onTap: () => setState(() => _askExit = true)),
          ),
        ]);
      }),
    );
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
            if (started) _mist(cfg, size, a),
            if (started) _wizard(cfg, size, pos),
            if (started && _gathering && _game != null && _lab != null)
              LabItemsLayer(
                key: const Key('lab_items'),
                config: _lab!,
                game: _game!,
                screen: size,
                alignment: a,
                imageAspect: lab.imageAspect,
                bookTarget: Offset(
                    size.width - 30, MediaQuery.of(context).padding.top + 27),
                onResult: _taken,
              ),
            if (started && _lab != null) _vial(_lab!, lab, size, a),
            if (started && _lab != null) _telescopeZone(_lab!, lab, size, a),
            if (started && _lab != null) _doorZone(_lab!, lab, size, a),
          ]);
        },
      ),
    );
  }

  /// Screen rectangles of the items still on the shelves, so bubbles keep
  /// off them when there is room elsewhere.
  List<Rect> _itemRects(WizardRoadConfig cfg, Size size, double pos) {
    final lab = _lab;
    final game = _game;
    if (!_gathering || lab == null || game == null) return const [];
    if (game.stage != LabStage.gathering) return const [];
    final a = _alignment(pos, _rangeFor(size, cfg));
    return [
      for (final i in lab.items)
        if (!game.found.contains(i.id))
          labRectOnScreen(size, cfg.lab.imageAspect, a, i.rect, lab.picture),
    ];
  }

  /// `The Magician's part n/3` under the top bar while the items are gathered.
  Widget _progressChip(LabConfig lab, LabGame game) {
    return AnimatedBuilder(
      animation: game,
      builder: (_, __) => ProgressChip(
        label: lab.chipLabel,
        found: game.found.length,
        total: lab.required.length,
        visible: game.stage == LabStage.gathering,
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
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _glowPulse,
                builder: (_, __) => CustomPaint(
                  key: const Key('lab_telescope_glow'),
                  painter: _TelescopeGlow(_glowPulse.value),
                ),
              ),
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
      child: GestureDetector(
        key: const Key('lab_door_zone'),
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _askExit = true),
      ),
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
    final image = cfg.lab.wizard.image;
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
                key: const Key('lab_wizard_sprite'),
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
          avoid: (_) => [box.rect, ..._itemRects(cfg, size, pos)],
        );
      },
    );
  }
}

/// The soft violet-blue pulse around the telescope: additive, fades to
/// nothing at its edge. [t] 0..1 is the position in the 2 s cycle.
class _TelescopeGlow extends CustomPainter {
  const _TelescopeGlow(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final k = 0.55 + 0.45 * math.sin(t * 2 * math.pi);
    softGlow(canvas, size.center(Offset.zero), size.longestSide * 0.55,
        const Color(0xFF9C8CFF).withOpacity(0.35 + 0.4 * k));
  }

  @override
  bool shouldRepaint(_TelescopeGlow oldDelegate) => oldDelegate.t != t;
}
