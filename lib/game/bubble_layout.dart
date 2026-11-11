import 'dart:math' as math;
import 'dart:ui';

/// How long a line stays on screen (dialogue.md, rule 3): at least 5 s, longer
/// lines about 2 s + 0.06 s per letter. Counted from when the line appears.
int bubbleDisplayMs(String text) {
  final letters = text.runes.length;
  return math.max(5000, 2000 + 60 * letters);
}

enum BubbleSide { left, right, above, player }

/// What the layout needs to know about one bubble.
class BubbleSpec {
  const BubbleSpec({
    required this.id,
    required this.anchor,
    required this.side,
    required this.size,
    this.keepOut = Rect.zero,
    this.heightFor,
  });

  final int id;

  /// The speaker (where the tail points), in screen coordinates.
  final Offset anchor;
  final BubbleSide side;

  /// Wanted size; the width may shrink down to [kBubbleMinWidth].
  final Size size;

  /// The speaker's face: no bubble may cover it. [Rect.zero] for none.
  final Rect keepOut;

  /// The height the text needs at a given width. A narrower bubble is taller,
  /// so the layout asks again for every width it tries. Null: [size] height.
  final double Function(double width)? heightFor;
}

/// Where a bubble ended up. A [chip] is a small "…" button for a bubble that
/// found no room.
class BubbleSlot {
  const BubbleSlot(this.rect, {this.chip = false});
  final Rect rect;
  final bool chip;
}

const double kBubbleMinWidth = 220;
const double kBubbleGap = 28;
const double kChipWidth = 56;
const double kChipHeight = 40;

/// Places [specs] (oldest first) so that no bubble covers another, a
/// speaker's face, or (when there is any other room) a rect in [avoid] (the
/// parts of the scene the player taps). The newest bubble is placed first and
/// keeps its preferred spot; older ones move aside, narrower if they must.
/// A bubble that still finds no room becomes a chip.
Map<int, BubbleSlot> layoutBubbles(
  Size screen,
  double topInset,
  List<BubbleSpec> specs, {
  List<Rect> avoid = const [],
}) {
  final bounds = Rect.fromLTRB(8, topInset, screen.width - 8, screen.height - 8);
  final faces = [
    for (final s in specs)
      if (!s.keepOut.isEmpty) s.keepOut,
  ];
  final placed = <Rect>[];
  final result = <int, BubbleSlot>{};

  for (final spec in specs.reversed) {
    Rect? found = _place(spec, bounds, placed, faces, avoid);
    // Before covering a scene part, try sliding the bubble up above it.
    found ??= _placeLifted(spec, bounds, placed, faces, avoid);
    found ??= _place(spec, bounds, placed, faces, const []);
    if (found != null) {
      placed.add(found);
      result[spec.id] = BubbleSlot(found);
      continue;
    }
    final chip = _placeChip(spec, bounds, placed, faces);
    placed.add(chip);
    result[spec.id] = BubbleSlot(chip, chip: true);
  }
  return result;
}

bool _free(Rect r, Rect bounds, List<Rect> placed, List<Rect> faces,
    List<Rect> avoid) {
  if (r.left < bounds.left - 0.01 ||
      r.top < bounds.top - 0.01 ||
      r.right > bounds.right + 0.01 ||
      r.bottom > bounds.bottom + 0.01) {
    return false;
  }
  for (final o in placed) {
    if (r.overlaps(o)) return false;
  }
  for (final f in faces) {
    if (r.overlaps(f)) return false;
  }
  for (final a in avoid) {
    if (r.overlaps(a)) return false;
  }
  return true;
}

Rect? _place(BubbleSpec s, Rect bounds, List<Rect> placed, List<Rect> faces,
    List<Rect> avoid) {
  final maxW = math.min(s.size.width, bounds.width);
  final widths = <double>{
    maxW,
    maxW * 0.85,
    maxW * 0.7,
    kBubbleMinWidth,
  }.where((w) => w >= kBubbleMinWidth - 0.01 && w <= maxW + 0.01).toList()
    ..sort((a, b) => b.compareTo(a));
  if (widths.isEmpty) widths.add(maxW);

  final order = s.side == BubbleSide.player
      ? const [BubbleSide.player, BubbleSide.above]
      : [
          s.side,
          ...const [
            BubbleSide.left,
            BubbleSide.right,
            BubbleSide.above,
          ].where((e) => e != s.side),
        ];
  final a = s.anchor;
  // The speaker's face may be bigger than the anchor point: keep clear of it.
  final face =
      s.keepOut.isEmpty ? Rect.fromCircle(center: a, radius: 4) : s.keepOut;

  for (final w in widths) {
    final h = s.heightFor?.call(w) ?? s.size.height;
    for (final side in order) {
      for (final shift in _shifts(h)) {
        Rect r;
        switch (side) {
          case BubbleSide.left:
            r = Rect.fromLTWH(face.left - kBubbleGap - w, a.dy - h / 2 + shift, w, h);
          case BubbleSide.right:
            r = Rect.fromLTWH(face.right + kBubbleGap, a.dy - h / 2 + shift, w, h);
          case BubbleSide.above:
            r = Rect.fromLTWH(a.dx - w / 2 + shift, face.top - kBubbleGap - h, w, h);
          case BubbleSide.player:
            r = Rect.fromLTWH(a.dx - w / 2, a.dy - 24 - h + shift, w, h);
        }
        // Slide sideways/up into the screen instead of rejecting a near miss
        // (only along the axis that does not touch the speaker).
        r = _nudge(r, side, bounds);
        if (_free(r, bounds, placed, faces, avoid)) return r;
      }
    }
    // Below the speaker as a last resort for this width.
    for (final shift in _shifts(h)) {
      final r = _nudge(
          Rect.fromLTWH(a.dx - w / 2 + shift, face.bottom + kBubbleGap, w, h),
          BubbleSide.above,
          bounds);
      if (_free(r, bounds, placed, faces, avoid)) return r;
    }
  }
  return null;
}

/// Last try that still keeps off [avoid]: the bubble sits above its speaker,
/// lifted in steps until it clears a tall part of the scene.
Rect? _placeLifted(BubbleSpec s, Rect bounds, List<Rect> placed,
    List<Rect> faces, List<Rect> avoid) {
  if (avoid.isEmpty || s.side == BubbleSide.player) return null;
  final maxW = math.min(s.size.width, bounds.width);
  final a = s.anchor;
  final face =
      s.keepOut.isEmpty ? Rect.fromCircle(center: a, radius: 4) : s.keepOut;
  for (final w in <double>{maxW, kBubbleMinWidth}
      .where((w) => w >= kBubbleMinWidth - 0.01 && w <= maxW + 0.01)) {
    final h = s.heightFor?.call(w) ?? s.size.height;
    final start = face.top - kBubbleGap - h;
    final tops = <double>[
      for (var y = start; y > bounds.top; y -= 8) y,
      bounds.top, // flush under the top bar: the highest spot there is
    ];
    for (final top in tops) {
      final r = _nudge(
          Rect.fromLTWH(a.dx - w / 2, top, w, h), BubbleSide.above, bounds);
      if (_free(r, bounds, placed, faces, avoid)) return r;
    }
  }
  return null;
}

/// Offsets tried along the free axis, nearest first, both directions.
List<double> _shifts(double h) => [
      0.0,
      for (var i = 1; i <= 60; i++) ...[-i * 16.0, i * 16.0],
    ];

Rect _nudge(Rect r, BubbleSide side, Rect b) {
  var dx = 0.0, dy = 0.0;
  if (side == BubbleSide.left || side == BubbleSide.right) {
    if (r.top < b.top) dy = b.top - r.top;
    if (r.bottom > b.bottom) dy = b.bottom - r.bottom;
  } else {
    if (r.left < b.left) dx = b.left - r.left;
    if (r.right > b.right) dx = b.right - r.right;
  }
  return r.shift(Offset(dx, dy));
}

Rect _placeChip(BubbleSpec s, Rect bounds, List<Rect> placed, List<Rect> faces) {
  final a = s.anchor;
  final tries = <Offset>[
    Offset(a.dx + 24, a.dy - 24),
    Offset(a.dx - 24 - kChipWidth, a.dy - 24),
    Offset(a.dx - kChipWidth / 2, a.dy - 56),
    for (var i = 0; i < 8; i++)
      Offset(bounds.right - kChipWidth - i * (kChipWidth + 6), bounds.top),
    for (var i = 0; i < 8; i++)
      Offset(bounds.right - kChipWidth - i * (kChipWidth + 6), bounds.bottom - kChipHeight),
  ];
  for (final o in tries) {
    final r = Rect.fromLTWH(
      o.dx.clamp(bounds.left, bounds.right - kChipWidth).toDouble(),
      o.dy.clamp(bounds.top, bounds.bottom - kChipHeight).toDouble(),
      kChipWidth,
      kChipHeight,
    );
    if (_free(r, bounds, placed, faces, const [])) return r;
  }
  return Rect.fromLTWH(bounds.left, bounds.top, kChipWidth, kChipHeight);
}
