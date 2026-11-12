import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/scheduler.dart';

import '../data/scene_data.dart';
import '../data/wizard_road_config.dart';
import '../data/wizard_road_texts.dart';
import '../game/language_state.dart';
import '../game/round_logic.dart';
import '../game/star_layout.dart';
import '../services/translation_service.dart';
import 'gate_window.dart';
import 'hint_and_candle.dart';
import 'top_bar.dart';
import 'tr_text.dart';

/// Lets the screen read where things are and run the two outcome animations.
class GateStageController {
  _GateStageState? _state;

  /// Hold areas of the three gates (stage coordinates).
  List<Rect> get hitRects => _state?._layout?.hits ?? const [];

  /// Everything a bubble must keep off: hold areas, hint block and candle.
  List<Rect> get avoidRects {
    final l = _state?._layout;
    if (l == null) return const [];
    return [...l.hits, l.hint, l.candle];
  }

  /// The arch of gate [index].
  Rect? gateRect(int index) => _state?._layout?.gates[index];

  /// The window opens wide and its light grows, in the gate's own colour.
  /// Completes when done.
  Future<void> openWide(int index, int ms) =>
      _state?._startFx(1, index, ms, 0) ?? Future<void>.value();

  /// The window cracks with light, then goes dark. Completes when done.
  Future<void> crackAndDarken(int index, int crackMs, int darkMs) =>
      _state?._startFx(2, index, crackMs, darkMs) ?? Future<void>.value();
}

enum _Step { appearing, playing, flickering, gap, finished }

/// The three gate windows of the star space with all pointer handling: the
/// hold fills a gate in steps, the glow follows the finger, and the candle
/// counts the Round down. Game rules live in [RoundLogic]; this widget only
/// draws, feeds it elapsed time and reports what happened.
///
/// It fills its parent (the whole screen). Positions come from [StarLayout]
/// and the config; nothing here is a number of the story.
class GateStage extends StatefulWidget {
  const GateStage({
    super.key,
    required this.config,
    required this.round,
    required this.onRightGate,
    required this.onWrongGate,
    this.onEarlyRelease,
    this.onHoldStart,
    this.onTimeout,
    this.onAppeared,
    this.controller,
  });

  final WizardRoadConfig config;
  final RoundLogic round;

  /// A hold on the right gate reached 100%.
  final ValueChanged<Gate> onRightGate;

  /// A hold on a wrong gate reached 100% (the point is already taken).
  final ValueChanged<Gate> onWrongGate;

  /// A hold ended before 100% (finger up, cancel or left the window). The
  /// rect is the gate's arch, for placing a hint bubble.
  final void Function(Gate gate, Rect gateRect)? onEarlyRelease;

  /// A new hold started.
  final ValueChanged<Gate>? onHoldStart;

  /// The candle ran out; the Round was reshuffled and the gates flicker out.
  final VoidCallback? onTimeout;

  /// All three gates are shown, the Round and the candle have started.
  final VoidCallback? onAppeared;
  final GateStageController? controller;

  static Key gateKey(int i) => Key('gate_window_$i');
  static Key hitKey(int i) => Key('gate_hit_$i');

  /// The one line of text above the gates.
  static const Key clueKey = Key('gates_clue');

  @override
  State<GateStage> createState() => _GateStageState();
}

class _GateStageState extends State<GateStage> with TickerProviderStateMixin {
  late final Ticker _ticker;
  late final AnimationController _shimmer;
  final CandleControl _candle = CandleControl();
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);

  Duration _last = Duration.zero;
  double _now = 0; // seconds since the stage began

  // Timeline of the gates.
  _Step _step = _Step.appearing;
  double _stepStart = 0;
  final List<double> _opacity = [0, 0, 0];
  bool _busy = true; // input closed

  // The hold.
  int? _pointer;
  int _heldIndex = -1;
  int _holdUs = 0;
  Offset _glowAt = Offset.zero;
  double _glowReleasedAt = -1;
  int _glowPercent = 0;
  int _glowGate = 0;

  // One outcome animation at a time.
  int _fxKind = 0; // 0 none, 1 open wide, 2 crack then dark
  int _fxIndex = -1;
  double _fxStart = 0;
  int _fxMs1 = 0;
  int _fxMs2 = 0;
  Completer<void>? _fxDone;

  StarLayoutResult? _layout;

  WizardRoadConfig get _cfg => widget.config;
  StarSpaceCfg get _star => _cfg.starSpace;
  HoldCfg get _hold => _cfg.hold;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didUpdateWidget(GateStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._state = null;
      widget.controller?._state = this;
    }
  }

  @override
  void dispose() {
    widget.controller?._state = null;
    _ticker.dispose();
    _shimmer.dispose();
    _frame.dispose();
    final done = _fxDone;
    _fxDone = null;
    if (done != null && !done.isCompleted) done.complete();
    super.dispose();
  }

  // --- time -----------------------------------------------------------------

  void _onTick(Duration elapsed) {
    final dtUs = (elapsed - _last).inMicroseconds;
    _last = elapsed;
    _now = elapsed.inMicroseconds / 1e6;

    if (_pointer != null && dtUs > 0) {
      _holdUs += dtUs;
      final ms = _holdUs ~/ 1000;
      _holdUs -= ms * 1000;
      if (ms > 0) _feedHold(ms);
    }
    _tickTimeline();
    _tickFx();
    _frame.value++;
  }

  void _feedHold(int ms) {
    final gate = Gate.values[_heldIndex];
    switch (widget.round.tick(ms)) {
      case HoldEvent.none:
      case HoldEvent.stepped:
        _glowPercent = widget.round.percent;
      case HoldEvent.completedRight:
        _endHold(done: true);
        widget.onRightGate(gate);
      case HoldEvent.completedWrong:
        _endHold(done: true);
        widget.onWrongGate(gate);
    }
  }

  void _tickTimeline() {
    final since = (_now - _stepStart) * 1000;
    switch (_step) {
      case _Step.appearing:
        final gap = _star.appearGapMs;
        final fade = _star.appearFadeMs;
        for (var k = 0; k < 3; k++) {
          _opacity[k] = ((since - k * gap) / fade).clamp(0.0, 1.0);
        }
        if (_opacity[2] >= 1) _gatesAppeared();
      case _Step.flickering:
        final total = _star.flickerOutMs;
        final p = (since / total).clamp(0.0, 1.0);
        for (var k = 0; k < 3; k++) {
          // A decaying, uneven blink; each gate has its own rhythm.
          final blink = 0.5 + 0.5 * math.sin(since / 40 + k * 2.1);
          _opacity[k] = ((1 - p) * blink).clamp(0.0, 1.0);
        }
        if (p >= 1) {
          for (var k = 0; k < 3; k++) {
            _opacity[k] = 0;
          }
          _step = _Step.gap;
          _stepStart = _now;
        }
      case _Step.gap:
        if (since >= _star.reshuffleGapMs) {
          _step = _Step.appearing;
          _stepStart = _now;
        }
      case _Step.playing:
      case _Step.finished:
        break;
    }
  }

  void _gatesAppeared() {
    _step = _Step.playing;
    _stepStart = _now;
    if (widget.round.phase == GatePhase.idle) widget.round.startRound();
    _busy = widget.round.phase != GatePhase.running;
    _candle.restart();
    widget.onAppeared?.call();
  }

  void _onCandleDone() {
    if (_step != _Step.playing || _busy) return;
    _busy = true;
    // Cancels any hold; the same gates come back, nothing is drawn.
    widget.round.timeout();
    if (_pointer != null) _endHold(done: false);
    _step = _Step.flickering;
    _stepStart = _now;
    widget.onTimeout?.call();
  }

  // --- outcome animations ---------------------------------------------------

  Future<void> _startFx(int kind, int index, int ms1, int ms2) {
    _fxKind = kind;
    _fxIndex = index;
    _fxStart = _now;
    _fxMs1 = ms1;
    _fxMs2 = ms2;
    final c = Completer<void>();
    _fxDone = c;
    return c.future;
  }

  void _tickFx() {
    if (_fxKind == 0) return;
    final ms = (_now - _fxStart) * 1000;
    final end = _fxKind == 1 ? _fxMs1 : _fxMs1 + _fxMs2;
    if (ms >= end) {
      final done = _fxDone;
      _fxDone = null;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  // --- pointer handling -----------------------------------------------------

  void _down(int i, PointerDownEvent e, Rect hit) {
    if (_busy || _pointer != null || _step != _Step.playing) return;
    if (!widget.round.press(Gate.values[i])) return;
    _pointer = e.pointer;
    _heldIndex = i;
    _holdUs = 0;
    _glowReleasedAt = -1;
    _glowPercent = 0;
    _glowGate = i;
    _glowAt = e.localPosition + hit.topLeft;
    widget.onHoldStart?.call(Gate.values[i]);
    _frame.value++;
  }

  void _move(int i, PointerMoveEvent e, Rect hit) {
    if (e.pointer != _pointer) return;
    final local = e.localPosition + hit.topLeft;
    if (!hit.contains(local)) {
      _early(i);
      return;
    }
    _glowAt = local;
  }

  void _up(int i, PointerEvent e) {
    if (e.pointer != _pointer) return;
    _early(i);
  }

  /// Finger up, cancel or left the window before 100%.
  void _early(int i) {
    widget.round.release();
    _endHold(done: false);
    final rect = _layout?.gates[i];
    if (rect != null) widget.onEarlyRelease?.call(Gate.values[i], rect);
  }

  void _endHold({required bool done}) {
    _pointer = null;
    _glowReleasedAt = _now;
    if (done) {
      _busy = true;
      _step = _Step.finished;
      _candle.stop();
    }
    _frame.value++;
  }

  // --- drawing --------------------------------------------------------------

  double _glowOpacity() {
    if (_pointer != null) return 1;
    if (_glowReleasedAt < 0) return 0;
    final fade = math.max(1, _hold.glowFadeOutMs);
    return (1 - (_now - _glowReleasedAt) * 1000 / fade).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context).language.code;
    return ValueListenableBuilder<int>(
      valueListenable: TranslationService.instance.revision,
      builder: (context, _, __) => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        final layoutName =
            sceneLayoutFor(size.width / size.height).name; // same as kRoadLayouts
        final star = _star;
        final hintEn = WizardRoadTexts.resolve('star_hint', config: _cfg);
        final hintShown =
            lang == 'en' ? hintEn : TranslationService.instance.t(hintEn, lang);
        final painter = TextPainter(
          text: TextSpan(
              text: hintShown, style: HintAndCandle.hintStyle(size.width)),
          textDirection: TextDirection.ltr,
          textScaleFactor: MediaQuery.textScaleFactorOf(context),
        )..layout(maxWidth: size.width * 0.8);
        final clueEn = WizardRoadTexts.resolve('gates_clue', config: _cfg);
        final clueShown =
            lang == 'en' ? clueEn : TranslationService.instance.t(clueEn, lang);
        final cluePainter = TextPainter(
          text: TextSpan(
              text: clueShown, style: HintAndCandle.hintStyle(size.width)),
          textDirection: TextDirection.ltr,
          textScaleFactor: MediaQuery.textScaleFactorOf(context),
        )..layout(maxWidth: size.width * 0.8);
        final candleW = HintAndCandle.candleWidth(star.candleHeightPx);
        final layout = StarLayout.compute(
          screen: size,
          topInset: MediaQuery.of(context).padding.top + TopBar.barHeight,
          cfg: star.layout(layoutName),
          hintTop: star.hintTop,
          wordHeight: 28,
          hintHeight: painter.height,
          candleWidth: candleW,
          candleHeight: star.candleHeightPx.toDouble(),
          candleGap: star.candleGapPx.toDouble(),
          clueHeight: cluePainter.height,
        );
        _layout = layout;
        final gates = star.gates;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: layout.clue,
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Text(
                    clueEn,
                    key: GateStage.clueKey,
                    textAlign: TextAlign.center,
                    style: HintAndCandle.hintStyle(size.width),
                  ),
                ),
              ),
            ),
            // Gates, words and the glow redraw every frame.
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _frame,
                builder: (context, _) => Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var i = 0; i < 3; i++)
                      _gate(i, layout, Color(gates[i].color)),
                    for (var i = 0; i < 3; i++)
                      Positioned.fromRect(
                        rect: layout.words[i],
                        child: Opacity(
                          opacity: _opacity[i].clamp(0.0, 1.0),
                          child: GateWord(
                            word: WizardRoadTexts.resolve(gates[i].word,
                                config: _cfg),
                            color: Color(gates[i].color),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _GlowPainter(
                            at: _glowAt,
                            radius: holdGlowRadius(
                                  _glowPercent,
                                  minR: _hold.glowMinRadius,
                                  maxR: _hold.glowMaxRadius,
                                ) *
                                size.height,
                            color: Color(gates[_glowGate].color),
                            opacity: _glowOpacity(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            HintAndCandle(
              text: hintEn,
              seconds: star.candleSeconds.toDouble(),
              hintRect: layout.hint,
              candleRect: layout.candle,
              onTimeUp: _onCandleDone,
              control: _candle,
              autoStart: false,
            ),
            // Hold areas on top, so a press is always received.
            for (var i = 0; i < 3; i++)
              Positioned.fromRect(
                rect: layout.hits[i],
                child: Listener(
                  key: GateStage.hitKey(i),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => _down(i, e, layout.hits[i]),
                  onPointerMove: (e) => _move(i, e, layout.hits[i]),
                  onPointerUp: (e) => _up(i, e),
                  onPointerCancel: (e) => _up(i, e),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _gate(int i, StarLayoutResult layout, Color color) {
    final round = widget.round;
    final isHeld = round.held == Gate.values[i];
    final brightness = gateBrightness(
      isHeld ? round.percent : 0,
      base: _hold.brightnessBase,
      peak: _hold.brightnessPeak,
    );
    var look = GateLook.normal;
    var crack = 0.0;
    var scale = 1.0;
    if (_fxKind != 0 && _fxIndex == i) {
      final ms = (_now - _fxStart) * 1000;
      if (_fxKind == 1) {
        final p = (ms / math.max(1, _fxMs1)).clamp(0.0, 1.0);
        // The light stays the gate's own colour; it only grows.
        scale = 1 + 0.4 * p;
      } else if (ms < _fxMs1) {
        look = GateLook.cracked;
        crack = ms / math.max(1, _fxMs1);
      } else {
        look = GateLook.dark;
      }
    }
    return Positioned.fromRect(
      rect: layout.gates[i],
      child: Transform.scale(
        scale: scale,
        child: GateWindow(
          key: GateStage.gateKey(i),
          color: color,
          clock: _shimmer,
          phase: i / 3,
          brightness: brightness,
          percent: isHeld ? round.percent : null,
          opacity: _opacity[i],
          look: look,
          crack: crack,
          hinted: round.starHintOn && round.gateMap[Gate.values[i]] == GateDestination.wizard,
        ),
      ),
    );
  }
}

/// The soft glow under the finger.
class _GlowPainter extends CustomPainter {
  const _GlowPainter({
    required this.at,
    required this.radius,
    required this.color,
    required this.opacity,
  });

  final Offset at;
  final double radius;
  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0 || radius <= 0) return;
    final rect = Rect.fromCircle(center: at, radius: radius);
    canvas.drawCircle(
      at,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withOpacity(0.55 * opacity),
            color.withOpacity(0.4 * opacity),
            color.withOpacity(0),
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) =>
      oldDelegate.at != at ||
      oldDelegate.radius != radius ||
      oldDelegate.color != color ||
      oldDelegate.opacity != opacity;
}
