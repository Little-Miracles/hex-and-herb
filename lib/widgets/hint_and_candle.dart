import 'package:flutter/material.dart' hide Text;

import '../data/image_anchors.dart';
import '../theme.dart';
import 'candle_timer.dart';
import 'story_bubble.dart' show bubbleTextStyle;
import 'tr_text.dart';

/// Lets the screen start, freeze and read the candle of a [HintAndCandle].
class CandleControl {
  _HintAndCandleState? _state;

  /// Burns the candle again from full.
  void restart() => _state?._restart();

  /// Freezes the candle where it is (no time-up call).
  void stop() => _state?._controller.stop();

  /// True while the flame is burning down.
  bool get running => _state?._controller.isAnimating ?? false;

  /// 1 = full candle, 0 = burnt down.
  double get remaining => 1 - (_state?._controller.value ?? 0);
}

/// The bottom block of the star space: the hint text and, right under it, the
/// candle that burns down in [seconds]. Same look as the rope stage of the
/// Yaga road. It never takes taps.
///
/// The parent measures and places both parts (see `StarLayout`) and passes
/// the rectangles; this widget must sit directly in a screen-sized stack.
class HintAndCandle extends StatefulWidget {
  const HintAndCandle({
    super.key,
    required this.text,
    required this.seconds,
    required this.hintRect,
    required this.candleRect,
    required this.onTimeUp,
    this.control,
    this.autoStart = true,
  });

  /// English source of the hint; translated on the fly.
  final String text;

  /// How long the candle burns.
  final double seconds;
  final Rect hintRect;
  final Rect candleRect;

  /// Called once when the candle is burnt down.
  final VoidCallback onTimeUp;
  final CandleControl? control;

  /// False: the candle waits for [CandleControl.restart].
  final bool autoStart;

  static const Key hintKey = Key('gate_hint');
  static const Key candleKey = Key('gate_candle');

  /// Width of the candle picture for a candle [heightPx] tall.
  static double candleWidth(num heightPx) {
    final a = ImageAnchors.instance.wick('candle');
    return heightPx * a.width / a.height;
  }

  /// The hint style for a screen [width] (smaller on a narrow phone).
  static TextStyle hintStyle(double width) => bubbleTextStyle().copyWith(
        fontSize: (width / 390 * 15).clamp(14.0, 17.0),
        color: const Color(0xFFD9FFFA),
        shadows: [
          Shadow(color: HexColors.ghostGlow.withOpacity(0.9), blurRadius: 14),
          const Shadow(color: Colors.black87, blurRadius: 3),
        ],
      );

  @override
  State<HintAndCandle> createState() => _HintAndCandleState();
}

class _HintAndCandleState extends State<HintAndCandle>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _flicker;

  @override
  void initState() {
    super.initState();
    widget.control?._state = this;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (widget.seconds * 1000).round()),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) widget.onTimeUp();
      });
    _flicker = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    if (widget.autoStart) _controller.forward();
  }

  @override
  void didUpdateWidget(HintAndCandle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.control != widget.control) {
      oldWidget.control?._state = null;
      widget.control?._state = this;
    }
  }

  @override
  void dispose() {
    widget.control?._state = null;
    _controller.dispose();
    _flicker.dispose();
    super.dispose();
  }

  void _restart() {
    if (mounted) _controller.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.hintRect;
    final c = widget.candleRect;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fromRect(
          rect: r,
          child: IgnorePointer(
            child: Align(
              alignment: Alignment.topCenter,
              child: Text(
                widget.text,
                key: HintAndCandle.hintKey,
                textAlign: TextAlign.center,
                style: HintAndCandle.hintStyle(
                    MediaQuery.of(context).size.width),
              ),
            ),
          ),
        ),
        Positioned.fromRect(
          rect: c,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => CandleTimer(
                key: HintAndCandle.candleKey,
                fraction: 1 - _controller.value,
                flicker: _flicker,
                lit: _controller.value < 1,
                size: c.width,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
