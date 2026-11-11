// The story is a chain of awaits; every one is followed by a `_go` check
// (mounted and not disposed) before `context` or `setState` is used again.
// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/story_data.dart';
import '../data/wizard_road_config.dart';
import '../data/wizard_road_texts.dart';
import '../game/audio_state.dart';
import '../game/road_sfx.dart';
import '../game/rope_round.dart' show PointsLedger;
import '../game/tower_spell_choice.dart';
import '../game/voice_service.dart';
import '../widgets/book_button.dart';
import '../widgets/cover_frames.dart';
import '../widgets/placeholder_asset.dart';
import '../widgets/story_bubble.dart';
import '../widgets/top_bar.dart';
import '../widgets/tower_cards.dart';
import '../widgets/wizard_view.dart' show BalconyLifePainter;

/// Stages of the Wizard's road, in the order a normal visit goes through them.
enum WizardStage {
  tower,
  footprints,
  starSpace,
  opening,
  wrongRun,
  yagaOutcome,
  leaving,
}

/// Passed in `RouteSettings.arguments`. Default: start at the tower.
class WizardRoadArgs {
  const WizardRoadArgs({this.startAtStarSpace = false});

  /// Skip the tower and the footprints and start in the star space.
  final bool startAtStarSpace;
}

/// The Wizard's road: a small stage machine (see the design document).
///
/// This file holds the loading state and the tower stage. Later stages plug
/// into the same stack: footprints, star space, gate outcomes.
class WizardRoadScreen extends StatefulWidget {
  const WizardRoadScreen({
    super.key,
    this.args,
    @visibleForTesting this.config,
    @visibleForTesting this.random,
    @visibleForTesting this.sfx,
    @visibleForTesting this.ledger,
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
}

/// Rim colour of the Wizard's bubble (dialogue rules: the Wizard is blue).
const Color _wizardBlue = Color(0xFF5B8CFF);

class _WizardRoadScreenState extends State<WizardRoadScreen>
    with TickerProviderStateMixin {
  static const Color _black = Color(0xFF000000);

  late final AnimationController _fadeIn;
  late final AnimationController _life; // balcony lantern and bats

  WizardRoadConfig? _cfg;
  late final math.Random _random = widget.random ?? math.Random();
  RoadSfx? _sfx;
  bool _ownSfx = false;
  AudioState? _audio;
  AudioState? _fallbackAudio;

  final WizardStage _stage = WizardStage.tower;
  bool _loadFailed = false;
  bool _alive = true;
  Size _screenSize = const Size(1, 1);

  // Tower.
  bool _towerReady = false; // the fade-in has finished
  TowerSpellChoice? _choice; // the four cards; null until they are shown
  TowerCard? _chosen; // the right card once tapped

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
    _life = AnimationController(vsync: this, duration: const Duration(seconds: 9));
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
    super.dispose();
  }

  // ── Small helpers ─────────────────────────────────────────────────────────

  /// A wait that dispose can cancel. Keeps the same pacing with sound off.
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

  void _play(String name) {
    final sfx = _sfx;
    if (sfx == null) return;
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
    setState(() => _cfg = cfg);
    await _runTower(cfg);
  }

  // ── Tower ─────────────────────────────────────────────────────────────────

  Future<void> _runTower(WizardRoadConfig cfg) async {
    // Only the picture fades in; nothing else is shown until it is done.
    _fadeIn.forward(from: 0);
    await _wait(cfg.tower.fadeInMs);
    if (!_go) return;
    setState(() => _towerReady = true);
    _life.repeat();

    final p = _balconyOnScreen(cfg);
    await _say(
      'wizard_greeting',
      null,
      speaker: 'wizard',
      anchor: SpeakerAnchor(
        onImage: false,
        x: p.dx,
        y: p.dy,
        side: cfg.tower.bubbleSide,
        color: _wizardBlue,
      ),
    );
    if (!_go) return;
    unawaited(_sfx?.stopAll());
    await _wait(cfg.tower.cardsDelayMs);
    if (!_go) return;
    setState(() {
      _choice = TowerSpellChoice(random: _random);
      _chosen = null;
    });
  }

  /// The balcony as a fraction of the screen (same cover transform as the
  /// picture, so it stays on the same spot of the picture).
  Offset _balconyOnScreen(WizardRoadConfig cfg) {
    final size = _screenSize;
    final b = cfg.tower.balcony;
    final p = CoverMapper(size).toScreen(b.x, b.y);
    return Offset(p.dx / size.width, p.dy / size.height);
  }

  static const Map<TowerCard, String> _cardKeys = {
    TowerCard.right: 'spell_right',
    TowerCard.wrongHide: 'spell_wrong_1',
    TowerCard.wrongRain: 'spell_wrong_2',
    TowerCard.wrongClay: 'spell_wrong_3',
  };

  void _onCard(TowerCard card) {
    final choice = _choice;
    if (!_go || choice == null || _stage != WizardStage.tower) return;
    switch (choice.tap(card)) {
      case TowerTap.ignored:
        return;
      case TowerTap.wrongWobble:
        // The card wobbles (TowerCards runs it); points never change.
        setState(() {});
        _play(_Snd.spellWrong);
      case TowerTap.right:
        setState(() => _chosen = card);
    }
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
          if (cfg != null && _stage == WizardStage.tower)
            _towerLayer(cfg, size),
          if (cfg != null && _choice != null && _stage == WizardStage.tower)
            _cardsLayer(cfg),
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
            ),
          if (cfg == null || _loadFailed)
            const ColoredBox(
              key: Key('wizard_loading'),
              color: _black,
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFF8FD6C8)),
              ),
            ),
          // Last, so nothing covers the controls.
          const TopBar(bookButton: BookButton()),
        ]);
      }),
    );
  }

  /// The tower picture with the balcony life (no lightning, no anger).
  Widget _towerLayer(WizardRoadConfig cfg, Size size) {
    final map = CoverMapper(size);
    final balcony = map.toScreen(cfg.tower.balcony.x, cfg.tower.balcony.y);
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
        if (_towerReady)
          IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _life,
                builder: (_, __) => CustomPaint(
                  size: Size.infinite,
                  painter: BalconyLifePainter(
                      t: _life.value, balcony: balcony, unit: map.side),
                ),
              ),
            ),
          ),
      ],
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
