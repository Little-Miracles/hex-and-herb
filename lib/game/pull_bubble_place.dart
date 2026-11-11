import 'dart:math' as math;
import 'dart:ui';

/// Where a short "Pull me!" bubble goes: beside its creature, on the left or
/// the right (whichever side has room), never over that creature or its rope.
///
/// [creatures] are the rectangles the three creatures take up now (index =
/// rope index), [ropeXs] the x of each rope and [ropeEnds] the y where each
/// rope stops (the top of its creature). Other creatures and ropes are
/// avoided as well as the space allows: the free spot with the least overlap
/// wins. Returns null when not even a spot beside the creature fits.
Rect? placePullBubble({
  required Size screen,
  required double topInset,
  required Size bubble,
  required int index,
  required List<Rect> creatures,
  required List<double> ropeXs,
  required List<double> ropeEnds,
  double gap = 8,
  double ropeHalfWidth = 5,
}) {
  final own = creatures[index];
  final bounds = Rect.fromLTRB(6, topInset, screen.width - 6, screen.height - 6);
  final roomLeft = own.left - bounds.left;
  final roomRight = bounds.right - own.right;
  final sides = roomRight >= roomLeft ? const [1, -1] : const [-1, 1];

  Rect? best;
  var bestScore = double.infinity;
  final step = bubble.height * 0.25;
  for (final side in sides) {
    for (var k = 0; k <= 12; k++) {
      for (final sign in k == 0 ? const [1] : const [1, -1]) {
        final dy = k * step * sign;
        final top = own.top + own.height * 0.3 + dy;
        final left =
            side > 0 ? own.right + gap : own.left - gap - bubble.width;
        final r = Rect.fromLTWH(left, top, bubble.width, bubble.height);
        if (r.left < bounds.left - 0.01 ||
            r.right > bounds.right + 0.01 ||
            r.top < bounds.top - 0.01 ||
            r.bottom > bounds.bottom + 0.01) {
          continue;
        }
        if (r.overlaps(own)) continue;
        if (_hitsRope(r, ropeXs[index], ropeEnds[index], ropeHalfWidth)) {
          continue;
        }
        var score = dy.abs() * 0.01 + (side == sides.first ? 0 : 1);
        for (var j = 0; j < creatures.length; j++) {
          if (j == index) continue;
          final o = r.intersect(creatures[j]);
          if (o.width > 0 && o.height > 0) score += 1000 + o.width * o.height;
          if (_hitsRope(r, ropeXs[j], ropeEnds[j], ropeHalfWidth)) score += 200;
        }
        if (score < bestScore) {
          bestScore = score;
          best = r;
        }
      }
    }
  }
  return best;
}

bool _hitsRope(Rect r, double x, double end, double half) =>
    r.right > x - half &&
    r.left < x + half &&
    r.top < math.max(end, 0) &&
    r.bottom > 0;
