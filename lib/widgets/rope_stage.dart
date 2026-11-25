import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/scheduler.dart';

import '../data/image_anchors.dart';
import '../data/yaga_road_config.dart';
import '../data/yaga_road_texts.dart';
import '../game/pull_bubble_place.dart';
import '../game/road_plans.dart';
import '../game/road_sfx.dart';
import '../game/rope_hint.dart';
import '../game/rope_body.dart';
import '../game/rope_round.dart';
import '../theme.dart';
import 'bubble_shape.dart';
import 'candle_timer.dart';
import 'code_spider.dart';
import 'glow_prints.dart';
import 'panel_scale.dart';
import 'placeholder_asset.dart';
import 'story_bubble.dart' show bubbleTextStyle;
import 'top_bar.dart';
import 'tr_text.dart';

/// Lets the screen restart the ropes (for example "Back to Baba Yaga").
class RopeStageController {
  _RopeStageState? _state;

  /// Starts a fresh round with new ropes. Does nothing when the glade has
  /// already been signalled.
  void restart() => _state?._restart();
}

enum _Mode { idle, appearing, running, leaving, paused, done }

/// The three ropes with a spider, a bat and a ghost, the candle timer and all
/// pointer handling. Game rules live in [RopeRound]; this widget only draws
/// and forwards pulls.
///
/// Fractions: [RopesCfg] positions are fractions of the stage size. The round
/// must be built with `pullDistance = config.ropes.pullDistance` (a fraction
/// of the stage height, like the drag it is given).
class RopeStage extends StatefulWidget {
  const RopeStage({
    super.key,
    required this.config,
    required this.round,
    required this.sfx,
    required this.random,
    required this.onRightPull,
    required this.onWrongPull,
    this.active = true,
    this.controller,
    this.hintTracker,
  });

  final YagaRoadConfig config;
  final RopeRound round;
  final RoadSfx sfx;

  /// The same Random the round uses, so the rope shuffle is seedable.
  final math.Random random;

  /// A right creature was pulled. [ropeX] is the rope's x as a fraction of
  /// the stage width.
  final ValueChanged<double> onRightPull;

  /// A wrong creature was pulled (the round already took the point).
  final VoidCallback onWrongPull;

  /// False: input ignored and the candle holds still (during a wrong-pull
  /// flash, a dialogue, ...). Creatures keep moving.
  final bool active;
  final RopeStageController? controller;

  /// Counts wrong pulls in a row. Null: the shared one of the app.
  final RopeHintTracker? hintTracker;

  static const String _dir = 'assets/images/yaga_road';
  static const double minHitWidth = 44;

  /// The hand gesture shows once per game (per app start), not again.
  static bool gestureShown = false;

  /// Lets a test see the gesture again.
  @visibleForTesting
  static void resetGestureForTesting() => gestureShown = false;

  /// Key of the hint text (the whisper at the top).
  static const Key hintKey = Key('rope_hint');

  /// Key of the small standing candle under the hint.
  static const Key candleKey = Key('rope_candle');

  /// Key of the "Pull me!" bubble.
  static const Key pullBubbleKey = Key('rope_pull_bubble');

  /// Key of the warm glow around the hinted creature (only while it shows).
  static const Key assistGlowKey = Key('assist_glow');

  /// Key of the tiny sparkle on the hinted creature's "Pull me!" bubble.
  static const Key assistSparkleKey = Key('assist_sparkle');

  /// Key of the one-time hand gesture.
  static const Key handKey = Key('rope_hand');

  /// Hit boxes of the three ropes for a stage of [size], in the config order.
  /// Pass them to `BubbleStage(avoid:)`.
  static List<Rect> hitRects(Size size, RopesCfg cfg) {
    final h = cfg.creatureHeight * size.height;
    final half = _half(h);
    return [
      for (final r in cfg.ropes)
        Rect.fromLTRB(r.x * size.width - half, 0, r.x * size.width + half,
            r.length * size.height + h),
    ];
  }

  /// Top of the bottom block (hint and candle), as a fraction of the height.
  static const double hintTop = 0.78;

  /// The candle stays at least this far (px) from every rope line.
  static const double candleRopeGap = 40;

  /// Screen x of the candle centre: left of centre, clear of every rope.
  static double candleCentreX(double width, RopesCfg cfg, double candleWidth) {
    final xs = [for (final r in cfg.ropes) r.x * width]..sort();
    // Halfway between the left and the middle rope: the widest safe gap.
    return (xs[0] + xs[1]) / 2;
  }

  /// Places the dark life (eyes, fireflies) must keep out of: the resting
  /// spot of each creature (with room to climb) and the hint block.
  static List<Rect> lifeKeepOut(Size size, RopesCfg cfg) {
    final h = cfg.creatureHeight * size.height;
    return [
      for (final r in cfg.ropes)
        Rect.fromLTRB(
          r.x * size.width - h * 0.65,
          (r.length - cfg.pullDistance - 0.2) * size.height,
          r.x * size.width + h * 0.65,
          (r.length - cfg.pullDistance) * size.height + h * 1.15,
        ),
      Rect.fromLTRB(size.width * 0.1, size.height * (hintTop - 0.02),
          size.width * 0.9, size.height * 0.95),
    ];
  }

  static double _half(double creatureH) =>
      math.max(minHitWidth / 2, creatureH / 2);

  @override
  State<RopeStage> createState() => _RopeStageState();
}

class _RopeStageState extends State<RopeStage> with TickerProviderStateMixin {
  late final Ticker _ticker;
  late final AnimationController _flicker;
  late final AnimationController _breath; // the hint glows up and down
  late final AnimationController _hand; // the one-time gesture
  late final AnimationController _wiggle; // the hint's extra wiggle
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);

  late List<RopeBody> _bodies;
  late List<Creature> _assign; // creature on rope i
  final List<double> _appear = [0, 0, 0];
  final List<bool> _started = [false, false, false];
  final List<double> _scramble = [0, 0, 0]; // seconds left
  final List<double> _scrambleSpeed = [0, 0, 0];
  final List<bool> _bubbleDone = [false, false, false];
  // The help after wrong pulls in a row, fixed when the round begins.
  RopeHintLevel _hintLevel = RopeHintLevel.none;
  int? _hintRope;
  double _handFrom = 0; // middle creature y (screen fraction) at gesture start

  _Mode _mode = _Mode.idle;
  double _clock = 0; // seconds since the round began (appear schedule)
  double _modeClock = 0; // seconds in leaving / paused
  double _candleElapsed = 0;
  Duration _last = Duration.zero;
  int _serial = 0;
  Size _size = Size.zero;

  // "Pull me!" bubbles: one after another, each for pullBubbleMs.
  final List<int> _bubbleQueue = [];
  int _bubbleRope = -1; // rope of the bubble on screen, -1: none
  double _bubbleLeft = 0; // seconds left for it

  int? _pointer;
  int _pointerRope = -1;
  double _downY = 0;

  RopesCfg get _cfg => widget.config.ropes;
  RopeHintTracker get _tracker =>
      widget.hintTracker ?? RopeHintTracker.instance;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _bodies = _makeBodies();
    _assign = List<Creature>.of(Creature.values);
    _flicker = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _breath = AnimationController(
      vsync: this,
      duration: Duration(
          milliseconds: (widget.config.ropes.hint.breathSec * 1000).round()),
    )..repeat(reverse: true);
    _hand = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.config.ropes.hint.handMs),
    );
    _wiggle = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.config.ropes.assist.wiggleMs),
    );
    _ticker = createTicker(_onTick)..start();
    if (widget.active) _beginRound();
  }

  @override
  void didUpdateWidget(RopeStage old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._state = null;
      widget.controller?._state = this;
    }
    if (widget.active && _mode == _Mode.idle) _beginRound();
  }

  @override
  void dispose() {
    widget.controller?._state = null;
    _ticker.dispose();
    _flicker.dispose();
    _breath.dispose();
    _hand.dispose();
    _wiggle.dispose();
    _frame.dispose();
    super.dispose();
  }

  List<RopeBody> _makeBodies() => [
        for (final r in _cfg.ropes)
          RopeBody(
            length: r.length,
            pullDistance: _cfg.pullDistance,
            minY: _cfg.minY,
          ),
      ];

  void _restart() {
    if (!mounted) return;
    _clearBubbles();
    _beginRound();
  }

  void _clearBubbles() {
    _bubbleQueue.clear();
    _bubbleRope = -1;
    _bubbleLeft = 0;
  }

  void _beginRound() {
    if (widget.round.phase != RoundPhase.running) widget.round.startRound();
    if (widget.round.phase != RoundPhase.running) {
      _mode = _Mode.done;
      return;
    }
    _serial++;
    _assign = shuffleCreaturesOnRopes(widget.random);
    for (var i = 0; i < 3; i++) {
      _bodies[i].reset();
      _appear[i] = 0;
      _started[i] = false;
      _scramble[i] = 0;
      _bubbleDone[i] = false;
    }
    _clock = 0;
    _candleElapsed = 0;
    _clearBubbles();
    _wiggle.value = 0;
    _hintLevel = _tracker.level(
        softAfter: _cfg.assist.softAfter, strongAfter: _cfg.assist.strongAfter);
    _hintRope = hintedRope(_assign, widget.round.rightCreature, _hintLevel);
    _mode = _Mode.appearing;
  }

  bool get _inputOpen =>
      widget.active &&
      (_mode == _Mode.appearing || _mode == _Mode.running) &&
      widget.round.phase == RoundPhase.running;

  void _onTick(Duration elapsed) {
    var dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (dt <= 0) return;
    dt = math.min(dt, 0.1);

    switch (_mode) {
      case _Mode.appearing:
      case _Mode.running:
        _tickRound(dt);
      case _Mode.leaving:
        _modeClock += dt;
        for (var i = 0; i < 3; i++) {
          _appear[i] = math.max(0, _appear[i] - dt / _cfg.scrambleSec);
        }
        if (_modeClock >= _cfg.scrambleSec) {
          _mode = _Mode.paused;
          _modeClock = 0;
        }
      case _Mode.paused:
        _modeClock += dt;
        if (_modeClock >= _cfg.restartPauseSec) _beginRound();
      case _Mode.idle:
      case _Mode.done:
        break;
    }
    _frame.value++;
  }

  void _tickRound(double dt) {
    _clock += dt;
    for (var i = 0; i < 3; i++) {
      final startAt = i * _cfg.appearDelaySec;
      if (!_started[i] && _clock >= startAt) {
        _started[i] = true;
        _creatureAppears(i);
      }
      if (_started[i]) {
        _appear[i] = ((_clock - startAt) / _cfg.lowerSec).clamp(0.0, 1.0);
      }
    }
    final allIn = _appear.every((a) => a >= 1);
    if (allIn && _mode == _Mode.appearing) {
      _mode = _Mode.running;
      _maybeShowGesture();
    }
    _tickBubbles(dt);

    for (var i = 0; i < 3; i++) {
      if (_appear[i] < 1) continue;
      var speed = climbSpeed(
        _bodies[i].sinceRelease,
        start: _cfg.climbStartSpeed,
        full: _cfg.climbSpeed,
        ramp: _cfg.climbRampSec,
      );
      if (_scramble[i] > 0) {
        speed = _scrambleSpeed[i];
        _scramble[i] = math.max(0, _scramble[i] - dt);
      }
      _bodies[i].update(dt, speed);
    }

    if (_mode == _Mode.running && widget.active) {
      _candleElapsed += dt;
      if (_candleElapsed >= _cfg.timerSeconds) _timeout();
    }
  }

  void _creatureAppears(int i) {
    unawaited(widget.sfx.play('creature_squeak'));
    if (i == _hintRope) _wiggle.forward(from: 0);
  }

  /// A creature that has come all the way down gets its bubble in turn.
  void _tickBubbles(double dt) {
    for (var i = 0; i < 3; i++) {
      if (_appear[i] >= 1 &&
          !_bubbleQueue.contains(i) &&
          _bubbleRope != i &&
          !_bubbleDone[i]) {
        _bubbleQueue.add(i);
        _bubbleDone[i] = true;
      }
    }
    if (_bubbleRope >= 0) {
      _bubbleLeft -= dt;
      if (_bubbleLeft <= 0) _bubbleRope = -1;
    }
    if (_bubbleRope < 0 && _bubbleQueue.isNotEmpty) {
      _bubbleRope = _bubbleQueue.removeAt(0);
      _bubbleLeft = _cfg.pullBubbleMs / 1000;
    }
  }

  /// The first time in a game: a glowing hand shows how to pull.
  void _maybeShowGesture() {
    if (RopeStage.gestureShown) return;
    RopeStage.gestureShown = true;
    _handFrom = _bodies[1].y; // the hand takes the creature where it is now
    _hand.forward(from: 0);
  }

  void _timeout() {
    for (final b in _bodies) {
      b.release();
    }
    _pointer = null;
    widget.round.timeout();
    _clearBubbles();
    _mode = _Mode.leaving;
    _modeClock = 0;
    unawaited(_timeoutSounds());
  }

  Future<void> _timeoutSounds() async {
    final serial = _serial;
    await widget.sfx.playAndWait('rope_climb');
    if (!mounted || serial != _serial) return;
    await widget.sfx.play('wind_howl');
  }

  // --- pointer handling -----------------------------------------------------

  void _down(int rope, PointerDownEvent e) {
    if (!_inputOpen || _pointer != null) return;
    if (_appear[rope] < 1) return;
    final c = _assign[rope];
    if (!widget.round.grab(c)) return;
    _pointer = e.pointer;
    _pointerRope = rope;
    _downY = e.position.dy;
    _bodies[rope].grab();
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    final rope = _pointerRope;
    final c = _assign[rope];
    if (widget.round.held != c || !_inputOpen) return;
    final h = _size.height;
    if (h <= 0) return;
    final dy = e.position.dy - _downY;
    if (dy <= 0) return;
    final frac = dy / h;
    _bodies[rope].dragTo(frac);
    // Compare in pixels first, so a drag of exactly the distance counts.
    final pull = widget.round.pullDistance;
    final result = widget.round.drag(c, dy >= pull * h ? math.max(frac, pull) : frac);
    switch (result) {
      case PullResult.right:
        _tracker.recordRight();
        _finish();
        widget.onRightPull(_cfg.ropes[rope].x);
      case PullResult.wrong:
        _tracker.recordWrong();
        _finish();
        widget.onWrongPull();
      case PullResult.none:
      case PullResult.ignored:
        break;
    }
    _frame.value++;
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    final rope = _pointerRope;
    _pointer = null;
    final c = _assign[rope];
    final body = _bodies[rope];
    final dy = e.position.dy - _downY;
    final tap = dy < _cfg.tapTolerance * _size.height;
    body.release();
    final released = widget.round.release(c);
    if (!released || tap) return; // a tap: just climbs on, no sound
    unawaited(widget.sfx.play('rope_climb'));
    final back = body.y - body.restY;
    if (back > 0) {
      _scramble[rope] = _cfg.scrambleSec;
      _scrambleSpeed[rope] = back / _cfg.scrambleSec;
    }
  }

  void _finish() {
    _mode = _Mode.done;
    _pointer = null;
    _clearBubbles();
    _hand.stop();
  }

  // --- drawing --------------------------------------------------------------

  Widget _creature(Creature c, double h) {
    switch (c) {
      case Creature.spider:
        return CodeSpider(size: h);
      case Creature.bat:
        return _picture('creature_bat', h);
      case Creature.ghost:
        return _picture('creature_ghost', h);
    }
  }

  Widget _picture(String name, double h) => Image.asset(
        '${RopeStage._dir}/$name.webp',
        width: h,
        height: h,
        fit: BoxFit.contain,
        alignment: Alignment.topCenter,
        errorBuilder: (context, error, stack) =>
            PlaceholderWidget(label: name, width: h * 0.7, height: h),
      );

  /// The "Pull me!" bubble on a 390 px wide screen; it scales with the width.
  static const Size _pullBubbleSize = Size(104, 40);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      _size = Size(box.maxWidth, box.maxHeight);
      final size = _size;
      final h = _cfg.creatureHeight * size.height;
      final half = RopeStage._half(h);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _frame,
              builder: (context, _) {
                final tops = <double>[
                  for (var i = 0; i < 3; i++) _topOf(i, size.height, h),
                ];
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _RopePainter(
                            xs: [for (final r in _cfg.ropes) r.x * size.width],
                            ends: [for (final t in tops) t + h * 0.12],
                          ),
                        ),
                      ),
                    ),
                    for (var i = 0; i < 3; i++)
                      if (_appear[i] > 0)
                        _hitBox(i, size, tops[i], h, half),
                    _pullBubble(context, size, tops, h),
                    _handGesture(size, h),
                  ],
                );
              },
            ),
          ),
          _hintAndCandle(context, size),
        ],
      );
    });
  }

  // --- hint, candle, bubble, hand -------------------------------------------

  /// The whisper at the top of the dark and, right under it, the candle that
  /// burns down. Neither is part of a rope and neither takes taps.
  Widget _hintAndCandle(BuildContext context, Size size) {
    final candle = _cfg.candle;
    final anchor = ImageAnchors.instance.wick('candle');
    final candleWidth = candle.heightPx * anchor.width / anchor.height;
    final style = bubbleTextStyle().copyWith(
      // Smaller on a narrow phone, so the block fits between 0.78 and 0.92.
      fontSize: PanelScale(size.width, reference: 390, maxScale: 1.13).px(15),
      color: const Color(0xFFD9FFFA),
      shadows: [
        Shadow(color: HexColors.ghostGlow.withOpacity(0.9), blurRadius: 14),
        const Shadow(color: Colors.black87, blurRadius: 3),
      ],
    );
    final candleX = RopeStage.candleCentreX(size.width, _cfg, candleWidth);
    return Positioned(
      top: size.height * RopeStage.hintTop,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: size.width * 0.8),
              child: AnimatedBuilder(
                animation: _breath,
                builder: (context, child) {
                  final v = Curves.easeInOut.transform(_breath.value);
                  return Opacity(opacity: 0.6 + 0.4 * v, child: child);
                },
                child: Text(
                  YagaRoadTexts.resolve('rope_hint', config: widget.config),
                  key: RopeStage.hintKey,
                  textAlign: TextAlign.center,
                  style: style,
                ),
              ),
            ),
            SizedBox(height: candle.gapPx),
            // The candle keeps clear of every rope line, so it sits a little
            // left of the centre.
            SizedBox(
              width: size.width,
              height: candle.heightPx,
              child: Stack(
                children: [
                  Positioned(
                    left: candleX - candleWidth / 2,
                    top: 0,
                    child: AnimatedBuilder(
                      animation: _frame,
                      builder: (context, _) => CandleTimer(
                        key: RopeStage.candleKey,
                        fraction: (1 - _candleElapsed / _cfg.timerSeconds)
                            .clamp(0.0, 1.0),
                        flicker: _flicker,
                        lit: _candleElapsed < _cfg.timerSeconds,
                        size: candleWidth,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The creature rectangles used to keep a bubble off them.
  List<Rect> _creatureRects(Size size, List<double> tops, double h) {
    final w = h * 0.8;
    return [
      for (var i = 0; i < 3; i++)
        Rect.fromLTWH(_cfg.ropes[i].x * size.width - w / 2, tops[i], w, h),
    ];
  }

  /// The "Pull me!" bubble of the creature whose turn it is: beside it,
  /// never over it or its rope.
  Widget _pullBubble(
      BuildContext context, Size size, List<double> tops, double h) {
    final i = _bubbleRope;
    if (i < 0 || _appear[i] <= 0) return const SizedBox.shrink();
    final rects = _creatureRects(size, tops, h);
    final u = PanelScale(size.width, reference: 390, maxScale: 1.3);
    final rect = placePullBubble(
      screen: size,
      topInset: MediaQuery.of(context).padding.top + TopBar.barHeight,
      bubble: Size(u.px(_pullBubbleSize.width), u.px(_pullBubbleSize.height)),
      index: i,
      creatures: rects,
      ropeXs: [for (final r in _cfg.ropes) r.x * size.width],
      ropeEnds: [for (final t in tops) t + h * 0.12],
      gap: u.px(14),
    );
    if (rect == null) return const SizedBox.shrink();
    final own = rects[i];
    final tip = Offset(
        rect.center.dx > own.center.dx ? own.right + 1 : own.left - 1,
        rect.center.dy.clamp(own.top, own.bottom).toDouble());
    final color = Color(int.tryParse(_cfg.bubbleSpeakerColor) ?? 0xFFD0D0DC);
    return Positioned.fill(
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          key: ValueKey<String>('pull_${_serial}_$i'),
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 150),
          builder: (context, t, child) => Opacity(opacity: t, child: child),
          child: Stack(
            key: RopeStage.pullBubbleKey,
            fit: StackFit.expand,
            children: [
              CustomPaint(painter: _PullBubblePainter(rect, tip, color)),
              if (i == _hintRope) _bubbleSparkle(rect),
              Positioned.fromRect(
                rect: rect,
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: u.px(12)),
                    child: Text(
                      YagaRoadTexts.resolve('creature_pull',
                          config: widget.config),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: bubbleTextStyle()
                          .copyWith(fontSize: u.px(15), height: 1.1),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A tiny twinkling star on the corner of the hinted creature's bubble.
  Widget _bubbleSparkle(Rect rect) {
    final tw = 0.55 + 0.45 * math.sin(_clock * 7);
    return Positioned(
      left: rect.right - 9,
      top: rect.top - 9,
      width: 18,
      height: 18,
      child: CustomPaint(
        key: RopeStage.assistSparkleKey,
        painter: _SparklePainter(tw),
      ),
    );
  }

  /// A semi-transparent glowing hand that takes the middle creature and
  /// slides down with it, once.
  Widget _handGesture(Size size, double h) {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _hand,
          builder: (context, _) {
            final t = _hand.value;
            if (!_hand.isAnimating || t <= 0) return const SizedBox.shrink();
            const maxOpacity = 0.55;
            final fade = t < 0.2
                ? t / 0.2
                : (t > 0.85 ? (1 - t) / 0.15 : 1.0);
            final slide = Curves.easeInOut
                .transform(((t - 0.2) / 0.65).clamp(0.0, 1.0));
            final x = _cfg.ropes[1].x * size.width;
            // From the middle creature down towards the hint.
            final startY = _handFrom * size.height + h * 0.45;
            final endY = size.height * (RopeStage.hintTop - 0.04);
            final y = startY + slide * (endY - startY);
            return CustomPaint(
              key: RopeStage.handKey,
              painter: _HandPainter(
                  at: Offset(x, y),
                  height: h * 0.9,
                  opacity: maxOpacity * fade.clamp(0.0, 1.0)),
            );
          },
        ),
      ),
    );
  }

  /// Top edge of creature [i] in pixels; it slides in from above while it
  /// appears and back out while it leaves.
  double _topOf(int i, double height, double h) {
    final y = _bodies[i].y * height;
    final t = Curves.easeOut.transform(_appear[i].clamp(0.0, 1.0));
    return y - (1 - t) * (y + h);
  }

  /// The creature swings once on its rope (it hangs from the top).
  Widget _wiggled(Widget child) => AnimatedBuilder(
        animation: _wiggle,
        child: child,
        builder: (context, child) {
          final t = _wiggle.value;
          final a = math.sin(t * math.pi * 3) *
              (1 - t) *
              _cfg.assist.wiggleDeg *
              math.pi /
              180;
          return Transform.rotate(
              angle: a, alignment: Alignment.topCenter, child: child);
        },
      );

  /// A faint warm glow behind the hinted creature; it pulses when strong.
  Widget _assistGlow(int i) {
    final a = _cfg.assist;
    final strong = _hintLevel == RopeHintLevel.strong;
    final pulse = strong
        ? 0.5 + 0.5 * math.sin(_clock * 2 * math.pi / a.pulseSec)
        : 1.0;
    final base = strong ? a.strongGlow : a.softGlow;
    final opacity = base * (strong ? 0.35 + 0.65 * pulse : 1.0) *
        Curves.easeOut.transform(_appear[i].clamp(0.0, 1.0));
    return DecoratedBox(
      key: RopeStage.assistGlowKey,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [
          const Color(0xFFFFC46B).withOpacity(opacity.clamp(0.0, 1.0)),
          const Color(0xFFFFC46B).withOpacity(0),
        ]),
      ),
    );
  }

  Widget _hitBox(int i, Size size, double top, double h, double half) {
    final x = _cfg.ropes[i].x * size.width;
    final bottom = math.max(0.0, top + h);
    return Positioned(
      key: ValueKey<String>('rope_$i'),
      left: x - half,
      top: 0,
      width: half * 2,
      height: bottom,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _down(i, e),
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (i == _hintRope)
              Positioned(
                left: half - h * 0.9,
                top: top - h * 0.2,
                width: h * 1.8,
                height: h * 1.8,
                child: IgnorePointer(child: _assistGlow(i)),
              ),
            Positioned(
              left: half - h / 2,
              top: top,
              width: h,
              height: h,
              child: IgnorePointer(
                child: i == _hintRope
                    ? _wiggled(KeyedSubtree(
                        key: ValueKey<Creature>(_assign[i]),
                        child: _creature(_assign[i], h),
                      ))
                    : KeyedSubtree(
                        key: ValueKey<Creature>(_assign[i]),
                        child: _creature(_assign[i], h),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RopePainter extends CustomPainter {
  const _RopePainter({required this.xs, required this.ends});

  final List<double> xs;
  final List<double> ends;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF8A6A47)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < xs.length; i++) {
      if (ends[i] <= 0) continue;
      canvas.drawLine(Offset(xs[i], 0), Offset(xs[i], ends[i]), paint);
    }
  }

  @override
  bool shouldRepaint(_RopePainter old) => true;
}

class _PullBubblePainter extends CustomPainter {
  const _PullBubblePainter(this.rect, this.tip, this.color);

  final Rect rect;
  final Offset tip;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = bubblePath(rect, tip);
    canvas.drawPath(path, Paint()..color = const Color(0xCC141828));
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.20),
            Colors.black.withOpacity(0.20),
          ],
        ).createShader(rect),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..color = color.withOpacity(0.95),
    );
  }

  @override
  bool shouldRepaint(_PullBubblePainter old) =>
      old.rect != rect || old.tip != tip || old.color != color;
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter(this.strength);

  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 * strength;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r);
    canvas.drawPath(
        path, Paint()..color = const Color(0xFFFFE9A8).withOpacity(0.9));
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.strength != strength;
}

class _HandPainter extends CustomPainter {
  const _HandPainter(
      {required this.at, required this.height, required this.opacity});

  final Offset at;
  final double height;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    paintGlowHand(canvas,
        center: at, height: height, rotation: 0, opacity: opacity);
  }

  @override
  bool shouldRepaint(_HandPainter old) =>
      old.at != at || old.height != height || old.opacity != opacity;
}
