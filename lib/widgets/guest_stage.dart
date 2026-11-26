import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/guest_data.dart';
import '../data/guest_layout.dart';
import '../data/scene_data.dart';
import '../game/frame_cache.dart';
import 'guest_card.dart';
import 'guest_effects.dart';
import 'intro_effects.dart' show RipplePainter;
import 'stump_props.dart';

enum GuestPhase { hidden, window, flying, waiting }

/// Vodyanoy's scene on the crossroads: the frosted-glass window with the
/// whirlpool and his 3D turn (40 frames), the guest card, the flight to his
/// waiting place, and the waiting itself (frames 33 to 40 and back). The
/// parent drives it through a [GlobalKey]: [GuestStageState.openWindow],
/// [GuestStageState.showCard], [GuestStageState.closeAndWait]. Placement
/// comes from data.
///
/// It never takes taps.
class GuestStage extends StatefulWidget {
  const GuestStage({
    super.key,
    required this.windowDef,
    required this.waitItem,
    this.info,
    this.labels,
    this.stumpProps = const {},
    this.startWaiting = false,
    this.onGoodbyeDrop,
    this.farItem,
  });

  /// The far end of the road (the mist spot): he walks away towards it,
  /// getting smaller, when he says goodbye at his waiting place.
  final SceneItem? farItem;

  /// Called when the small goodbye drop falls (the parent plays its sound).
  final VoidCallback? onGoodbyeDrop;

  /// The candle and small pumpkins drawn in front of him at his waiting place.
  final Map<String, StumpProp> stumpProps;

  /// The card content (`guests.json`); null: no card.
  final GuestInfo? info;
  final GuestCardLabels? labels;

  final GuestWindowDef windowDef;
  final SceneItem waitItem;

  /// True: he is already at his waiting place (the story is not replayed).
  final bool startWaiting;

  /// The key of the waiting guest, for tests.
  static const Key waitingKey = ValueKey('vodyanoy_waiting');

  /// The guest card, for tests.
  static const Key cardKey = ValueKey('vodyanoy_card');

  /// The small local drop of his goodbye, for tests.
  static const Key goodbyeDropKey = ValueKey('vodyanoy_goodbye_drop');

  /// His picture while he says goodbye, for tests.
  static const Key goodbyeKey = ValueKey('vodyanoy_goodbye');

  @override
  State<GuestStage> createState() => GuestStageState();
}

class GuestStageState extends State<GuestStage> with TickerProviderStateMixin {
  late final AnimationController _open; // window opens, 0.4 s
  late final AnimationController _rise; // he rises from the whirlpool, 0.7 s
  late final AnimationController _turn; // frames 01 to 40, 5 s at 8 fps
  late final AnimationController _fly; // shrinks and flies away, 1 s
  late final AnimationController _clock; // 1 s repeat: whirlpool
  late final AnimationController _shiver; // frames 33-40-33, 14 ticks at 8 fps
  late final AnimationController _card; // the card slides in, 0.45 s
  late final AnimationController _flicker; // candle flame and pumpkin glow
  late final AnimationController _bye; // the goodbye: frames or the walk away
  late final AnimationController _drop; // the small drop and rings, 1.4 s
  late final AnimationController _walk; // walking away into the picture, 1.5 s

  GuestPhase _phase = GuestPhase.hidden;
  bool _turning = false;
  bool _cardShown = false;
  bool _forGive = false; // reopened for the give step: shiver frames only
  bool _cardLeaving = false; // the card slides down and fades
  bool _byeOn = false; // the goodbye picture replaces the warm frame
  bool _dropOn = false; // the small drop layer shows
  bool _walkOn = false; // he walks away from his waiting place
  bool _warm = false; // the warm frame is held (the elixir was given)
  bool _precached = false;
  Future<void> _preload = Future<void>.value();

  GuestPhase get phase => _phase;

  @override
  void initState() {
    super.initState();
    Duration ms(int v) => Duration(milliseconds: v);
    _open = AnimationController(vsync: this, duration: ms(400));
    _rise = AnimationController(vsync: this, duration: ms(700));
    _turn = AnimationController(
        vsync: this,
        duration: Duration(
            milliseconds: (kVodyanoyFrameCount * 1000 / kVodyanoyFps).round()));
    _fly = AnimationController(vsync: this, duration: ms(1000));
    _clock = AnimationController(vsync: this, duration: ms(1000));
    _shiver = AnimationController(
        vsync: this,
        duration: Duration(
            milliseconds:
                ((kShiverLast - kShiverFirst) * 2 * 1000 / kVodyanoyFps)
                    .round()));
    _card = AnimationController(
        vsync: this, duration: ms(450), reverseDuration: ms(400));
    _bye = AnimationController(vsync: this, duration: ms(1500));
    _drop = AnimationController(vsync: this, duration: ms(1400));
    _walk = AnimationController(vsync: this, duration: ms(1500));
    _flicker = AnimationController(vsync: this, duration: ms(1600));
    if (widget.startWaiting) {
      _phase = GuestPhase.waiting;
      _shiver.repeat();
      _flicker.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    // The whole turn when the story plays; only the shiver when he just waits.
    _preload = preloadFrames(context,
        widget.startWaiting ? kVodyanoyShiverFrames : kVodyanoyTurnFrames);
  }

  @override
  void dispose() {
    for (final c in [
      _open,
      _rise,
      _turn,
      _fly,
      _clock,
      _shiver,
      _card,
      _flicker,
      _bye,
      _drop,
      _walk
    ]) {
      c.dispose();
    }
    evictFrames(kVodyanoyTurnFrames);
    evictFrames(kVodyanoyByeFrames);
    super.dispose();
  }

  Future<void> _run(AnimationController c) async {
    try {
      await c.forward(from: 0).orCancel;
    } on TickerCanceled {
      // Disposed: the caller checks mounted.
    }
  }

  /// Waits for the frames (not for ever), opens the window, lets him rise on
  /// frame 01 and plays frames 01 to 40 once. Completes when the turn is over;
  /// he then shivers (frames 33 to 40 and back) until the window closes.
  Future<void> openWindow() async {
    if (!mounted) return;
    await _preload.timeout(const Duration(seconds: 3), onTimeout: () {});
    if (!mounted) return;
    setState(() {
      _phase = GuestPhase.window;
      _turning = false;
      _cardShown = false;
    });
    _open.value = 0;
    _rise.value = 0;
    _turn.value = 0;
    _card.value = 0;
    _clock.repeat();
    await _run(_open);
    if (!mounted) return;
    await _run(_rise);
    if (!mounted) return;
    setState(() => _turning = true);
    await _run(_turn);
    if (!mounted) return;
    // Frames 01-32 are not shown again: free them (the old laptop's memory).
    evictFrames(kVodyanoyTurnFrames.take(kShiverFirst));
    // Carry on from the last frame (40): the shiver loop starts there.
    _shiver.value =
        (kShiverLast - kShiverFirst) / ((kShiverLast - kShiverFirst) * 2);
    _shiver.repeat();
    setState(() => _turning = false);
  }

  /// Slides the guest card in beside (or under) him; it stays until the
  /// window closes. Completes when it has arrived.
  Future<void> showCard() async {
    if (!mounted || widget.info == null) return;
    setState(() => _cardShown = true);
    await _run(_card);
  }

  /// Closes the window: he shrinks and flies to his waiting place.
  Future<void> closeAndWait() async {
    if (!mounted) return;
    setState(() => _phase = GuestPhase.flying);
    await _run(_fly);
    if (!mounted) return;
    _flicker.repeat();
    setState(() => _phase = GuestPhase.waiting);
  }

  /// Opens the same window again for the give step: he rises and shivers at
  /// once (the turn is not replayed) and the card slides in. Completes when
  /// the card has arrived.
  Future<void> reopenForGive() async {
    if (!mounted) return;
    await preloadFrames(context, kVodyanoyShiverFrames)
        .timeout(const Duration(seconds: 3), onTimeout: () {});
    if (!mounted) return;
    setState(() {
      _phase = GuestPhase.window;
      _turning = false;
      _cardShown = false;
      _forGive = true;
      _warm = false;
    });
    _open.value = 0;
    _rise.value = 0;
    _turn.value = 1;
    _card.value = 0;
    _clock.repeat();
    _shiver.repeat();
    await _run(_open);
    if (!mounted) return;
    await _run(_rise);
    if (!mounted) return;
    await showCard();
  }

  Future<void> _animateTo(AnimationController c, double to) async {
    final span = (to - c.value).abs();
    try {
      await c
          .animateTo(to, duration: c.duration! * span, curve: Curves.linear)
          .orCancel;
    } on TickerCanceled {
      // Disposed: the caller checks mounted.
    }
  }

  /// The elixir was given: the shiver frames play once through to the last
  /// one, then the warm frame (the last) is held until the window closes.
  Future<void> playWarm() async {
    if (!mounted || _warm) return;
    _shiver.stop();
    // Frame 40 is the middle of the ping-pong loop (value 0.5).
    if (_shiver.value >= 0.5) {
      await _animateTo(_shiver, 1.0);
      if (!mounted) return;
      _shiver.value = 0;
    }
    await _animateTo(_shiver, 0.5);
    if (!mounted) return;
    setState(() => _warm = true);
  }

  /// The card slides down and fades (0.4 s); he stays.
  Future<void> hideCard() async {
    if (!mounted || !_cardShown) return;
    setState(() => _cardLeaving = true);
    await _run2(_card);
    if (!mounted) return;
    setState(() {
      _cardShown = false;
      _cardLeaving = false;
    });
  }

  /// His goodbye where he stands: the goodbye frames once (the last one
  /// held), or while there are none the warm frame cross-fades into the
  /// still seen from the back, which walks away. Then a small drop falls at
  /// his feet and he fades out while its rings grow. Completes when he is
  /// gone; the window stays open. With [walkAway] he first walks into the
  /// picture (smaller, towards [GuestStage.farItem]).
  Future<void> sayGoodbye({bool walkAway = false}) async {
    if (!mounted ||
        (_phase != GuestPhase.window && _phase != GuestPhase.waiting)) {
      return;
    }
    _shiver.stop();
    if (kVodyanoyByeFrames.isNotEmpty) {
      await preloadFrames(context, kVodyanoyByeFrames)
          .timeout(const Duration(seconds: 3), onTimeout: () {});
      if (!mounted) return;
      _bye.duration = Duration(
          milliseconds:
              (kVodyanoyByeFrames.length * 1000 / kVodyanoyByeFps).round());
    } else {
      await precacheImage(const AssetImage(kVodyanoyHappyBack), context)
          .timeout(const Duration(seconds: 3), onTimeout: () {})
          .catchError((Object _) {});
      if (!mounted) return;
      _bye.duration = const Duration(milliseconds: 1500);
    }
    _bye.value = 0;
    _drop.value = 0;
    _walk.value = 0;
    setState(() {
      _warm = true;
      _byeOn = true;
    });
    await _run(_bye);
    if (!mounted) return;
    if (walkAway && widget.farItem != null) {
      setState(() => _walkOn = true);
      await _run(_walk);
      if (!mounted) return;
    }
    setState(() => _dropOn = true);
    widget.onGoodbyeDrop?.call();
    await _run(_drop);
  }

  /// His goodbye on the crossroads itself (26 Nov): the window and the card
  /// close, he flies back to his waiting place, says goodbye there with the
  /// goodbye frames, walks away into the picture and vanishes in the small
  /// drop. Completes when he is gone.
  /// [onAtPlace] is called when he is back at his waiting place, just
  /// before the goodbye frames (the screen starts his thanks there).
  Future<void> sayGoodbyeOnRoad({VoidCallback? onAtPlace}) async {
    if (!mounted || _phase != GuestPhase.window) return;
    setState(() => _warm = true); // he stays warm on the way
    // The frames load while he flies.
    if (kVodyanoyByeFrames.isNotEmpty) {
      preloadFrames(context, kVodyanoyByeFrames).ignore();
    }
    await closeAndWait();
    if (!mounted) return;
    onAtPlace?.call();
    await sayGoodbye(walkAway: true);
    if (!mounted) return;
    _flicker.stop();
    setState(() {
      _phase = GuestPhase.hidden;
      _cardShown = false;
      _cardLeaving = false;
      _forGive = false;
      _byeOn = false;
      _dropOn = false;
      _walkOn = false;
    });
  }

  /// Fades the window, the guest and the card out. He does not fly away.
  Future<void> closeWindow() async {
    if (!mounted || _phase != GuestPhase.window) return;
    _shiver.stop();
    await Future.wait<void>([
      _run2(_open),
      _run2(_rise),
      if (_cardShown) _run2(_card),
    ]);
    if (!mounted) return;
    _clock.stop();
    setState(() {
      _phase = GuestPhase.hidden;
      _cardShown = false;
      _cardLeaving = false;
      _forGive = false;
      _byeOn = false;
      _dropOn = false;
    });
  }

  Future<void> _run2(AnimationController c) async {
    try {
      await c.reverse().orCancel;
    } on TickerCanceled {
      // Disposed: nothing left to fade.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == GuestPhase.hidden) return const SizedBox.shrink();
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        final win = widget.windowDef.rect(size);
        final inWin = GuestGeometry.inWindow(size, widget.windowDef);
        final wait = GuestGeometry.waiting(size, widget.waitItem);
        return AnimatedBuilder(
          animation: Listenable.merge([
            _open,
            _rise,
            _turn,
            _fly,
            _clock,
            _shiver,
            _card,
            _flicker,
            _bye,
            _drop,
            _walk
          ]),
          builder: (context, _) => _content(size, win, inWin, wait),
        );
      }),
    );
  }

  Widget _content(Size size, Rect win, Rect inWin, Rect wait) {
    final flying = _phase == GuestPhase.flying;
    final waiting = _phase == GuestPhase.waiting;
    final children = <Widget>[];

    if (!waiting) {
      final open = Curves.easeOutBack.transform(_open.value.clamp(0.0, 1.0));
      final fade =
          flying ? (1 - (_fly.value * 2.5).clamp(0.0, 1.0)) : _open.value;
      children.add(Positioned.fromRect(
        rect: win,
        child: Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: flying ? 1.0 : 0.9 + 0.1 * open,
            child: _glass(),
          ),
        ),
      ));
    }

    // The whirlpool at his feet, inside the window.
    if (_phase == GuestPhase.window || flying) {
      final strength = flying
          ? (1 - _fly.value) * 0.5
          : (_turn.value < 1 && _rise.value > 0 ? 1.0 : 0.5) *
              _rise.value.clamp(0.3, 1.0);
      final pool = Rect.fromCenter(
        center: Offset(inWin.center.dx, inWin.bottom - inWin.height * 0.03),
        width: inWin.width * 1.7,
        height: inWin.width * 0.5,
      );
      children.add(Positioned.fromRect(
        rect: pool,
        child: CustomPaint(painter: WhirlpoolPainter(_clock.value, strength)),
      ));
    }

    // The guest.
    final Rect rect;
    double opacity = 1;
    if (waiting) {
      final far = widget.farItem;
      rect = _walkOn && far != null
          ? Rect.lerp(wait, GuestGeometry.farAway(size, widget.waitItem, far),
              Curves.easeInOut.transform(_walk.value))!
          : wait;
    } else if (flying) {
      final t = Curves.easeInOut.transform(_fly.value);
      final lerp = Rect.lerp(inWin, wait, t)!;
      final lift = math.sin(t * math.pi) * size.height * 0.06;
      rect = lerp.shift(Offset(0, -lift));
    } else {
      final r = Curves.easeOut.transform(_rise.value);
      rect = inWin.shift(Offset(0, (1 - r) * inWin.height * 0.3));
      opacity = r;
    }

    // Frame 01 while he rises, then the turn, then the shiver loop.
    final int index;
    if (_warm) {
      index = kShiverLast;
    } else if (_phase == GuestPhase.window && _rise.value < 1 && !_forGive) {
      index = 0;
    } else if (_phase == GuestPhase.window && _turning) {
      index = turnFrameIndex(_turn.value);
    } else {
      const span = (kShiverLast - kShiverFirst) * 2;
      index = shiverFrameIndex((_shiver.value * span).floor());
    }

    // The goodbye: he fades out while the drop's rings grow (0.6 s).
    var figureRect = rect;
    var figureWidth = rect.width * 0.71; // his body in the turn frames
    if (_byeOn) {
      opacity *= 1 - ((_drop.value - 0.25) / (0.6 / 1.4)).clamp(0.0, 1.0);
    }
    Widget? goodbye;
    if (_byeOn && kVodyanoyByeFrames.isNotEmpty) {
      final n = kVodyanoyByeFrames.length;
      final i = (_bye.value * n).floor().clamp(0, n - 1);
      // The goodbye frame is larger than the turn box: grow the rect so his
      // body keeps the size and place of the warm frame.
      const box = kVodyanoyByeTurnBox;
      final w = rect.width / box.width;
      final h = rect.height / box.height;
      figureRect = Rect.fromLTWH(
          rect.left - box.left * w, rect.top - box.top * h, w, h);
      goodbye = Image.asset(
        kVodyanoyByeFrames[i],
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    } else if (_byeOn) {
      // 0 to 0.2 (0.3 s): the warm frame becomes the still seen from the
      // back; then (1.2 s) it moves up and back and shrinks to 85 %.
      final mix = (_bye.value / 0.2).clamp(0.0, 1.0);
      final walk = Curves.easeInOut
          .transform(((_bye.value - 0.2) / 0.8).clamp(0.0, 1.0));
      final scale = 1 - 0.15 * walk;
      final w = rect.width * scale;
      final h = rect.height * scale;
      figureRect = Rect.fromLTWH(rect.center.dx - w / 2,
          rect.bottom - h - rect.height * 0.06 * walk, w, h);
      figureWidth = h * kVodyanoyHappyBackAspect;
      goodbye = Stack(fit: StackFit.expand, children: [
        Opacity(
          opacity: 1 - mix,
          child: Image.asset(kVodyanoyTurnFrames[kShiverLast],
              fit: BoxFit.contain,
              alignment: Alignment.bottomCenter,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        ),
        Opacity(
          opacity: mix,
          child: Image.asset(kVodyanoyHappyBack,
              fit: BoxFit.contain,
              alignment: Alignment.bottomCenter,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        ),
      ]);
    }

    final Widget sprite = Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: goodbye != null
          ? KeyedSubtree(key: GuestStage.goodbyeKey, child: goodbye)
          : Image.asset(
              kVodyanoyTurnFrames[index],
              fit: BoxFit.contain,
              alignment: Alignment.bottomCenter,
              gaplessPlayback: true,
              errorBuilder: (_, __, ___) => Image.asset(
                kVodyanoyShiver,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
    );
    if (_phase == GuestPhase.window) {
      children.add(Positioned.fromRect(
        rect: win,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fromRect(
              rect: figureRect.shift(-win.topLeft),
              child: sprite,
            ),
          ]),
        ),
      ));
    } else {
      children.add(Positioned.fromRect(
        rect: figureRect,
        child: SizedBox(
          key: waiting ? GuestStage.waitingKey : null,
          child: sprite,
        ),
      ));
    }

    // His goodbye drop: small, at his feet, rings up to about his width.
    if (_dropOn) {
      final feet = Offset(figureRect.center.dx, figureRect.bottom);
      children.add(Positioned.fill(
        child: CustomPaint(
          key: GuestStage.goodbyeDropKey,
          painter: RipplePainter(
            // The rings of the full-screen drop end a little after t = 1.
            t: (_drop.value * 1.08).clamp(0.0, 1.08),
            centre: feet,
            maxR: figureWidth * 1.2 / 2,
            height: figureRect.height,
            scale: math.max(0.5, figureWidth / 250),
          ),
        ),
      ));
    }

    // The guest card, under the window's fade when it closes.
    final info = widget.info;
    final labels = widget.labels;
    if (info != null && labels != null && _cardShown && !waiting) {
      final t = Curves.easeOutCubic.transform(_card.value);
      final fade = flying ? (1 - (_fly.value * 2.5).clamp(0.0, 1.0)) : t;
      final below = widget.windowDef.cardSide == 'below';
      final slide = _cardLeaving ? 0.0 : (1 - t) * (below ? 0.0 : 36.0);
      final lift = _cardLeaving
          ? (1 - t) * size.height * 0.05 // slides down as it fades
          : (1 - t) * (below ? 36.0 : 0.0);
      children.add(Positioned.fromRect(
        rect: GuestGeometry.card(size, widget.windowDef, inWin),
        child: Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(slide, lift),
            child:
                GuestCard(key: GuestStage.cardKey, info: info, labels: labels),
          ),
        ),
      ));
    }

    // The candle and the small pumpkins stand in front of him.
    if (waiting && widget.stumpProps.isNotEmpty) {
      children.add(Positioned.fill(
        child: StumpProps(
            props: widget.stumpProps,
            flicker: _flicker,
            glow: _flicker.drive(TweenSequence<double>([
              TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 1),
              TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 1),
            ]))),
      ));
    }

    return Stack(fit: StackFit.expand, children: children);
  }

  /// The frosted-glass window: translucent blurred panel, thin teal rim.
  Widget _glass() {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
              color: kTealGlow.withOpacity(0.28),
              blurRadius: 14,
              spreadRadius: 1),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border:
                  Border.all(color: kTealGlow.withOpacity(0.95), width: 1.6),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withOpacity(0.20),
                  Colors.black.withOpacity(0.34),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
