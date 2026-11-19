import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import '../../game/pause_controller.dart';
import '../../data/play_clear_config.dart';
import '../../game/idle_hint.dart';
import 'hand_pointer.dart';

/// Wraps a screen and watches every input (tap, click, drag, scroll, key).
/// After the idle time without input a hand pointer glides to [targetRect]
/// and [onSpeak] is called once, so the helper character can say the goal
/// again. Any input hides the hand and restarts the count from zero.
///
/// While the room is done the caller passes the exit door as [targetRect];
/// the layer does not know about steps. With no target there is no hand, but
/// the spoken repeat still comes, and the count restarts after the helper's
/// bubble has closed.
///
/// The clock is virtual: the layer counts only the timer it sets after each
/// input, so tests run on the fake clock and nothing reads the wall time.
class IdleHintLayer extends StatefulWidget {
  const IdleHintLayer({
    super.key,
    required this.child,
    required this.targetRect,
    required this.onSpeak,
    this.helperBubbleOpen = false,
    this.active = true,
    this.config = const PlayClearConfig(),
  });

  final Widget child;

  /// What to tap next, in this layer's coordinates; null when nothing can be
  /// tapped in the current step.
  final Rect? targetRect;

  /// The helper should say the goal again (once per idle period).
  final VoidCallback onSpeak;

  /// A bubble of the same helper is on screen: the hand shows, but no new
  /// spoken repeat starts until the bubble has closed.
  final bool helperBubbleOpen;

  /// False while a window covers the room; the count restarts when it turns
  /// true again.
  final bool active;
  final PlayClearConfig config;

  @override
  State<IdleHintLayer> createState() => _IdleHintLayerState();
}

class _IdleHintLayerState extends State<IdleHintLayer> {
  late final IdleHint _hint = IdleHint(idleMs: widget.config.idleMs);
  int _virtualMs = 0;
  Timer? _timer;
  bool _showPointer = false;
  bool _awaitingEnd = false;
  int _down = 0; // pointers held down: a held press is input too

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    _restart();
  }

  @override
  void didUpdateWidget(IdleHintLayer old) {
    super.didUpdateWidget(old);
    if (widget.active != old.active) {
      if (widget.active) {
        _hint.setActive(true, _virtualMs);
        _restart();
      } else {
        _timer?.cancel();
        _hint.setActive(false, _virtualMs);
        _setPointer(false);
      }
      return;
    }
    if (old.helperBubbleOpen && !widget.helperBubbleOpen) {
      if (_awaitingEnd) {
        // The spoken repeat is over and there was nothing to point at.
        _awaitingEnd = false;
        _restart();
      } else {
        // A held-back repeat may be due now. Wait for the end of the frame:
        // onSpeak may rebuild the parent.
        WidgetsBinding.instance.addPostFrameCallback((_) => _evaluate());
      }
    } else if (widget.targetRect != old.targetRect) {
      _evaluate();
    }
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _timer?.cancel();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent) _onInput();
    return false; // never consume the key
  }

  void _onInput() {
    if (!widget.active) return;
    _awaitingEnd = false;
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    _hint.input(_virtualMs);
    _setPointer(false);
    if (!widget.active) return;
    _timer = PausableTimer(Duration(milliseconds: widget.config.idleMs), () {
      _virtualMs += widget.config.idleMs;
      _evaluate();
    });
  }

  void _evaluate() {
    if (!mounted) return;
    if (_down > 0) {
      _restart(); // a press is being held: not idle
      return;
    }
    final s = _hint.at(_virtualMs, helperBubbleOpen: widget.helperBubbleOpen);
    _setPointer(s.showPointer && widget.targetRect != null);
    if (s.speakNow) {
      if (widget.targetRect == null) _awaitingEnd = true;
      widget.onSpeak();
    }
  }

  void _setPointer(bool on) {
    if (_showPointer == on) return;
    if (mounted) setState(() => _showPointer = on);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) {
            _down++;
            _onInput();
          },
          onPointerUp: (_) {
            _down = _down > 0 ? _down - 1 : 0;
            _onInput();
          },
          onPointerCancel: (_) {
            _down = _down > 0 ? _down - 1 : 0;
          },
          onPointerMove: (_) => _onInput(),
          onPointerSignal: (_) => _onInput(),
          child: widget.child,
        ),
        Positioned.fill(
          child: HandPointer(
            target: widget.targetRect,
            visible: _showPointer,
            config: widget.config,
          ),
        ),
      ],
    );
  }
}
