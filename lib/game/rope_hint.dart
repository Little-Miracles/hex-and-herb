import 'rope_round.dart';

/// How much help the ropes give.
enum RopeHintLevel { none, soft, strong }

/// Level for [wrongInRow] misses. Never above [RopeHintLevel.none] before
/// [softAfter]; strong from [strongAfter] on.
RopeHintLevel ropeHintLevel(
  int wrongInRow, {
  required int softAfter,
  required int strongAfter,
}) {
  if (wrongInRow >= strongAfter && wrongInRow >= softAfter) {
    return RopeHintLevel.strong;
  }
  if (wrongInRow >= softAfter) return RopeHintLevel.soft;
  return RopeHintLevel.none;
}

/// The rope that carries the hint, or null when there is none to show.
/// [onRope] lists the creature on each rope; the marked rope always holds
/// [right].
int? hintedRope(
    List<Creature> onRope, Creature? right, RopeHintLevel level) {
  if (level == RopeHintLevel.none || right == null) return null;
  final i = onRope.indexOf(right);
  return i < 0 ? null : i;
}

/// Counts wrong pulls in a row across rounds and visits to the road. Reset by
/// a right pull and when the player goes back to the title.
class RopeHintTracker {
  RopeHintTracker._();

  /// Shared for the whole app run; memory only.
  static final RopeHintTracker instance = RopeHintTracker._();

  /// For tests that need their own counter.
  RopeHintTracker.forTest();

  int _wrongInRow = 0;

  int get wrongInRow => _wrongInRow;

  void recordWrong() => _wrongInRow++;

  void recordRight() => _wrongInRow = 0;

  void reset() => _wrongInRow = 0;

  RopeHintLevel level({required int softAfter, required int strongAfter}) =>
      ropeHintLevel(_wrongInRow, softAfter: softAfter, strongAfter: strongAfter);
}
