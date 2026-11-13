/// What the idle hint wants right now.
class IdleState {
  const IdleState({required this.showPointer, required this.speakNow});

  /// The hand pointer should be on screen.
  final bool showPointer;

  /// The helper should say the goal again (true at most once per idle period).
  final bool speakNow;

  static const IdleState quiet =
      IdleState(showPointer: false, speakNow: false);
}

/// Idle clock of a room: after [idleMs] without input a hand pointer shows
/// and the helper may repeat the goal once. Pure Dart, the time is passed in
/// (no timers), so tests use plain numbers.
class IdleHint {
  IdleHint({this.idleMs = 6000});

  final int idleMs;

  int _lastInputMs = 0;
  bool _active = true;
  bool _spoken = false;

  int get lastInputMs => _lastInputMs;
  bool get active => _active;

  /// Any tap, click, key press or drag. Hides the pointer and restarts the
  /// count from zero.
  void input(int nowMs) {
    _lastInputMs = nowMs;
    _spoken = false;
  }

  /// Turns the hint on or off (for example while a window covers the room).
  /// Turning it on again restarts the count.
  void setActive(bool on, int nowMs) {
    if (on == _active) return;
    _active = on;
    if (on) input(nowMs);
  }

  /// The hint state at [nowMs]. Call it from a ticker; the spoken repeat is
  /// handed out once per idle period. While [helperBubbleOpen] is true the
  /// pointer shows but the spoken repeat is held back (and not used up).
  IdleState at(int nowMs, {bool helperBubbleOpen = false}) {
    if (!_active || nowMs - _lastInputMs < idleMs) return IdleState.quiet;
    var speak = false;
    if (!_spoken && !helperBubbleOpen) {
      _spoken = true;
      speak = true;
    }
    return IdleState(showPointer: true, speakNow: speak);
  }
}
