import 'dart:math';

import 'package:flutter/material.dart' hide Text;

import '../data/yaga_road_config.dart';
import '../data/yaga_road_texts.dart';
import '../game/road_plans.dart';
import '../theme.dart';
import 'bevel_button.dart';
import 'cover_frames.dart';
import 'lightning_painter.dart';
import 'placeholder_asset.dart';

/// Lets one button action run; every later tap is ignored until [reset].
/// Pure Dart, so it is easy to test.
class WizardBusyGuard {
  bool _busy = false;

  bool get busy => _busy;

  /// True for the first call only (until [reset]).
  bool tryAct() {
    if (_busy) return false;
    _busy = true;
    return true;
  }

  void reset() => _busy = false;
}

/// Shake offset of [strike] at [ms] after the strike started. At most
/// [Strike.shakeAmplitudePx] (never above 12) on each axis, fading out, and
/// exactly zero once the shake is over.
Offset wizardShakeOffset(Strike strike, int ms) {
  if (ms < 0 || ms >= strike.shakeMs || strike.shakeMs <= 0) return Offset.zero;
  final p = ms / strike.shakeMs;
  final amp = min(strike.shakeAmplitudePx, 12.0) * (1 - p);
  return Offset(amp * sin(p * pi * 9), amp * 0.6 * sin(p * pi * 13 + 1));
}

/// The Wizard's road: backdrop, small life on the balcony, three buttons and
/// the anger sequence (lightning, shake, whirl, flash).
///
/// API for the screen:
/// - [showButtons] shows the three buttons (after the apprentice has spoken).
/// - [onGoOn], [onCrossroads], [onBackToYaga] fire once; later taps are
///   ignored. Call [WizardViewState.resetButtons] to allow a new choice.
/// - [WizardViewState.startAnger] runs the lightning plan. [onStrike] fires
///   at each strike (play the thunder), [onWhirlStart] when the whirl starts
///   (take the point away), [onAngerDone] when the whirl has ended.
class WizardView extends StatefulWidget {
  const WizardView({
    super.key,
    required this.config,
    required this.onGoOn,
    required this.onCrossroads,
    required this.onBackToYaga,
    this.showButtons = false,
    this.onStrike,
    this.onWhirlStart,
    this.onAngerDone,
    this.random,
  });

  final WizardRoadCfg config;
  final bool showButtons;
  final VoidCallback onGoOn;
  final VoidCallback onCrossroads;
  final VoidCallback onBackToYaga;
  final void Function(int index, Strike strike)? onStrike;
  final VoidCallback? onWhirlStart;
  final VoidCallback? onAngerDone;
  final Random? random;

  /// The white flash of one strike (only while a strike is on).
  static const Key flashKey = Key('wizard_flash');

  /// The dark swirl after the last strike.
  static const Key swirlKey = Key('wizard_swirl');

  @override
  State<WizardView> createState() => WizardViewState();
}

class WizardViewState extends State<WizardView> with TickerProviderStateMixin {
  late final AnimationController _life;
  late final AnimationController _seq;
  late final AnimationController _whirl;
  final WizardBusyGuard _guard = WizardBusyGuard();

  LightningPlan? _plan;
  int _totalMs = 1;
  int _fired = -1;
  bool _whirlStarted = false;

  @override
  void initState() {
    super.initState();
    _life = AnimationController(vsync: this, duration: const Duration(seconds: 9))
      ..repeat();
    _seq = AnimationController(vsync: this)..addListener(_onSeqTick);
    _whirl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.config.whirlMs),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) {
          widget.onAngerDone?.call();
        }
      });
  }

  @override
  void dispose() {
    _life.dispose();
    _seq.dispose();
    _whirl.dispose();
    super.dispose();
  }

  /// Allows the buttons to act again.
  void resetButtons() => setState(_guard.reset);

  /// Runs the lightning sequence, then the whirl. Runs once.
  void startAnger() {
    if (_plan != null) return;
    final plan = LightningPlan.make(
        widget.random ?? Random(), widget.config.lightning);
    _plan = plan;
    if (plan.strikes.isEmpty) {
      _startWhirl();
      return;
    }
    var end = 0;
    for (final s in plan.strikes) {
      end = max(end, s.startMs + max(s.flashMs, s.shakeMs));
    }
    _totalMs = max(end, 1);
    _seq.duration = Duration(milliseconds: _totalMs);
    _seq.forward(from: 0);
    setState(() {});
  }

  void _onSeqTick() {
    final plan = _plan;
    if (plan == null) return;
    final ms = _seq.value * _totalMs;
    for (var i = _fired + 1; i < plan.strikes.length; i++) {
      if (ms < plan.strikes[i].startMs) break;
      _fired = i;
      widget.onStrike?.call(i, plan.strikes[i]);
    }
    if (_seq.isCompleted) _startWhirl();
  }

  void _startWhirl() {
    if (_whirlStarted || !mounted) return;
    _whirlStarted = true;
    widget.onWhirlStart?.call();
    _whirl.forward(from: 0);
  }

  void _act(VoidCallback cb) {
    if (_plan != null || !_guard.tryAct()) return;
    setState(() {});
    cb();
  }

  /// Index of the strike whose flash is on at [ms], or -1.
  int _flashIndex(LightningPlan plan, int ms) {
    for (var i = 0; i < plan.strikes.length; i++) {
      final s = plan.strikes[i];
      if (ms >= s.startMs && ms < s.startMs + s.flashMs) return i;
    }
    return -1;
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: cfg.fadeMs),
      builder: (context, fade, child) => Opacity(opacity: fade, child: child),
      child: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        return AnimatedBuilder(
          animation: Listenable.merge([_life, _seq, _whirl]),
          builder: (context, _) => _stage(size),
        );
      }),
    );
  }

  Widget _stage(Size size) {
    final cfg = widget.config;
    final plan = _plan;
    final ms = (_seq.value * _totalMs).round();
    final running = plan != null && _seq.isAnimating;

    var darken = 0.0;
    var shake = Offset.zero;
    var flash = -1;
    if (plan != null && plan.strikes.isNotEmpty) {
      if (_seq.isAnimating || _whirl.isAnimating || _whirl.isCompleted) {
        // Dark from the first strike on; darkest during a flash.
        flash = running ? _flashIndex(plan, ms) : -1;
        darken = cfg.lightning.darken * (flash >= 0 ? 1.0 : 0.6);
      }
      if (running) {
        for (final s in plan.strikes) {
          shake += wizardShakeOffset(s, ms - s.startMs);
        }
      }
    }

    final w = _whirl.value;
    final spin = Curves.easeIn.transform(w) * 2 * pi * 1.5;
    final scale = 1 - 0.55 * Curves.easeIn.transform(w);

    final strike = flash >= 0 ? plan!.strikes[flash] : null;
    final map = CoverMapper(size);
    final clouds = map.toScreen(cfg.clouds.x, cfg.clouds.y);

    Widget content = Stack(
      fit: StackFit.expand,
      children: [
        _background(cfg),
        IgnorePointer(
          child: CustomPaint(
            painter: _BalconyLifePainter.BalconyLifePainter(
              t: _life.value,
              balcony: map.toScreen(cfg.balcony.x, cfg.balcony.y),
              unit: map.side,
            ),
          ),
        ),
        if (darken > 0)
          IgnorePointer(
            child: ColoredBox(color: Colors.black.withOpacity(darken)),
          ),
        if (strike != null)
          // A short white flash, never a white sheet.
          IgnorePointer(
            child: ColoredBox(
              key: WizardView.flashKey,
              color: Colors.white.withOpacity(cfg.lightning.flashOpacity *
                  (1 -
                      ((ms - strike.startMs) / strike.flashMs)
                          .clamp(0.0, 1.0))),
            ),
          ),
        if (strike != null)
          IgnorePointer(
            child: CustomPaint(
              painter: LightningPainter(
                seed: strike.seed,
                from: clouds,
                to: Offset(
                  clouds.dx +
                      (Random(strike.seed).nextDouble() - 0.5) *
                          map.side *
                          0.25,
                  size.height * 0.78,
                ),
                opacity: 1 -
                    0.5 *
                        ((ms - strike.startMs) / strike.flashMs)
                            .clamp(0.0, 1.0),
              ),
            ),
          ),
      ],
    );

    content = Transform.translate(
      offset: shake,
      child: Transform.rotate(
        angle: spin,
        child: Transform.scale(scale: scale, child: content),
      ),
    );

    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          content,
          // After the last strike: dark-blue mist closes in from the edges,
          // turns, and ends in black.
          if (w > 0)
            IgnorePointer(
              child: CustomPaint(
                key: WizardView.swirlKey,
                size: Size.infinite,
                painter: SwirlPainter(progress: w),
              ),
            ),
          if (widget.showButtons && plan == null) _buttons(size),
        ],
      ),
    );
  }

  Widget _background(WizardRoadCfg cfg) => Image.asset(
        cfg.backdrop,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => PlaceholderWidget(
          label: cfg.backdrop.split('/').last,
          color: const Color(0xFF1B2140),
        ),
      );

  Widget _buttons(Size size) {
    final narrow = size.width < 600;
    final items = <Widget>[
      _button(YagaRoadTexts.resolve('btn_go_on'), widget.onGoOn),
      _button(YagaRoadTexts.resolve('btn_crossroads'), widget.onCrossroads),
      _button(YagaRoadTexts.resolve('btn_back_yaga'), widget.onBackToYaga),
    ];
    // Upper third; the thin top bar stays free above.
    return Positioned(
      left: 12,
      right: 12,
      top: size.height * 0.14,
      child: Center(
        child: narrow
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final b in items)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: b),
                ],
              )
            : Wrap(
                alignment: WrapAlignment.center,
                spacing: 14,
                runSpacing: 10,
                children: items,
              ),
      ),
    );
  }

  Widget _button(String label, VoidCallback cb) => ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        child: BevelButton(label: label, onPressed: () => _act(cb)),
      );
}

/// Small balcony life drawn in code: a flickering lantern and two bats
/// circling slowly.
class _BalconyLifePainter extends CustomPainter {
  const _BalconyLifePainter.BalconyLifePainter(
      {required this.t, required this.balcony, required this.unit});

  final double t;
  final Offset balcony;
  final double unit;

  @override
  void paint(Canvas canvas, Size size) {
    final flicker = 0.75 + 0.25 * sin(t * 2 * pi * 9) * sin(t * 2 * pi * 4);
    final lantern = balcony + Offset(-unit * 0.02, unit * 0.01);
    canvas.drawCircle(
      lantern,
      unit * 0.035,
      Paint()..color = const Color(0xFFFFC857).withOpacity(0.25 * flicker),
    );
    canvas.drawCircle(
      lantern,
      unit * 0.008,
      Paint()..color = const Color(0xFFFFE9A8).withOpacity(0.9 * flicker),
    );

    final wing = Paint()..color = const Color(0xFF14101F);
    for (var i = 0; i < 2; i++) {
      final a = t * 2 * pi * (i == 0 ? 1 : -1) + i * pi;
      final c = balcony + Offset(unit * 0.02, -unit * 0.07);
      final p = c + Offset(cos(a) * unit * (0.07 + 0.02 * i), sin(a) * unit * 0.03);
      final flap = sin(t * 2 * pi * 40 + i) * 0.5 + 0.5;
      final s = unit * 0.012;
      final path = Path()
        ..moveTo(p.dx, p.dy)
        ..quadraticBezierTo(p.dx - s * 2, p.dy - s * (1 + flap * 2), p.dx - s * 3, p.dy)
        ..quadraticBezierTo(p.dx - s * 1.5, p.dy + s * 0.5, p.dx, p.dy + s * 0.8)
        ..quadraticBezierTo(p.dx + s * 1.5, p.dy + s * 0.5, p.dx + s * 3, p.dy)
        ..quadraticBezierTo(p.dx + s * 2, p.dy - s * (1 + flap * 2), p.dx, p.dy);
      canvas.drawPath(path, wing);
    }
  }

  @override
  bool shouldRepaint(_BalconyLifePainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.balcony != balcony ||
      oldDelegate.unit != unit;
}

/// Rotating dark-blue mist that closes in from the edges until the screen is
/// black ([progress] 0..1). It is never white.
class SwirlPainter extends CustomPainter {
  const SwirlPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final p = progress.clamp(0.0, 1.0);
    if (p <= 0 || size.isEmpty) return;
    final centre = size.center(Offset.zero);
    final maxR = sqrt(size.width * size.width + size.height * size.height) / 2;
    final ease = Curves.easeIn.transform(p);
    // The clear hole in the middle shrinks to nothing.
    final hole = (1 - ease).clamp(0.0, 1.0);
    final edge = Color.lerp(HexColors.swirlBlue, Colors.black, ease)!;
    final rect = Rect.fromCircle(center: centre, radius: maxR);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          colors: [
            edge.withOpacity(0),
            edge.withOpacity(0),
            edge.withOpacity(0.9),
            edge,
          ],
          stops: [0, hole * 0.8, (hole * 0.8 + 0.3).clamp(0.0, 0.95), 1],
        ).createShader(rect),
    );
    // Turning arms of lighter mist along the closing edge.
    final turn = ease * 2 * pi * 1.5;
    final arm = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = maxR * 0.14
      ..color = const Color(0xFF2A3A6A).withOpacity(0.55 * (1 - ease))
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, maxR * 0.05);
    final r = maxR * (0.15 + 0.8 * hole);
    for (var k = 0; k < 4; k++) {
      canvas.drawArc(Rect.fromCircle(center: centre, radius: r),
          turn + k * pi / 2, 1.1, false, arm);
    }
    if (p >= 1) {
      canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);
    }
  }

  @override
  bool shouldRepaint(SwirlPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
