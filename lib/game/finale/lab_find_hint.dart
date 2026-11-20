import 'dart:math';

/// The free twinkle for a lost player: after [afterMs] of play time without a
/// right item, one not-found needed item is named, once; then the count starts
/// again. No UI; time moves only through [advance], so a paused game (no
/// advance) never counts.
class LabFindHint {
  LabFindHint({required this.afterMs, Random? random})
      : _random = random ?? Random();

  final int afterMs;
  final Random _random;
  int _idleMs = 0;

  int get idleMs => _idleMs;

  /// A right item was found: the count starts again.
  void found() => _idleMs = 0;

  /// Returns the id to twinkle, or null. [missing] holds the needed items that
  /// are not found yet.
  String? advance(int dtMs, List<String> missing) {
    if (missing.isEmpty || dtMs <= 0) return null;
    _idleMs += dtMs;
    if (_idleMs < afterMs) return null;
    _idleMs = 0;
    return missing[_random.nextInt(missing.length)];
  }
}
