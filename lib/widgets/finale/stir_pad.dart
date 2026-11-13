import 'package:flutter/material.dart';

import '../../game/finale/brew_game.dart';
import 'brew_effects.dart';

/// A round, invisible touch area over the cauldron where the player draws
/// circles to stir. Shows a circular arrow as a guide. Each full circle
/// calls [onStir].
class StirPad extends StatefulWidget {
  const StirPad({
    super.key,
    required this.diameter,
    required this.minDegrees,
    required this.onStir,
    required this.clock,
  });

  final double diameter;
  final double minDegrees;
  final VoidCallback onStir;

  /// Turns the guide arrow.
  final Animation<double> clock;

  static const Key padKey = Key('stir_pad');

  @override
  State<StirPad> createState() => _StirPadState();
}

class _StirPadState extends State<StirPad> {
  late StirTracker _tracker = StirTracker(minDegrees: widget.minDegrees);

  // Tap fallback: a press and release that barely moves counts as one stir.
  static const double _tapSlop = 10;
  Offset? _downAt;
  bool _moved = false;

  @override
  void didUpdateWidget(StirPad old) {
    super.didUpdateWidget(old);
    if (old.minDegrees != widget.minDegrees) {
      _tracker = StirTracker(minDegrees: widget.minDegrees);
    }
  }

  Offset get _centre => Offset(widget.diameter / 2, widget.diameter / 2);

  void _stirs(int n) {
    for (var i = 0; i < n; i++) {
      widget.onStir();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.diameter,
      height: widget.diameter,
      // The pad is a circle: taps outside it reach what is under it.
      child: ClipOval(
        child: Listener(
          key: StirPad.padKey,
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            _downAt = e.localPosition;
            _moved = false;
            _tracker.start(_centre, e.localPosition);
          },
          onPointerMove: (e) {
            final at = _downAt;
            if (at != null && (e.localPosition - at).distance >= _tapSlop) {
              _moved = true;
            }
            _stirs(_tracker.move(_centre, e.localPosition));
          },
          onPointerUp: (_) {
            _tracker.end();
            if (_downAt != null && !_moved) widget.onStir();
            _downAt = null;
          },
          onPointerCancel: (_) {
            _tracker.end();
            _downAt = null;
          },
          child: CustomPaint(
            painter: StirArrowPainter(clock: widget.clock),
          ),
        ),
      ),
    );
  }
}
