/// Pointer maths of the grinding step, without any UI. It only says "one grind
/// step happened"; the 0 to 10 progress and its cap belong to `HutSteps`.
class MortarGame {
  MortarGame({this.maxSteps = 10});

  /// Degrees of travel around the mortar for one full circle.
  static const double circleDeg = 330;

  /// A press shorter than this and moving less than [tapMaxMovePx] is a tap.
  static const int tapMaxMs = 300;
  static const double tapMaxMovePx = 10;

  /// After this many steps the game is frozen.
  final int maxSteps;

  bool _down = false;
  double _travel = 0;
  int _circles = 0;

  /// Completed circles plus taps.
  int get circles => _circles;

  /// True after the last step: further input changes nothing.
  bool get frozen => _circles >= maxSteps;

  /// True when a press of [ms] and [movePx] counts as a tap.
  static bool isTap(int ms, double movePx) =>
      ms < tapMaxMs && movePx < tapMaxMovePx;

  void pointerDown() {
    if (frozen) return;
    _down = true;
    _travel = 0;
  }

  /// The pointer moved by [deltaDeg] around the mortar centre (signed, so
  /// either direction works). True when this move finished a circle.
  bool addAngle(double deltaDeg) {
    if (frozen || !_down || !deltaDeg.isFinite) return false;
    _travel += deltaDeg;
    if (_travel.abs() < circleDeg) return false;
    _travel = 0;
    _circles++;
    return true;
  }

  /// Takes back the last circle (it was too fast: the herbs flew out, so the
  /// player owes one more circle).
  void refund() {
    if (_circles > 0) _circles--;
  }

  /// The pointer was lifted. A partial circle is dropped. A tap is one step.
  /// True when the tap gave a step.
  bool pointerUp({required bool wasTap}) {
    final wasDown = _down;
    _down = false;
    _travel = 0;
    if (!wasTap || frozen || !wasDown) return false;
    _circles++;
    return true;
  }
}
