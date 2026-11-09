import 'dart:math';
import 'dart:ui';

/// Pure rules for the crossroads ambient life (no widgets).

/// Delay before the next pumpkin wink: 6 to 10 seconds, chosen at random.
Duration nextWinkDelay(Random random) =>
    Duration(milliseconds: 6000 + random.nextInt(4001));

/// Ambient life runs only while no clip plays and the book is closed.
bool ambientRunning({required bool clipPlaying, required bool bookOpen}) =>
    !clipPlaying && !bookOpen;

/// Rectangles ambient items must stay out of: the faces of the Dragon,
/// the Forest Keeper and Vodyanoy, plus the bubbles on screen.
List<Rect> ambientKeepOut({
  required Iterable<Rect> faces,
  Iterable<Rect> bubbles = const <Rect>[],
}) =>
    <Rect>[...faces, ...bubbles];

/// True when the segment a-b touches none of [keepOut].
bool pathAvoids(Offset a, Offset b, List<Rect> keepOut, {int steps = 24}) {
  for (var i = 0; i <= steps; i++) {
    final p = Offset.lerp(a, b, i / steps)!;
    for (final r in keepOut) {
      if (r.contains(p)) return false;
    }
  }
  return true;
}

/// Rolls a straight path with x from the left to the right edge (or back)
/// and y inside [band], re-rolling while it crosses a keep-out rectangle.
/// Returns null after [maxTries] so the caller can skip this cycle.
({Offset from, Offset to})? rollAvoidingPath({
  required Random random,
  required Rect area,
  required Rect band,
  required List<Rect> keepOut,
  int maxTries = 12,
}) {
  for (var i = 0; i < maxTries; i++) {
    final leftToRight = random.nextBool();
    final y1 = band.top + random.nextDouble() * band.height;
    final y2 = band.top + random.nextDouble() * band.height;
    final from = Offset(leftToRight ? area.left : area.right, y1);
    final to = Offset(leftToRight ? area.right : area.left, y2);
    if (pathAvoids(from, to, keepOut)) return (from: from, to: to);
  }
  return null;
}
