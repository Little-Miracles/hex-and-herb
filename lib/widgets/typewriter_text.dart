import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Default typing speed: ~35 characters per second, inside both the 10-60 and
/// the tighter 20-60 cps ranges required for English and translated text.
const double kTypewriterCps = 35.0;

/// Handle the parent holds to control a [TypewriterText].
///
/// Attach it by passing the instance to [TypewriterText.controller]; the widget
/// binds itself on mount and unbinds on dispose (same pattern as
/// [ScrollController]).
class TypewriterController {
  _TypewriterTextState? _state;

  void _attach(_TypewriterTextState state) => _state = state;
  void _detach(_TypewriterTextState state) {
    if (_state == state) _state = null;
  }

  /// Reveal the whole text at once and fire `onFinished` (tap-to-complete).
  void completeNow() => _state?._completeNow();

  /// Replace the whole displayed text, shown in full immediately. Used when a
  /// translation arrives after the English text has already been typed.
  void swapTo(String newText) => _state?._swapTo(newText);
}

/// Reveals [text] letter by letter at a fixed [charsPerSecond].
///
/// Uses a [Ticker] (like `FrameAnimationWidget`) to compute the visible length
/// from elapsed time, so the reveal stays smooth and frame-rate independent.
/// When every character is shown the ticker stops and [onFinished] fires once.
///
/// The parent can pass a [controller] to call `completeNow()` (reveal all at
/// once) or `swapTo(newText)` (replace the whole text, e.g. when a translation
/// arrives later). The displayed string always ends equal to the full target.
class TypewriterText extends StatefulWidget {
  const TypewriterText({
    super.key,
    required this.text,
    this.charsPerSecond = kTypewriterCps,
    this.controller,
    this.style,
    this.textAlign,
    this.onFinished,
  }) : assert(charsPerSecond > 0, 'charsPerSecond must be positive');

  /// Target full string (English or translated).
  final String text;

  /// Reveal speed in characters per second (10..60).
  final double charsPerSecond;

  final TypewriterController? controller;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// Called once when the full text has been revealed.
  final VoidCallback? onFinished;

  @override
  State<TypewriterText> createState() => _TypewriterTextState();
}

class _TypewriterTextState extends State<TypewriterText>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  late String _target;    // text currently being revealed
  int  _visible = 0;      // number of characters shown so far
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _target = widget.text;
    widget.controller?._attach(this);
    _ticker = createTicker(_onTick);
    if (_target.isEmpty) {
      _finished = true;
      // Fire after the first frame so the parent can react safely.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onFinished?.call();
      });
    } else {
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(TypewriterText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    // A new target via the constructor behaves like swapTo.
    if (widget.text != oldWidget.text && widget.text != _target) {
      _swapTo(widget.text);
    }
  }

  void _onTick(Duration elapsed) {
    if (_finished) return;
    final target =
        (elapsed.inMicroseconds * widget.charsPerSecond / 1e6).floor();
    final capped = target.clamp(0, _target.length);
    if (capped != _visible) {
      setState(() => _visible = capped);
      if (_visible >= _target.length) _finish();
    }
  }

  void _completeNow() {
    if (!mounted) return;
    if (_finished && _visible >= _target.length) return;
    setState(() => _visible = _target.length);
    _finish();
  }

  void _swapTo(String newText) {
    if (!mounted) return;
    if (_ticker.isActive) _ticker.stop();
    setState(() {
      _target = newText;
      _visible = newText.length; // show the replacement in full at once
    });
    final wasFinished = _finished;
    _finished = true;
    if (!wasFinished) widget.onFinished?.call();
  }

  void _finish() {
    if (_ticker.isActive) _ticker.stop();
    if (_finished) return;
    _finished = true;
    widget.onFinished?.call();
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _visible >= _target.length
        ? _target
        : _target.substring(0, _visible);
    return Text(
      shown,
      style: widget.style,
      textAlign: widget.textAlign,
    );
  }
}
