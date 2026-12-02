import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../../data/finale_config.dart';
import '../../data/guest_layout.dart';
import '../../data/scene_data.dart';
import '../../game/artifacts_state.dart';
import '../../game/finale/brew_game.dart';
import '../../game/finale/warmth_game.dart';
import '../cover_frames.dart';
import '../tr_text.dart';
import '../play/pulse_glow.dart';
import 'brew_bench.dart';
import 'brew_effects.dart';
import 'cauldron.dart';
import 'stir_pad.dart';

/// Where the brew objects stand on a screen of [size].
class BrewRects {
  const BrewRects(this.cauldron, this.gauge);
  final Rect cauldron, gauge;

  /// The gauge is this much narrower than it is tall.
  static const double gaugeAspect = 0.22;

  static BrewRects of(Size size, BrewConfig cfg) {
    final layout = cfg.layouts[sceneLayoutFor(size.width / size.height)]!;
    final mapper = CoverMapper(size);
    Rect box(BrewSpot s, double aspect) {
      final p = mapper.toScreen(s.x, s.y);
      final h = s.size * mapper.side;
      final w = h * aspect;
      return Rect.fromLTWH(p.dx - w / 2, p.dy - h, w, h);
    }

    return BrewRects(box(layout.cauldron, 1.0), box(layout.gauge, gaugeAspect));
  }
}

/// The brew at the crossroads: the cauldron on its tripod, the Dragon's
/// flame and the warmth gauge, the satchel strip, the stir pad and the
/// finishing effect. It only draws and reports; the rules live in
/// [WarmthGame] and [BrewGame], and the story lines in the screen.
class BrewLayer extends StatefulWidget {
  const BrewLayer({
    super.key,
    required this.cfg,
    required this.warm,
    required this.brew,
    required this.satchel,
    required this.dragonRect,
    required this.snout,
    this.showCauldron = true,
    this.showGauge = false,
    this.showStrip = false,
    this.showWater = false,
    this.onWaterDone,
    this.onRefuse,
    this.onPouchItem,
    this.onMiss,
    this.onWarmDone,
    this.onMixed,
    this.pulseClock,
  });

  final BrewConfig cfg;
  final WarmthGame warm;
  final BrewGame brew;
  final ArtifactsState satchel;

  /// The Dragon's rectangle and snout, as fractions of the backdrop
  /// (`characters.dragon` and `snouts.dragon` in `crossroads.json`).
  final List<double> dragonRect;
  final Offset snout;

  final bool showCauldron, showGauge, showStrip;

  /// The Water Spirit's bottle waits by the cauldron (before the warmth).
  final bool showWater;
  final VoidCallback? onWaterDone;

  /// A crystal from the Wizard's pouch was brought to the cauldron.
  final VoidCallback? onRefuse;

  /// One of the Wizard's things went into the cauldron.
  final void Function(String id)? onPouchItem;

  /// The pot or the bottle was let go away from the cauldron.
  final VoidCallback? onMiss;

  /// The warmth step has just ended.
  final VoidCallback? onWarmDone;

  /// The Magician's part was accepted: the elixir is ready.
  final VoidCallback? onMixed;

  /// The shared clock of the screen's glows (see `makePulseClock`). Without
  /// it nothing pulses.
  final Animation<double>? pulseClock;

  static const Key cauldronKey = Key('brew_cauldron');
  static const Key gaugeKey = Key('brew_gauge');
  static const Key patternKey = Key('brew_rhythm_pattern');
  /// Where the rhythm row ("Watch the Dragon" and the beats) stands, so the
  /// bubbles keep off it (2 Dec: a bubble hid the pattern to repeat).
  static Rect patternArea(Size size, Rect dragon) {
    final unit = size.shortestSide * 0.06;
    final w = size.width * 0.6;
    final left = (dragon.center.dx - w / 2)
        .clamp(8.0, math.max(8.0, size.width - w - 8))
        .toDouble();
    final top = math.max(8.0, dragon.top - unit * 3.4);
    return Rect.fromLTWH(left, top, w, unit * 3.2);
  }

  static const Key rhythmCueKey = Key('brew_rhythm_cue');
  static const Key dragonKey = Key('brew_dragon_press');
  static const Key flameKey = Key('brew_flame');

  @override
  State<BrewLayer> createState() => _BrewLayerState();
}

class _BrewLayerState extends State<BrewLayer> with TickerProviderStateMixin {
  late final AnimationController _clock; // fire and flame flicker
  late final AnimationController _fill; // the water turns emerald, 1 s
  late final AnimationController _steam;
  late final AnimationController _finish; // glow 2 s, sparks 1.5 s
  late final AnimationController _ladle; // one turn per stir, 0.4 s
  // The Dragon's rhythm (25 Nov): the demo, the player's presses.
  bool _flame = false; // fire from the snout (the demo or a press)
  DateTime? _downAt;
  bool _demoRunning = false;
  int _demoLit = -1; // the beat the demo is showing
  int _demoGen = 0;
  int _seenRound = 0;
  bool _warmReported = false;
  bool _mixedReported = false;
  int _ladleBase = 0;
  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat();
    _fill = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1000));
    _steam = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: widget.cfg.gauge.steamMs));
    _finish = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2000));
    _ladle = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    _warmReported = widget.warm.done;
    _mixedReported = widget.brew.stage == BrewStage.done;
    _seenRound = widget.warm.round;
    _ladleBase = widget.brew.stirs;
    if (widget.brew.baseAdded) _fill.value = 1;
    widget.warm.addListener(_warmChanged);
    widget.brew.addListener(_brewChanged);
    widget.satchel.addListener(_rebuild);
    _syncDemo();
  }

  @override
  void didUpdateWidget(BrewLayer old) {
    super.didUpdateWidget(old);
    _syncDemo();
  }

  @override
  void dispose() {
    widget.warm.removeListener(_warmChanged);
    widget.brew.removeListener(_brewChanged);
    widget.satchel.removeListener(_rebuild);
    _demoGen++;
    for (final c in [_clock, _fill, _steam, _finish, _ladle]) {
      c.dispose();
    }
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  bool get _warming =>
      widget.showCauldron && widget.showGauge && !widget.warm.done;

  /// Starts the Dragon's demo when it is his turn and none is running.
  void _syncDemo() {
    if (!_warming) {
      _demoGen++;
      _demoRunning = false;
      _flame = false;
      _demoLit = -1;
      return;
    }
    if (widget.warm.phase == RhythmPhase.demo && !_demoRunning) {
      _runDemo();
    }
  }

  Future<void> _sleep(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  /// The Dragon breathes the pattern: a short puff for a dot, a long flame
  /// for a dash; each symbol lights while it is shown. The last round waits
  /// a little longer (the Dragon names it first).
  Future<void> _runDemo() async {
    final warm = widget.warm;
    final r = warm.rhythm;
    final gen = ++_demoGen;
    _demoRunning = true;
    bool alive() => mounted && gen == _demoGen && _warming;
    final last = warm.round == warm.rounds - 1;
    await _sleep(warm.mistakes > 0 || last ? 1800 : 900);
    final beats = warm.current;
    for (var i = 0; i < beats.length; i++) {
      if (!alive()) return;
      setState(() {
        _demoLit = i;
        _flame = true;
      });
      await _sleep(beats[i] == Beat.dot ? r.dotMs : r.dashMs);
      if (!alive()) return;
      setState(() => _flame = false);
      await _sleep(r.gapMs);
    }
    if (!alive()) return;
    setState(() {
      _demoLit = -1;
      _demoRunning = false;
    });
    warm.demoDone();
  }

  void _pressDown() {
    if (widget.warm.phase != RhythmPhase.input) return;
    setState(() {
      _downAt = DateTime.now();
      _flame = true;
    });
  }

  void _pressUp() {
    final at = _downAt;
    if (at == null) return;
    _downAt = null;
    setState(() => _flame = false);
    final ms = DateTime.now().difference(at).inMilliseconds;
    widget.warm.press(ms);
  }

  void _warmChanged() {
    final warm = widget.warm;
    if (warm.round != _seenRound) {
      // A round is done: the water warms (a puff of steam).
      _seenRound = warm.round;
      _steam.forward(from: 0);
    }
    if (warm.done && !_warmReported) {
      _warmReported = true;
      widget.onWarmDone?.call();
    }
    if (mounted) setState(() {});
    _syncDemo();
  }

  void _brewChanged() {
    final brew = widget.brew;
    if (brew.baseAdded && _fill.value < 1 && !_fill.isAnimating) {
      _fill.forward();
    }
    if (brew.stage == BrewStage.done && !_mixedReported) {
      _mixedReported = true;
      // The bells would ring here; no bell sound exists yet, so the effect
      // is silent.
      _finish.forward(from: 0);
      widget.onMixed?.call();
    }
    _rebuild();
  }

  void _onStir() {
    widget.brew.addStir();
    _ladleBase++;
    _ladle.forward(from: 0);
  }

  /// The dots and dashes of the round over the Dragon's head. During the
  /// demo the shown symbol glows; on the player's turn the repeated ones are
  /// gold and the rest wait in silver. Sizes are fractions of the screen.
  Widget _patternRow(Size size, Rect dragon) {
    final warm = widget.warm;
    final beats = warm.current;
    final unit = size.shortestSide * 0.06;
    final input = warm.phase == RhythmPhase.input;
    const gold = Color(0xFFFFD36B);
    const silver = Color(0xB3E6E6F0);
    final w = size.width * 0.6;
    // Centred over the Dragon, but never off the screen.
    final left = (dragon.center.dx - w / 2)
        .clamp(8.0, math.max(8.0, size.width - w - 8))
        .toDouble();
    return Positioned(
      left: left,
      width: w,
      top: math.max(8.0, dragon.top - unit * 3.4),
      child: IgnorePointer(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // "Watch" while he shows it, "Your turn!" when the player taps.
            Text(
              widget.cfg.text(input ? 'rhythm_your_turn' : 'rhythm_watch'),
              key: BrewLayer.rhythmCueKey,
              style: TextStyle(
                fontSize: unit * 0.9,
                fontWeight: FontWeight.w700,
                color: input ? gold : silver,
                shadows: const [Shadow(blurRadius: 6, color: Colors.black)],
              ),
            ),
            SizedBox(height: unit * 0.4),
            Row(
              key: BrewLayer.patternKey,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < beats.length; i++)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: unit * 0.22),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: beats[i] == Beat.dot ? unit * 0.7 : unit * 1.8,
                      height: unit * 0.7,
                      decoration: BoxDecoration(
                        color: (input ? i < warm.pos : i == _demoLit)
                            ? gold
                            : silver,
                        borderRadius: BorderRadius.circular(unit),
                        boxShadow: [
                          if (input ? i < warm.pos : i == _demoLit)
                            BoxShadow(color: gold, blurRadius: unit * 0.6),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ]),
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      final cfg = widget.cfg;
      final rects = BrewRects.of(size, cfg);
      final mapper = CoverMapper(size);
      final dragon = GuestGeometry.onBackdrop(size, widget.dragonRect);
      final snout = mapper.toScreen(widget.snout.dx, widget.snout.dy);
      final mouth =
          rects.cauldron.topCenter + Offset(0, rects.cauldron.height * 0.28);
      final brew = widget.brew;
      final padSide = math.max(120.0, rects.cauldron.width * 1.4);

      return Stack(
        clipBehavior: Clip.none,
        children: [
          ..._pulses(size, rects, dragon),
          // The cauldron fades in.
          Positioned.fromRect(
            rect: rects.cauldron,
            child: IgnorePointer(
              child: AnimatedOpacity(
                key: BrewLayer.cauldronKey,
                opacity: widget.showCauldron ? 1 : 0,
                duration: const Duration(milliseconds: 400),
                child: AnimatedBuilder(
                  animation: Listenable.merge([_fill, _finish, _ladle, brew]),
                  builder: (_, __) {
                    final f = _finish.value;
                    // A glow that swells and fades over the 2 s.
                    final glow = f <= 0 || f >= 1 ? 0.0 : math.sin(f * math.pi);
                    return CauldronArt(
                      size: rects.cauldron.width,
                      liquid: cfg.liquid,
                      fill: _fill.value,
                      glow: glow,
                      ladleTurns: brew.baseAdded && brew.stage != BrewStage.done
                          ? _ladleBase + _ladle.value
                          : null,
                      flicker: _clock,
                    );
                  },
                ),
              ),
            ),
          ),
          // The pattern above the Dragon: lit while shown or once repeated.
          if (_warming) _patternRow(size, dragon),
          // Tap the rhythm on the Dragon.
          if (_warming)
            Positioned.fromRect(
              rect: dragon,
              child: Listener(
                key: BrewLayer.dragonKey,
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => _pressDown(),
                onPointerUp: (_) => _pressUp(),
                onPointerCancel: (_) {
                  _downAt = null;
                  setState(() => _flame = false);
                },
                child: const SizedBox.expand(),
              ),
            ),
          if (_warming && _flame)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  key: BrewLayer.flameKey,
                  painter:
                      DragonFlamePainter(from: snout, to: mouth, clock: _clock),
                ),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: SteamPainter(
                  origin: rects.cauldron.center,
                  radius: rects.cauldron.width * 0.14,
                  progress: _steam,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: SparksPainter(
                  origin: rects.cauldron.center,
                  radius: rects.cauldron.width * 0.5,
                  progress: CurvedAnimation(
                      parent: _finish, curve: const Interval(0, 0.75)),
                ),
              ),
            ),
          ),
          // The stir pad, while stirs are needed.
          if (widget.showCauldron && brew.stage == BrewStage.stirring)
            Positioned(
              left: rects.cauldron.center.dx - padSide / 2,
              top: rects.cauldron.center.dy - padSide / 2,
              child: StirPad(
                diameter: padSide,
                minDegrees: cfg.minStirDegrees,
                onStir: _onStir,
                clock: _clock,
              ),
            ),
          // The bench by the cauldron (25 Nov): the bottle, the pot, the pouch.
          if (widget.showCauldron && _benchMode != BenchMode.none)
            Positioned.fill(
              child: BrewBench(
                key: const ValueKey<String>('brew_bench'),
                mode: _benchMode,
                brew: brew,
                cauldron: rects.cauldron,
                onWaterDone: widget.onWaterDone,
                onRefuse: widget.onRefuse,
                onPouchItem: widget.onPouchItem,
                onMiss: widget.onMiss,
              ),
            ),
        ],
      );
    });
  }

  /// A soft glow on every thing that can be used in the current step: the
  /// Dragon while the water warms, the card that is next, the cauldron while
  /// a card is picked or while stirring.
  List<Widget> _pulses(Size size, BrewRects rects, Rect dragon) {
    final clock = widget.pulseClock;
    if (clock == null || !widget.showCauldron) return const [];
    final brew = widget.brew;
    Widget glow(Rect r, Key key) => Positioned.fromRect(
          rect: r,
          child: PulseGlow(key: key, clock: clock, active: true, size: r.size),
        );
    final out = <Widget>[];
    if (_warming) {
      out.add(glow(dragon, const Key('brew_pulse_dragon')));
    } else if (brew.stage == BrewStage.stirring) {
      out.add(glow(rects.cauldron, const Key('brew_pulse_cauldron')));
    }
    return out;
  }

  /// What the bench offers now.
  BenchMode get _benchMode {
    if (widget.showWater) return BenchMode.water;
    if (!widget.showStrip) return BenchMode.none;
    switch (widget.brew.stage) {
      case BrewStage.needBase:
        return BenchMode.herbs;
      case BrewStage.needPart:
        return BenchMode.pouch;
      case BrewStage.stirring:
      case BrewStage.done:
        return BenchMode.none;
    }
  }
}
