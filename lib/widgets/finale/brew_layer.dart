import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/scheduler.dart';

import '../../game/pause_controller.dart';
import '../../data/finale_config.dart';
import '../../data/guest_layout.dart';
import '../../data/scene_data.dart';
import '../../game/artifacts_state.dart';
import '../../game/finale/brew_game.dart';
import '../../game/finale/warmth_game.dart';
import '../../game/tap_carry.dart';
import '../cover_frames.dart';
import '../play/pulse_glow.dart';
import 'brew_effects.dart';
import 'cauldron.dart';
import 'satchel_strip.dart';
import 'stir_pad.dart';
import 'warmth_gauge.dart';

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

  /// The warmth step has just ended.
  final VoidCallback? onWarmDone;

  /// The Magician's part was accepted: the elixir is ready.
  final VoidCallback? onMixed;

  /// The shared clock of the screen's glows (see `makePulseClock`). Without
  /// it nothing pulses.
  final Animation<double>? pulseClock;

  /// The cards on the strip, in order: the herbal base (until it is in the
  /// cauldron), then the Magician's part.
  static List<ArtifactItem> stripCards(
          ArtifactsState satchel, BrewGame brew) =>
      [
        for (final id in const [BrewGame.baseId, BrewGame.partId])
          for (final i in satchel.carried)
            if (i.id == id && !(id == BrewGame.baseId && brew.baseAdded)) i,
      ];

  /// Where each strip card rests, by item id (empty while the strip is not
  /// shown).
  static Map<String, Rect> cardRects(Size size, BrewConfig cfg,
      ArtifactsState satchel, BrewGame brew, EdgeInsets safe) {
    final layout = cfg.layouts[sceneLayoutFor(size.width / size.height)]!;
    final cards = stripCards(satchel, brew);
    final homes = stripHomes(size, layout.stripSide, cards.length, safe: safe);
    return {
      for (var i = 0; i < cards.length; i++)
        cards[i].id: homes[i] &
            const Size(SatchelCard.width, SatchelCard.height),
    };
  }

  static const Key cauldronKey = Key('brew_cauldron');
  static const Key gaugeKey = Key('brew_gauge');
  static const Key dragonKey = Key('brew_dragon_press');
  static const Key flameKey = Key('brew_flame');
  static const Key stripKey = Key('brew_strip');
  static const Key cauldronTapKey = Key('brew_cauldron_tap');
  static Key cardKey(String id) => Key('brew_card_$id');

  @override
  State<BrewLayer> createState() => _BrewLayerState();
}

class _Drag {
  _Drag(this.id, this.pos, this.home) : start = pos;
  final String id;
  final Offset start;
  Offset pos;
  final Offset home;
  bool returning = false;
}

class _BrewLayerState extends State<BrewLayer> with TickerProviderStateMixin {
  late final AnimationController _clock; // fire and flame flicker
  late final AnimationController _fill; // the water turns emerald, 1 s
  late final AnimationController _steam;
  late final AnimationController _finish; // glow 2 s, sparks 1.5 s
  late final AnimationController _ladle; // one turn per stir, 0.4 s
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  bool _held = false;
  bool _warmReported = false;
  bool _mixedReported = false;
  int _seenRed = 0;
  int _ladleBase = 0;
  _Drag? _drag;
  Timer? _returnTimer;

  // Tap fallback: tap a card, then tap the cauldron. Both paths end in
  // [_resolveDrop], so a tap gives the same result as a drag.
  static const String _cauldronTarget = 'cauldron';
  static const double _tapSlop = 10;
  late final TapCarry<String, String> _carry = TapCarry<String, String>(
    _resolveDrop,
    targetsFor: (_) => const [_cauldronTarget],
  );
  Offset _dropPos = Offset.zero;
  Rect _cauldronRect = Rect.zero;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat();
    _fill = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1000));
    _steam = AnimationController(
        vsync: this, duration: Duration(milliseconds: widget.cfg.gauge.steamMs));
    _finish = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2000));
    _ladle = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    _ticker = createTicker(_onTick);
    _warmReported = widget.warm.done;
    _mixedReported = widget.brew.stage == BrewStage.done;
    _seenRed = widget.warm.redEntries;
    _ladleBase = widget.brew.stirs;
    if (widget.brew.baseAdded) _fill.value = 1;
    widget.warm.addListener(_warmChanged);
    widget.brew.addListener(_brewChanged);
    widget.satchel.addListener(_rebuild);
    _syncTicker();
  }

  @override
  void didUpdateWidget(BrewLayer old) {
    super.didUpdateWidget(old);
    _syncTicker();
  }

  @override
  void dispose() {
    widget.warm.removeListener(_warmChanged);
    widget.brew.removeListener(_brewChanged);
    widget.satchel.removeListener(_rebuild);
    _returnTimer?.cancel();
    _ticker.dispose();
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

  void _syncTicker() {
    if (_warming && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!_warming) {
      if (_ticker.isActive) _ticker.stop();
      if (_held) _held = false;
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final warm = widget.warm;
    warm.tick(dt, held: _held);
    if (warm.done && !_warmReported) {
      _warmReported = true;
      _ticker.stop();
      setState(() => _held = false);
      widget.onWarmDone?.call();
    }
  }

  void _warmChanged() {
    final warm = widget.warm;
    if (warm.redEntries != _seenRed) {
      _seenRed = warm.redEntries;
      _steam.forward(from: 0).whenComplete(warm.endBurst);
    }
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

  // ── The satchel strip: dragging a card ────────────────────────────────────

  Offset _local(Offset global) {
    final box = context.findRenderObject();
    return box is RenderBox ? box.globalToLocal(global) : global;
  }

  void _down(String id, Offset home, PointerDownEvent e) {
    if (_drag != null) return;
    setState(() => _drag = _Drag(id, _local(e.position), home));
  }

  void _move(PointerMoveEvent e) {
    final d = _drag;
    if (d == null || d.returning) return;
    setState(() => d.pos = _local(e.position));
  }

  /// The drop rules, shared by a drag and a tap. [_dropPos] is where the card
  /// was released (or the cauldron was tapped).
  bool _resolveDrop(String id, String target) {
    final cauldron = _cauldronRect;
    final over = cauldron.contains(_dropPos);
    final DropResult r;
    if (id == BrewGame.baseId) {
      r = widget.brew.dropBase(over);
    } else {
      r = widget.brew.dropPart(
        overSwirlCentre: over &&
            widget.brew.isCentre(_dropPos.dx, cauldron.center.dx, cauldron.width),
      );
    }
    return r == DropResult.accepted;
  }

  void _up(Rect cauldron, {bool cancelled = false}) {
    final d = _drag;
    if (d == null || d.returning) return;
    _cauldronRect = cauldron;
    if (!cancelled && (d.pos - d.start).distance < _tapSlop) {
      // A tap on the card: pick it up (or put it back).
      setState(() {
        _drag = null;
        _carry.tapItem(d.id);
      });
      return;
    }
    _dropPos = d.pos;
    if (!cancelled && _carry.drop(d.id, _cauldronTarget)) {
      setState(() {
        _drag = null;
        if (_carry.picked == d.id) _carry.tapItem(d.id);
      });
      return;
    }
    // The card goes back to the strip in 300 ms.
    setState(() {
      d.returning = true;
      d.pos = d.home + const Offset(SatchelCard.width / 2, SatchelCard.height / 2);
    });
    _returnTimer?.cancel();
    _returnTimer = PausableTimer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _drag = null);
    });
  }

  /// A tap on the cauldron while a card is picked.
  void _tapCauldron(TapUpDetails e, Rect cauldron) {
    _cauldronRect = cauldron;
    _dropPos = _local(e.globalPosition);
    setState(() => _carry.tapTarget(_cauldronTarget));
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      final cfg = widget.cfg;
      final rects = BrewRects.of(size, cfg);
      final layout = cfg.layouts[sceneLayoutFor(size.width / size.height)]!;
      final mapper = CoverMapper(size);
      final dragon = GuestGeometry.onBackdrop(size, widget.dragonRect);
      final snout = mapper.toScreen(widget.snout.dx, widget.snout.dy);
      final mouth = rects.cauldron.topCenter +
          Offset(0, rects.cauldron.height * 0.28);
      final warm = widget.warm;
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
          if (widget.showCauldron && widget.showGauge)
            Positioned.fromRect(
              rect: rects.gauge,
              child: IgnorePointer(
                child: WarmthGauge(
                  key: BrewLayer.gaugeKey,
                  width: rects.gauge.width,
                  height: rects.gauge.height,
                  game: warm,
                  zones: cfg.gaugeZones,
                ),
              ),
            ),
          // Press and hold on the Dragon.
          if (_warming)
            Positioned.fromRect(
              rect: dragon,
              child: Listener(
                key: BrewLayer.dragonKey,
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => setState(() => _held = true),
                onPointerUp: (_) => setState(() => _held = false),
                onPointerCancel: (_) => setState(() => _held = false),
                child: const SizedBox.expand(),
              ),
            ),
          if (_warming && _held)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  key: BrewLayer.flameKey,
                  painter: DragonFlamePainter(
                      from: snout, to: mouth, clock: _clock),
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
          // A picked card: a tap on the cauldron drops it there.
          if (widget.showCauldron && _carry.picked != null)
            Positioned.fromRect(
              rect: rects.cauldron,
              child: GestureDetector(
                key: BrewLayer.cauldronTapKey,
                behavior: HitTestBehavior.opaque,
                onTapUp: (e) => _tapCauldron(e, rects.cauldron),
                child: const SizedBox.expand(),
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
          ..._strip(size, layout, rects),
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
    } else if (widget.showStrip) {
      final picked = _carry.picked;
      final stage = brew.stage;
      if (picked != null || stage == BrewStage.stirring) {
        out.add(glow(rects.cauldron, const Key('brew_pulse_cauldron')));
      } else if (stage == BrewStage.needBase || stage == BrewStage.needPart) {
        final id = stage == BrewStage.needBase
            ? BrewGame.baseId
            : BrewGame.partId;
        final card = BrewLayer.cardRects(size, widget.cfg, widget.satchel,
            brew, MediaQuery.of(context).padding)[id];
        if (card != null) out.add(glow(card, Key('brew_pulse_$id')));
      }
    } else if (brew.stage == BrewStage.stirring) {
      out.add(glow(rects.cauldron, const Key('brew_pulse_cauldron')));
    }
    return out;
  }

  List<Widget> _strip(Size size, BrewLayout layout, BrewRects rects) {
    final brew = widget.brew;
    if (!widget.showStrip || brew.stage == BrewStage.done) return const [];
    final cards = BrewLayer.stripCards(widget.satchel, brew);
    if (cards.isEmpty) return const [];
    final homes = stripHomes(size, layout.stripSide, cards.length,
        safe: MediaQuery.of(context).padding);
    final out = <Widget>[];
    for (var i = 0; i < cards.length; i++) {
      final item = cards[i];
      final home = homes[i];
      final dragging = _drag?.id == item.id;
      out.add(Positioned(
        left: home.dx,
        top: home.dy,
        child: Listener(
          key: BrewLayer.cardKey(item.id),
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _down(item.id, home, e),
          onPointerMove: _move,
          onPointerUp: (_) => _up(rects.cauldron),
          onPointerCancel: (_) => _up(rects.cauldron, cancelled: true),
          child: Opacity(
            opacity: dragging ? 0.0 : 1.0,
            child: SatchelCard(
                item: item, lifted: _carry.picked == item.id),
          ),
        ),
      ));
    }
    final d = _drag;
    if (d != null) {
      final item = cards.where((c) => c.id == d.id).firstOrNull;
      if (item != null) {
        out.add(AnimatedPositioned(
          duration: d.returning
              ? const Duration(milliseconds: 300)
              : Duration.zero,
          curve: Curves.easeOut,
          left: d.pos.dx - SatchelCard.width / 2,
          top: d.pos.dy - SatchelCard.height / 2,
          child: IgnorePointer(child: SatchelCard(item: item, lifted: true)),
        ));
      }
    }
    return [
      Positioned.fill(
        key: BrewLayer.stripKey,
        child: Stack(clipBehavior: Clip.none, children: out),
      ),
    ];
  }
}
