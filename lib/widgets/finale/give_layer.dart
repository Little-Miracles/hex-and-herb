import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/finale_config.dart';
import '../../data/guest_layout.dart';
import '../../data/scene_data.dart';
import '../../game/finale/give_game.dart';
import '../play/pulse_glow.dart';
import 'finale_vessels.dart';

/// The give step: the spoon of oil and the glass of elixir stand in front of
/// Vodyanoy in his window. Both are tappable. It draws and reports taps; the
/// order rule lives in [GiveGame] and the lines in the screen.
class GiveLayer extends StatefulWidget {
  const GiveLayer({
    super.key,
    required this.size,
    required this.window,
    required this.cfg,
    required this.game,
    required this.onOil,
    required this.onElixir,
    this.elixirTapped = false,
    this.hintSerial = 0,
    this.pulseClock,
  });

  final Size size;
  final GuestWindowDef window;
  final BrewConfig cfg;
  final GiveGame game;
  final VoidCallback onOil;
  final VoidCallback onElixir;

  /// The glass was tapped with the oil given: it tilts to him and goes.
  final bool elixirTapped;

  /// Changes every time the "oil first" hint is shown: the glass wobbles.
  final int hintSerial;

  /// The shared clock of the screen's glows; without it nothing pulses. The
  /// spoon pulses until the oil is given, then the glass.
  final Animation<double>? pulseClock;

  /// The tap boxes of the spoon and the glass on a screen of [size] (at least
  /// 44 x 44 each).
  static ({Rect spoon, Rect glass}) targetRects(
      Size size, GuestWindowDef window, BrewConfig cfg) {
    final win = window.rect(size);
    final guest = GuestGeometry.inWindow(size, window);
    final spoonSpot = cfg.giveSpots['spoon'] ?? const BrewSpot(0.25, 0.92, 0.16);
    final glassSpot = cfg.giveSpots['glass'] ?? const BrewSpot(0.75, 0.92, 0.2);
    Rect box(BrewSpot s, double aspect) {
      final a = Offset(guest.left + guest.width * s.x,
          guest.top + guest.height * s.y);
      final h = win.height * s.size;
      final w = math.max(h * aspect, 44.0);
      final bh = math.max(h, 44.0);
      return Rect.fromLTWH(a.dx - w / 2, a.dy - bh, w, bh);
    }

    return (spoon: box(spoonSpot, 1.6), glass: box(glassSpot, ElixirGlassArt.aspect));
  }

  static const Key spoonKey = Key('give_spoon');
  static const Key glassKey = Key('give_glass');

  @override
  State<GiveLayer> createState() => _GiveLayerState();
}

class _GiveLayerState extends State<GiveLayer> with TickerProviderStateMixin {
  late final AnimationController _glow; // an inviting pulse
  late final AnimationController _spoon; // lifts and tilts to him, 0.4 s
  late final AnimationController _glass; // tilts to him, 0.6 s
  late final AnimationController _wobble; // "not yet", 0.4 s

  @override
  void initState() {
    super.initState();
    Duration ms(int v) => Duration(milliseconds: v);
    _glow = AnimationController(vsync: this, duration: ms(1600))
      ..repeat(reverse: true);
    _spoon = AnimationController(vsync: this, duration: ms(400));
    _glass = AnimationController(vsync: this, duration: ms(600));
    _wobble = AnimationController(vsync: this, duration: ms(400));
    if (widget.game.oilGiven) _spoon.value = 1;
    widget.game.addListener(_gameChanged);
  }

  @override
  void didUpdateWidget(GiveLayer old) {
    super.didUpdateWidget(old);
    if (widget.hintSerial != old.hintSerial) _wobble.forward(from: 0);
    if (widget.elixirTapped && !old.elixirTapped) _glass.forward(from: 0);
  }

  @override
  void dispose() {
    widget.game.removeListener(_gameChanged);
    for (final c in [_glow, _spoon, _glass, _wobble]) {
      c.dispose();
    }
    super.dispose();
  }

  void _gameChanged() {
    if (widget.game.oilGiven && _spoon.value == 0) _spoon.forward();
    if (mounted) setState(() {});
  }

  /// A tap target of at least 44 x 44 around [art].
  Widget _target(Key key, double w, double h, VoidCallback onTap, Widget art) {
    return SizedBox(
      width: math.max(w, 44),
      height: math.max(h, 44),
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(child: SizedBox(width: w, height: h, child: art)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.cfg;
    final win = widget.window.rect(widget.size);
    final guest = GuestGeometry.inWindow(widget.size, widget.window);
    final spoonSpot = cfg.giveSpots['spoon'] ?? const BrewSpot(0.25, 0.92, 0.16);
    final glassSpot = cfg.giveSpots['glass'] ?? const BrewSpot(0.75, 0.92, 0.2);

    Offset anchor(BrewSpot s) => Offset(
        guest.left + guest.width * s.x, guest.top + guest.height * s.y);
    final spoonH = win.height * spoonSpot.size;
    final spoonW = spoonH * 1.6;
    final glassH = win.height * glassSpot.size;
    final glassW = glassH * ElixirGlassArt.aspect;
    final sa = anchor(spoonSpot), ga = anchor(glassSpot);
    final tw = math.max(spoonW, 44.0), th = math.max(spoonH, 44.0);
    final gw = math.max(glassW, 44.0), gh = math.max(glassH, 44.0);

    return AnimatedBuilder(
      animation: Listenable.merge([_glow, _spoon, _glass, _wobble]),
      builder: (context, _) {
        // Gone once the lift (or the tilt) is over.
        final showSpoon = !(widget.game.oilGiven && _spoon.value >= 1);
        final showGlass = !(widget.elixirTapped && _glass.value >= 1);
        final pulse = 0.85 + 0.15 * _glow.value;
        final clock = widget.pulseClock;
        final rects = GiveLayer.targetRects(
            widget.size, widget.window, widget.cfg);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (clock != null && showSpoon && !widget.game.oilGiven)
              Positioned.fromRect(
                rect: rects.spoon,
                child: PulseGlow(
                    key: const Key('give_pulse_spoon'),
                    clock: clock,
                    active: true,
                    size: rects.spoon.size),
              ),
            if (clock != null &&
                showGlass &&
                widget.game.oilGiven &&
                !widget.elixirTapped)
              Positioned.fromRect(
                rect: rects.glass,
                child: PulseGlow(
                    key: const Key('give_pulse_glass'),
                    clock: clock,
                    active: true,
                    size: rects.glass.size),
              ),
            if (showSpoon)
              Positioned(
                left: sa.dx - tw / 2,
                top: sa.dy - th,
                child: Opacity(
                  opacity: (1 - _spoon.value).clamp(0.0, 1.0) * pulse,
                  child: Transform.translate(
                    offset: Offset(
                        _spoon.value * spoonW * 0.4, -_spoon.value * spoonH),
                    child: Transform.rotate(
                      angle: _spoon.value * 0.5,
                      child: _target(GiveLayer.spoonKey, spoonW, spoonH,
                          widget.onOil, SpoonArt(width: spoonW, height: spoonH)),
                    ),
                  ),
                ),
              ),
            if (showGlass)
              Positioned(
                left: ga.dx - gw / 2,
                top: ga.dy - gh,
                child: Opacity(
                  opacity: (1 - _glass.value).clamp(0.0, 1.0) * pulse,
                  child: Transform.translate(
                    offset: Offset(
                        math.sin(_wobble.value * math.pi * 4) *
                            (1 - _wobble.value) *
                            8,
                        0),
                    child: Transform.rotate(
                      angle: -_glass.value * 0.7,
                      child: _target(
                          GiveLayer.glassKey,
                          glassW,
                          glassH,
                          widget.onElixir,
                          ElixirGlassArt(width: glassW, height: glassH)),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
