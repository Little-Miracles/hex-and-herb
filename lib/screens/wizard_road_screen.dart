// The story is a chain of awaits; every one is followed by a `_go` check
// (mounted and not disposed) before `context` or `setState` is used again.
// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/pause_controller.dart';
import '../game/place_store.dart';
import '../game/visit_store.dart';
import '../data/scene_data.dart';
import '../data/story_data.dart';
import '../data/wizard_road_config.dart';
import '../data/wizard_road_texts.dart';
import '../game/audio_state.dart';
import '../game/exit_relay.dart';
import '../game/journal_state.dart';
import '../game/road_sfx.dart';
import '../game/kick_plan.dart';
import '../game/round_logic.dart';
import '../game/wizard_return_plan.dart' show WizardExit;
import '../game/rope_round.dart' show PointsLedger;
import '../game/tower_spell_choice.dart';
import '../game/voice_service.dart';
import '../game/wizard_road_order.dart';
import '../game/yaga_trip.dart';
import '../widgets/balcony_bats.dart';
import '../widgets/blinking_door.dart';
import '../widgets/book_button.dart';
import '../widgets/castle_veil.dart';
import '../widgets/cover_frames.dart';
import '../widgets/gate_light_swell.dart';
import '../widgets/gate_stage.dart';
import '../widgets/glow_mist.dart';
import '../widgets/glow_prints.dart';
import '../widgets/placeholder_asset.dart';
import '../widgets/road_flash.dart';
import '../widgets/star_space.dart';
import '../widgets/story_bubble.dart';
import '../widgets/top_bar.dart';
import '../widgets/tower_cards.dart';
import '../widgets/yaga_kick_view.dart';
import '../game/points_rules.dart';

export '../game/wizard_return_plan.dart' show WizardExit;
export '../game/wizard_road_order.dart' show WizardStage;

/// Route of the laboratory (the same string as `Routes.wizardLab`; the screen
/// does not import main.dart).
const String _wizardLabRoute = '/wizard-lab';

/// Passed in `RouteSettings.arguments`. Default: start at the tower.
class WizardRoadArgs {
  const WizardRoadArgs({
    this.startAtStarSpace = false,
    this.startAtYaga = false,
    this.startAtCastle = false,
    this.startAtDoor = false,
    this.forceGates = false,
  });

  /// Skip the veil and the footprints and start in the star space.
  final bool startAtStarSpace;

  /// Debug jump: go straight to Baba Yaga's hut outcome, no gate needed.
  final bool startAtYaga;

  /// Debug jump: the castle is already open, the Wizard asks, spell cards.
  final bool startAtCastle;

  /// A later trip after the gates were passed once: no stars, gates or
  /// spell; the open tower with its blinking door. Set by the screen itself.
  final bool startAtDoor;

  /// Debug jump: the gates are played even after they were passed once.
  final bool forceGates;
}

/// The Wizard's road: a small stage machine (see the design document).
///
/// This file holds the loading state and the tower stage. Later stages plug
/// into the same stack: footprints, star space, gate outcomes.
/// The "you again?" line for return trip [trips] (1 = the first return):
/// wizard_revisit_1, _2, _3, then from the start.
String wizardRevisitGreetingKey(int trips) =>
    'wizard_revisit_${((trips < 1 ? 1 : trips) - 1) % 3 + 1}';

class WizardRoadScreen extends StatefulWidget {
  const WizardRoadScreen({
    super.key,
    this.args,
    @visibleForTesting this.config,
    @visibleForTesting this.random,
    @visibleForTesting this.sfx,
    @visibleForTesting this.ledger,
    @visibleForTesting this.trip,
  });

  /// Normally null: the route settings carry the arguments.
  final WizardRoadArgs? args;

  /// Tests pass the config so nothing is read from the asset bundle.
  final WizardRoadConfig? config;

  /// Tests pass a seeded [math.Random].
  final math.Random? random;

  /// Tests pass a [RoadSfx] with a fake backend.
  final RoadSfx? sfx;

  /// Where wrong-gate points are taken from. Default: [JournalState.instance].
  final PointsLedger? ledger;

  /// Which trip the player is on. Default: [YagaTrip.instance].
  final YagaTrip? trip;

  @override
  State<WizardRoadScreen> createState() => _WizardRoadScreenState();
}

class _BubbleReq {
  _BubbleReq(this.id, this.text, this.lineKey, this.done,
      {this.speaker, this.anchor});
  final int id;
  final String text;
  final String? lineKey;
  final Completer<void> done;
  final String? speaker;

  /// Null: the apprentice's own anchor from [StoryData].
  final SpeakerAnchor? anchor;
}

/// Names of the sounds in the `sounds` table of the config.
abstract class _Snd {
  static const String spellWrong = 'spell_wrong';
  static const String veilShimmer = 'veil_shimmer';
  static const String footsteps = 'footsteps';
  static const String academyChimes = 'academy_chimes';
  static const String windHowl = 'wind_howl';
  static const String creak = 'creak';
  static const String bam = 'bam';
}

/// Rim colour of the Wizard's bubble (dialogue rules: the Wizard is blue).
const Color _wizardBlue = Color(0xFF5B8CFF);

class _WizardRoadScreenState extends State<WizardRoadScreen>
    with TickerProviderStateMixin {
  static const Color _black = Color(0xFF000000);

  late final AnimationController _fadeIn;
  late final AnimationController _life; // balcony lantern and bats
  late final AnimationController _flash; // window flash, once
  late final AnimationController _mistIn; // puff on the balcony fades in
  late final AnimationController _puffOut; // then the puff melts away
  late final AnimationController _swirl; // veil and puff swirl, looping
  late final AnimationController _pull; // veil pulls the player in, 0 .. 1
  late final AnimationController _glow; // a gate or the door: light swells
  late final AnimationController _reveal; // castle appears, veil blows away

  WizardRoadConfig? _cfg;
  late final math.Random _random = widget.random ?? math.Random();
  RoadSfx? _sfx;
  bool _ownSfx = false;
  AudioState? _audio;
  AudioState? _fallbackAudio;

  WizardStage _stage = WizardStage.veil;
  bool _loadFailed = false;
  bool _alive = true;
  Size _screenSize = const Size(1, 1);

  // Tower.
  bool _towerReady = false; // the fade-in has finished
  TowerSpellChoice? _choice; // the four cards; null until they are shown
  TowerCard? _chosen; // the right card once tapped
  bool _flashOn = false;
  bool _puffOn = false; // the Wizard hides in a puff of mist on the balcony
  bool _wordsRight = false; // the right card was chosen
  int _printCount = 0; // footprints shown so far
  bool _towerOn = true; // the tower group is on screen
  bool _veilOn = true; // the veil hides the castle
  bool _revealing = false; // the castle shows, the veil blows away
  bool _starSpaceOn = false; // the star space and the gates are on screen
  bool _doorLit = false; // the door was tapped: its light swells
  bool _starSpaceEntered = false;

  // Star space.
  RoundLogic? _round;
  final GateStageController _gates = GateStageController();
  _BubbleReq? _holdHint; // "Hold until 100%!" near a gate
  bool _chimesOn = false; // the last sound started was the long chimes
  bool _labPreloaded = false;
  Future<void>? _labLoad; // lab picture and Wizard decoded
  bool _labReady = false;
  bool _waitingLab = false; // loading indicator while the lab decodes

  // Outcomes.
  bool _gateLit = false; // right gate: its light spreads over the screen
  Offset _glowOrigin = Offset.zero;
  Color _glowColor = _black;
  bool _blackFlash = false; // wrong gate: the screen flashes to black

  // Yaga outcome.
  final YagaKickController _kick = YagaKickController();
  KickTimeline? _timeline;
  bool _kickStarted = false; // the kick runs once

  // Bubbles.
  final List<_BubbleReq> _bubbles = [];
  int _bubbleId = 0;

  final Set<Timer> _timers = {};

  bool get _go => mounted && _alive;

  /// The star space and the gates stay up while the right gate's light
  /// swells, so the screen never goes black.
  bool get _starSpaceShown => _starSpaceOn;

  @override
  void initState() {
    super.initState();
    _fadeIn = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1000));
    _life = AnimationController(vsync: this, duration: const Duration(seconds: 9));
    _flash = AnimationController(vsync: this, duration: const Duration(seconds: 1));
    _mistIn = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _puffOut = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _swirl = AnimationController(vsync: this, duration: const Duration(seconds: 14));
    _pull = AnimationController(vsync: this, duration: const Duration(seconds: 1));
    _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _reveal = AnimationController(vsync: this, duration: const Duration(seconds: 1));
    PlaceStore.instance.save('/wizard', const {'startAtStarSpace': true});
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
    _fadeIn.dispose();
    _life.dispose();
    _flash.dispose();
    _mistIn.dispose();
    _puffOut.dispose();
    _swirl.dispose();
    _pull.dispose();
    _glow.dispose();
    _reveal.dispose();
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

  void _play(String name) {
    final sfx = _sfx;
    if (sfx == null) return;
    _chimesOn = name == _Snd.academyChimes;
    sfx.play(name).catchError((_) {});
  }

  String _text(String key) => WizardRoadTexts.resolve(key, config: _cfg);

  // ── Start ─────────────────────────────────────────────────────────────────

  Future<void> _begin() async {
    if (!_go) return;
    WizardRoadConfig? cfg = widget.config;
    if (cfg == null) {
      try {
        cfg = (await WizardRoadConfig.load()).config;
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
    _fadeIn.duration = Duration(milliseconds: cfg.tower.fadeInMs);
    _flash.duration = Duration(milliseconds: cfg.tower.window.flashMs);
    _swirl.duration =
        Duration(milliseconds: (cfg.tower.veil.swirlSec * 1000).round());
    _pull.duration = Duration(milliseconds: cfg.tower.pullMs);
    _reveal.duration = Duration(milliseconds: cfg.tower.revealMs);
    _glow.duration = Duration(milliseconds: cfg.open.glowMs);
    setState(() => _cfg = cfg);

    final fromRoute = ModalRoute.of(context)?.settings.arguments;
    final args = widget.args ??
        (fromRoute is WizardRoadArgs ? fromRoute : const WizardRoadArgs());
    _swirl.repeat();
    if (args.startAtYaga) {
      // Debug jump: the hut outcome without losing a gate.
      _starSpaceEntered = true;
      setState(() {
        _towerOn = false;
        _veilOn = false;
      });
      await _runYagaOutcome(cfg);
    } else if (args.startAtCastle) {
      // Debug jump: the castle is open, the Wizard asks, spell cards.
      _starSpaceEntered = true;
      _fadeIn.value = 1;
      setState(() {
        _veilOn = false;
        _stage = WizardStage.castle;
      });
      await _runCastle(cfg);
    } else if (args.startAtDoor ||
        (!args.forceGates &&
            VisitStore.instance.count(VisitStore.wizardRoadTrips) > 0)) {
      await _runDoorShortcut(cfg);
    } else if (args.startAtStarSpace) {
      // Skips the veil and the footprints (debug jump, glowing sign).
      _starSpaceEntered = true;
      _pull.value = 1;
      setState(() {
        _towerOn = false;
        _starSpaceOn = true;
        _stage = WizardStage.starSpace;
      });
      _startStarSpace(cfg);
    } else {
      await _runVeil(cfg);
    }
  }

  /// A later trip (author, 20 Nov): no stars and gates again, but the Wizard
  /// still meets the apprentice at the window with a "you again?" line (a
  /// different one each trip, in order) and asks for the spell once more.
  Future<void> _runDoorShortcut(WizardRoadConfig cfg) async {
    _starSpaceEntered = true;
    _fadeIn.value = 1;
    setState(() {
      _veilOn = false;
      _stage = WizardStage.castle;
    });
    _preloadLab();
    final trips = VisitStore.instance.count(VisitStore.wizardRoadTrips);
    await _runCastle(cfg, greetingKey: wizardRevisitGreetingKey(trips));
  }

  /// The Wizard's bubble anchor at the window of the tower.
  SpeakerAnchor _wizardAnchor(WizardRoadConfig cfg) {
    final p = _balconyOnScreen(cfg);
    final map = CoverMapper(_screenSize);
    return SpeakerAnchor(
      onImage: false,
      x: p.dx,
      y: p.dy,
      // The tail stops at the edge of his face instead of crossing it.
      faceW: cfg.tower.face.x * map.side / _screenSize.height,
      faceH: cfg.tower.face.y * map.side / _screenSize.height,
      side: cfg.tower.bubbleSide,
      color: _wizardBlue,
    );
  }

  // ── Veil and footprints ───────────────────────────────────────────────────

  /// The road fades in with the veil over the castle; the footprints follow.
  Future<void> _runVeil(WizardRoadConfig cfg) async {
    // Only the picture and the veil fade in; nothing else is shown.
    _fadeIn.forward(from: 0);
    await _wait(cfg.tower.fadeInMs);
    if (!_go) return;
    await _runFootprints(cfg);
  }

  /// The balcony as a fraction of the screen (same cover transform as the
  /// picture, so it stays on the same spot of the picture).
  Offset _balconyOnScreen(WizardRoadConfig cfg) {
    final size = _screenSize;
    final b = cfg.tower.balcony;
    final p = CoverMapper(size).toScreen(b.x, b.y);
    return Offset(p.dx / size.width, p.dy / size.height);
  }

  /// Glowing prints one by one toward the hidden castle; taps do nothing.
  Future<void> _runFootprints(WizardRoadConfig cfg) async {
    final fp = cfg.tower.footprints;
    final layout = sceneLayoutFor(_screenSize.width / _screenSize.height).name;
    final count = fp.pointsFor(layout).length;
    setState(() => _stage = WizardStage.footprints);
    _play(_Snd.footsteps);
    for (var k = 0; k < count; k++) {
      setState(() => _printCount = k + 1);
      if (k < count - 1) await _wait(fp.intervalMs);
      if (!_go) return;
    }
    unawaited(_sfx?.stopAll());
    await _pullIntoStarSpace(cfg);
  }

  /// After the last step the veil swirls and pulls the player into the star
  /// space. Runs once.
  Future<void> _pullIntoStarSpace(WizardRoadConfig cfg) async {
    if (_starSpaceEntered) return;
    _starSpaceEntered = true;
    _play(_Snd.veilShimmer);
    setState(() {
      _stage = WizardStage.starSpace;
      _starSpaceOn = true;
    });
    _pull.forward(from: 0);
    await _wait(cfg.tower.pullMs);
    if (!_go) return;
    setState(() => _towerOn = false);
    _startStarSpace(cfg);
  }

  // ── Castle: the Wizard asks, the four spell cards ─────────────────────────

  Future<void> _runCastle(WizardRoadConfig cfg,
      {String greetingKey = 'wizard_greeting'}) async {
    if (!_go) return;
    setState(() => _towerReady = true);
    _life.repeat();

    await _say(greetingKey, null,
        speaker: 'wizard', anchor: _wizardAnchor(cfg));
    if (!_go) return;
    unawaited(_sfx?.stopAll());
    await _wait(cfg.tower.cardsDelayMs);
    if (!_go) return;
    setState(() {
      _choice = TowerSpellChoice(random: _random);
      _chosen = null;
    });
  }

  /// Wrong spell cards already paid for on this trip.
  final Set<TowerCard> _wrongCards = <TowerCard>{};

  static const Map<TowerCard, String> _cardKeys = {
    TowerCard.right: 'spell_right',
    TowerCard.wrongHide: 'spell_wrong_1',
    TowerCard.wrongRain: 'spell_wrong_2',
    TowerCard.wrongClay: 'spell_wrong_3',
  };

  void _onCard(TowerCard card) {
    final choice = _choice;
    if (!_go || choice == null || _stage != WizardStage.castle) return;
    switch (choice.tap(card)) {
      case TowerTap.ignored:
        return;
      case TowerTap.wrongWobble:
        // The card wobbles (TowerCards runs it). A wrong spell costs one
        // point, once per card (author, 20 Nov).
        if (_wrongCards.add(card)) {
          (widget.ledger ?? JournalState.instance)
              .deduct(PointsRules.wrongChoice, reason: 'spell_wrong');
        }
        setState(() {});
        _play(_Snd.spellWrong);
      case TowerTap.right:
        // A right spell earns what a wrong one costs (27 Nov).
        (widget.ledger ?? JournalState.instance)
            .award(PointsRules.rightChoice, reason: 'spell_right');
        setState(() => _chosen = card);
        final cfg = _cfg;
        if (cfg != null) unawaited(_runRightWords(cfg));
    }
  }

  // ── Right words: pop, the Wizard hides, the door blinks ───────────────────

  Future<void> _runRightWords(WizardRoadConfig cfg) async {
    _play(_Snd.veilShimmer);
    setState(() {
      _flashOn = true;
      _wordsRight = true;
    });
    _flash.forward(from: 0);
    await _wait(cfg.tower.window.flashMs);
    if (!_go) return;
    // He tells the apprentice to come up, so the blinking door makes sense.
    setState(() {
      _flashOn = false;
      _choice = null;
    });
    await _say('wizard_come_up', null,
        speaker: 'wizard', anchor: _wizardAnchor(cfg));
    if (!_go) return;
    // The Wizard is part of the picture, so he hides in a puff of mist on
    // the balcony. The cards go and the door starts to blink.
    setState(() {
      _flashOn = false;
      _choice = null;
      _puffOn = true;
      _stage = WizardStage.door;
    });
    _mistIn.forward(from: 0);
    // The puff must not hang over the castle: once the empty balcony is in,
    // it melts away and only the blinking door is left to look at.
    _puffOut.value = 0;
    await _wait(1400);
    if (!_go) return;
    _puffOut.forward(from: 0);
  }

  /// The door was tapped: the gate's colour swells once more, then the lab.
  Future<void> _onDoorTap() async {
    final cfg = _cfg;
    if (!_go ||
        cfg == null ||
        !doorTappable(_stage, wordsRight: _wordsRight)) {
      return;
    }
    final door = cfg.tower.door;
    final at = CoverMapper(_screenSize).toScreen(door.x, door.y);
    setState(() {
      _stage = WizardStage.lab;
      _doorLit = true;
      _gateLit = true;
      _glowOrigin = at;
    });
    _play(_Snd.veilShimmer);
    _glow.forward(from: 0);
    _preloadLab();
    await _wait(cfg.open.glowMs);
    if (!_go) return;
    if (!_labReady) {
      // At most preloadMaxMs; then the lab opens with its own placeholders.
      setState(() => _waitingLab = true);
      await Future.any<void>(
          [_labLoad ?? Future<void>.value(), _wait(cfg.open.preloadMaxMs)]);
      if (!_go) return;
      setState(() => _waitingLab = false);
    }
    unawaited(_sfx?.stopAll());
    // The laboratory's exit result goes on to the crossroads (see ExitRelay).
    ExitRelay.handOver(Navigator.of(context)
        .pushReplacementNamed<Object?, Object?>(_wizardLabRoute));
  }

  // ── Star space ────────────────────────────────────────────────────────────

  /// Creates the Round rules and shows the gates. The chimes are a long
  /// recording, so they are cut after `chimesPlayMs` unless a newer sound
  /// has replaced them already.
  void _startStarSpace(WizardRoadConfig cfg) {
    if (!_go) return;
    setState(() {
      _round = RoundLogic(
        ledger: widget.ledger ?? JournalState.instance,
        holdTimeMs: cfg.hold.holdTimeMs,
        percentStep: cfg.hold.percentStep,
        gateMap: cfg.gateMap,
        hintAfterMisses: cfg.starSpace.hintAfterMisses,
        trip: widget.trip ?? YagaTrip.instance,
      );
    });
    _play(_Snd.academyChimes);
    unawaited(_wait(cfg.starSpace.chimesPlayMs).then((_) {
      if (_go && _chimesOn) {
        _chimesOn = false;
        unawaited(_sfx?.stopAll());
      }
    }));
  }

  void _onHoldStart(Gate gate) {
    final old = _holdHint;
    if (old != null) _bubbleClosed(old);
    _preloadLab();
  }

  /// Decodes the lab picture, the Wizard and the empty-balcony tower while
  /// the player holds gates.
  void _preloadLab() {
    final cfg = _cfg;
    if (_labPreloaded || cfg == null) return;
    _labPreloaded = true;
    _labLoad = Future.wait([
      for (final path in [
        cfg.lab.backdrop,
        cfg.lab.wizard.image,
        if (cfg.tower.backdropEmpty.isNotEmpty) cfg.tower.backdropEmpty,
      ])
        // A picture that fails to decode must not block the lab; the lab
        // shows its own placeholder for it.
        precacheImage(AssetImage(path), context).catchError((_) {}),
    ]).then((_) {
      _labReady = true;
    });
  }

  void _onEarlyRelease(Gate gate, Rect rect) {
    final cfg = _cfg;
    if (!_go || cfg == null || _stage != WizardStage.starSpace) return;
    final old = _holdHint;
    if (old != null) _bubbleClosed(old);
    final side = cfg.hold.hintBubbleSide;
    final size = _screenSize;
    // The tail points at the gate's edge on the side the bubble sits.
    final x = side == 'left'
        ? rect.left
        : side == 'right'
            ? rect.right
            : rect.center.dx;
    final y = side == 'above' ? rect.top : rect.center.dy;
    final req = _BubbleReq(
      ++_bubbleId,
      _text('hold_hint'),
      null,
      Completer<void>(),
      anchor: SpeakerAnchor(
        onImage: false,
        x: x / size.width,
        y: y / size.height,
        side: side,
        color: Color(cfg.hold.hintBubbleColor),
      ),
    );
    _holdHint = req;
    setState(() => _bubbles.add(req));
  }

  void _onTimeout() {
    if (!_go) return;
    final old = _holdHint;
    if (old != null) _bubbleClosed(old);
    _play(_Snd.windHowl);
  }

  // ── Gate outcomes ─────────────────────────────────────────────────────────

  /// Right gate at 100%: the gate opens wide and its light swells in the
  /// gate's own colour until it fills the screen (never white). Then the light
  /// fades, the full picture of the castle appears and the veil blows away.
  /// The star space and the gates stay up until the light covers them, so the
  /// screen never goes black. The candle has stopped and input is closed
  /// (GateStage does both).
  Future<void> _onRightGate(Gate gate) async {
    final cfg = _cfg;
    if (!_go || cfg == null || _stage != WizardStage.starSpace) return;
    final rect = _gates.gateRect(gate.index);
    // The gates were passed once: the next trip goes straight to the door.
    VisitStore.instance.bump(VisitStore.wizardRoadTrips);
    setState(() {
      _stage = WizardStage.castle;
      _gateLit = true;
      _glowOrigin = rect?.center ?? Offset(_screenSize.width / 2, _screenSize.height / 2);
      _glowColor = Color(cfg.starSpace.gates[gate.index].color);
      final old = _holdHint;
      if (old != null) _bubbleClosed(old);
    });
    _play(_Snd.veilShimmer);
    final open = cfg.open;
    unawaited(_gates.openWide(gate.index, open.openWideMs));
    _glow.forward(from: 0);
    _preloadLab();
    await _wait(open.glowMs);
    if (!_go) return;
    // The castle opens: picture and veil come in under the light.
    _pull.value = 0;
    setState(() {
      _towerOn = true;
      _veilOn = true;
      _revealing = true;
    });
    _fadeIn.value = 1;
    _reveal.forward(from: 0);
    _life.repeat();
    await _wait(cfg.tower.revealMs);
    if (!_go) return;
    setState(() {
      _veilOn = false;
      _revealing = false;
      _starSpaceOn = false;
      _gateLit = false;
    });
    await _runCastle(cfg);
  }

  /// Wrong gate at 100%: the point is already taken (RoundLogic). Crack, dark,
  /// black flash, then one of the two outcomes.
  Future<void> _onWrongGate(Gate gate) async {
    final cfg = _cfg;
    final round = _round;
    if (!_go || cfg == null || round == null) return;
    if (_stage != WizardStage.starSpace) return;
    setState(() {
      _stage = WizardStage.wrongRun;
      final old = _holdHint;
      if (old != null) _bubbleClosed(old);
    });
    _play(_Snd.spellWrong);
    final wrong = cfg.wrong;
    await _gates.crackAndDarken(gate.index, wrong.crackMs, wrong.darkMs);
    if (!_go) return;
    setState(() => _blackFlash = true);
    await _wait(wrong.blackFlashMs);
    if (!_go) return;
    // Fixed by the gate that was held (and the once-per-trip hut rule).
    switch (round.outcome ?? GateOutcome.crossroads) {
      case GateOutcome.crossroads:
        setState(() => _stage = WizardStage.leaving);
        Navigator.of(context).pop(WizardExit.wrongGate);
      case GateOutcome.yaga:
        await _runYagaOutcome(cfg);
    }
  }

  // ── Yaga outcome ──────────────────────────────────────────────────────────

  /// The hut fades in, Baba Yaga slides in and speaks, then she swings the
  /// spoon and the apprentice is knocked out. Taps do nothing here: the view
  /// takes none and the stage has no handler. Same order and timings with the
  /// sound off.
  Future<void> _runYagaOutcome(WizardRoadConfig cfg) async {
    if (_timeline != null) return;
    final kick = cfg.yagaKick;
    setState(() {
      _timeline = KickTimeline.make(_random, kick);
      _stage = WizardStage.yagaOutcome;
      _blackFlash = false; // the black clears while the hut fades in
    });
    // The view needs one frame before the controller can drive it.
    await WidgetsBinding.instance.endOfFrame;
    if (!_go) return;
    _play(_Snd.creak);
    await _kick.slideIn();
    if (!_go) return;

    final head = _kick.headFraction ?? const Offset(0.5, 0.4);
    await _say(
      'kick_baba',
      null,
      speaker: 'yaga',
      anchor: SpeakerAnchor(
        onImage: false,
        x: head.dx,
        y: head.dy,
        side: kick.baba.bubbleSide,
        color: Color(kick.baba.bubbleColor),
      ),
    );
    if (!_go || _kickStarted) return;
    _kickStarted = true;
    unawaited(_sfx?.stopAll()); // the cackle must not run into the hit
    await _kick.kick();
    if (!_go) return;
    VisitStore.instance.bump(VisitStore.yagaKicks);
    setState(() => _stage = WizardStage.leaving);
    Navigator.of(context).pop(WizardExit.yagaKick);
  }

  /// The last swing frame: the wooden BONK and the boing.
  void _onHit() {
    if (!_go) return;
    _play(_Snd.bam);
  }

  void _onWobbleEnd() {
    if (!_go) return;
    setState(() => _choice?.wobbleEnded());
  }

  // ── Bubbles ───────────────────────────────────────────────────────────────

  /// Shows one bubble and waits until it is done. Default: the apprentice.
  Future<void> _say(String textKey, String? lineKey,
      {String? speaker, SpeakerAnchor? anchor}) async {
    if (!_go) return;
    final done = Completer<void>();
    final req = _BubbleReq(++_bubbleId, _text(textKey), lineKey, done,
        speaker: speaker ?? 'player', anchor: anchor);
    setState(() => _bubbles.add(req));
    await done.future;
    if (_go) await _wait(150);
  }

  void _bubbleClosed(_BubbleReq req) {
    if (!mounted || !_bubbles.any((b) => b.id == req.id)) return;
    if (_holdHint?.id == req.id) _holdHint = null;
    setState(() => _bubbles.removeWhere((b) => b.id == req.id));
    if (!req.done.isCompleted) req.done.complete();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cfg = _cfg;
    return Scaffold(
      backgroundColor: _black,
      body: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        _screenSize = size;
        return Stack(fit: StackFit.expand, children: [
          const ColoredBox(color: _black),
          // The star space lies under the road: the veil pulls the player in
          // (road fades out) and the castle opens (road fades in).
          if (cfg != null && _starSpaceShown)
            AnimatedBuilder(
              animation: Listenable.merge([_pull, _reveal]),
              builder: (_, child) => Opacity(
                  opacity: _revealing
                      ? 1 - _reveal.value
                      : _pull.value.clamp(0.0, 1.0),
                  child: child),
              child: StarSpace(sky: cfg.starSpace.sky),
            ),
          if (cfg != null && _towerOn)
            AnimatedBuilder(
              animation: Listenable.merge([_pull, _reveal]),
              builder: (_, child) => Opacity(
                  opacity: _revealing
                      ? math.min(1.0, _reveal.value * 4)
                      : 1 - _pull.value,
                  child: child),
              child: _towerLayer(cfg, size),
            ),
          if (cfg != null && _choice != null && _stage == WizardStage.castle)
            _cardsLayer(cfg),
          if (cfg != null && _round != null && _starSpaceShown)
            GateStage(
              key: const Key('wizard_gate_stage'),
              config: cfg,
              round: _round!,
              controller: _gates,
              onHoldStart: _onHoldStart,
              onEarlyRelease: _onEarlyRelease,
              onTimeout: _onTimeout,
              onRightGate: _onRightGate,
              onWrongGate: _onWrongGate,
            ),
          if (cfg != null &&
              _timeline != null &&
              _stage == WizardStage.yagaOutcome)
            YagaKickView(
              key: const Key('wizard_yaga_kick'),
              config: cfg.yagaKick,
              timeline: _timeline!,
              bamText: _text('bonk'),
              controller: _kick,
              onHit: _onHit,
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
              // Bubbles keep off the gates, the hint block and the candle.
              avoid: _stage == WizardStage.starSpace
                  ? (_) => _gates.avoidRects
                  : null,
            ),
          // Right gate: its own coloured light fills the screen (never white).
          // Wrong gate: a black flash.
          if (cfg != null && _gateLit)
            AnimatedBuilder(
              animation: _reveal,
              builder: (_, child) => Opacity(
                  opacity: _doorLit ? 1.0 : 1 - _reveal.value, child: child),
              child: GateLightSwell(
                key: const Key('wizard_gate_light'),
                progress: _glow,
                origin: _glowOrigin,
                color: _glowColor,
                peak: cfg.open.glowPeak,
                softEdge: cfg.open.glowSoftEdge,
                sparkles: cfg.open.glowSparkles,
              ),
            ),
          RoadFlash(
            key: const Key('wizard_black_flash'),
            opacity: _blackFlash ? 1 : 0,
            duration: Duration(milliseconds: cfg?.wrong.blackFlashMs ?? 300),
          ),
          if (cfg == null || _loadFailed)
            const ColoredBox(
              key: Key('wizard_loading'),
              color: _black,
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF8FD6C8)),
              ),
            )
          else if (_waitingLab)
            // Only a spinner over the coloured light: no black sheet.
            const Center(
              key: Key('wizard_loading'),
              child: CircularProgressIndicator(color: Color(0xFF8FD6C8)),
            ),
          // Last, so nothing covers the controls.
          const TopBar(bookButton: BookButton()),
        ]);
      }),
    );
  }

  /// The road to the castle. The veil hides the castle until the right gate;
  /// the balcony life and the door come with the open castle.
  Widget _towerLayer(WizardRoadConfig cfg, Size size) {
    final map = CoverMapper(size);
    final balcony = map.toScreen(cfg.tower.balcony.x, cfg.tower.balcony.y);
    final layout = sceneLayoutFor(size.width / size.height).name;
    final points = cfg.tower.footprints.pointsFor(layout);
    final shown = math.min(_printCount, points.length);
    final veil = cfg.tower.veil;
    final vc = map.toScreen(veil.anchor.x, veil.anchor.y);
    final vw = veil.width * map.side;
    final vh = veil.height * map.side;
    return Stack(
      key: const Key('wizard_tower'),
      fit: StackFit.expand,
      children: [
        FadeTransition(
          opacity: _fadeIn,
          child: Image.asset(
            cfg.tower.backdrop,
            key: const Key('wizard_tower_background'),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            errorBuilder: (_, __, ___) => PlaceholderWidget(
                label: cfg.tower.backdrop.split('/').last,
                color: const Color(0xFF1B2140)),
          ),
        ),
        // The Wizard hides: under the puff the same tower with an empty
        // balcony fades in, so when the mist thins he is really gone.
        if (_puffOn && cfg.tower.backdropEmpty.isNotEmpty)
          FadeTransition(
            opacity: _mistIn,
            child: Image.asset(
              cfg.tower.backdropEmpty,
              key: const Key('wizard_tower_background_empty'),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        // The veil is drawn right over the picture, before everything else,
        // so nothing of the tower shows through.
        if (_veilOn)
          FadeTransition(
            opacity: _fadeIn,
            child: Stack(children: [
              Positioned(
                left: vc.dx - vw / 2,
                top: vc.dy - vh / 2,
                width: vw,
                height: vh,
                child: CastleVeil(
                  key: const Key('wizard_veil'),
                  spin: _swirl,
                  pull: _pull,
                  blow: _revealing ? _reveal : kAlwaysDismissedAnimation,
                  sparkles: veil.sparkles,
                ),
              ),
            ]),
          ),
        if (_towerReady)
          IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _life,
                builder: (_, __) => BalconyBats(
                  cfg: cfg.tower.bats,
                  t: _life.value,
                  balcony: balcony,
                  unit: map.side,
                ),
              ),
            ),
          ),
        if (_flashOn) _centred(map, cfg.tower.window.anchor, cfg.tower.window.size,
            (d) => WindowFlash(progress: _flash, diameter: d)),
        if (_puffOn) _centred(map, cfg.tower.window.anchor, cfg.tower.window.size,
            (d) => _puff(d)),
        if (shown > 0)
          IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                key: const Key('wizard_footprints'),
                size: Size.infinite,
                painter: GlowPrintsPainter(prints: [
                  for (var i = 0; i < shown; i++)
                    GlowPrint(
                      // Picture fractions -> screen fractions.
                      at: Offset(
                          map.toScreen(points[i].x, points[i].y).dx / size.width,
                          map.toScreen(points[i].x, points[i].y).dy / size.height),
                      heightFraction: cfg.tower.footprints.heightFraction,
                      rotation: i.isEven ? -0.12 : 0.12,
                    ),
                ]),
              ),
            ),
          ),
        // Tappable only after the right words (the stage says so).
        if (doorTappable(_stage, wordsRight: _wordsRight))
          BlinkingDoor(
            x: cfg.tower.door.x,
            y: cfg.tower.door.y,
            size: cfg.tower.door.size,
            pulseSec: cfg.tower.door.pulseSec,
            hintAfterMs: 2500,
            onTap: _onDoorTap,
          ),
      ],
    );
  }

  /// Puts a square widget of side `size * map.side` on a picture point.
  Widget _centred(CoverMapper map, Pt anchor, double size,
      Widget Function(double diameter) build) {
    final d = size * map.side;
    final c = map.toScreen(anchor.x, anchor.y);
    return Positioned(
        left: c.dx - d / 2, top: c.dy - d / 2, width: d, height: d, child: build(d));
  }

  /// The puff of mist the Wizard hides in.
  Widget _puff(double d) {
    return AnimatedBuilder(
      key: const Key('wizard_puff'),
      animation: Listenable.merge([_mistIn, _puffOut]),
      builder: (_, __) => GlowMist(
          progress: _swirl,
          diameter: d,
          opacity: _mistIn.value * (1 - _puffOut.value)),
    );
  }

  /// The four spell cards, below the top bar.
  Widget _cardsLayer(WizardRoadConfig cfg) {
    final tower = cfg.tower;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: TopBar.barHeight),
        child: Center(
          child: TowerCards(
            key: const Key('wizard_tower_cards'),
            choice: _choice!,
            texts: {for (final e in _cardKeys.entries) e.key: _text(e.value)},
            wobbleMs: tower.wobbleMs,
            wobblePx: tower.wobblePx,
            chosen: _chosen,
            onTap: _onCard,
            onWobbleEnd: _onWobbleEnd,
          ),
        ),
      ),
    );
  }
}
