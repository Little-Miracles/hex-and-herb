import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment;

import '../data/yaga_kitchen_config.dart';
import 'hut_guide_layout.dart';
import 'hut_hit.dart';

/// Where Baba Yaga stops on the first visit, and how the view looks then.
class EntranceStop {
  const EntranceStop(this.side, this.view, this.scale, this.layout);

  /// 'left' or 'right': the edge she stands near.
  final String side;

  /// The view across the picture (0 = left edge, 1 = right edge).
  final double view;

  /// Her size compared with the normal guide (1 = normal).
  final double scale;

  /// Her sprite and face on the screen at [view].
  final GuideLayout layout;
}

/// Below this many pixels of hidden picture the view cannot move.
const double kHutMinRange = 8;

/// The alignment of the hut picture for a [view], as the hut screen uses it.
Alignment hutAlignment(Size screen, Size picture, double view) {
  final range = math.max(
      0.0, screen.height * picture.width / picture.height - screen.width);
  return Alignment(range <= kHutMinRange ? 0 : 2 * view - 1, 0);
}

/// Finds a view and an edge where Baba Yaga stands fully on the screen, keeps
/// clear of the open book on the table (and, when it can, of the door), and
/// the book is fully on the screen too. The view nearest the middle wins;
/// when nothing fits she shrinks a little (down to `entrance.minScale`).
/// Pure: the same screen always gives the same stop.
EntranceStop chooseEntranceStop(Size screen, YagaKitchenConfig kc) {
  final ec = kc.entrance;
  final range = math.max(
      0.0, screen.height * kc.picture.width / kc.picture.height - screen.width);
  final views = <double>[
    if (range <= kHutMinRange)
      0.5
    else
      for (var i = 0; i <= ec.viewSteps; i++) i / ec.viewSteps,
  ]..sort((a, b) => (a - 0.5).abs().compareTo((b - 0.5).abs()));

  final scales = <double>[];
  for (var k = 1.0; k > ec.minScale; k -= 0.08) {
    scales.add(k);
  }
  scales.add(ec.minScale);

  final screenRect = Offset.zero & screen;
  EntranceStop? lastResort;
  for (final k in scales) {
    final guide = kc.guide.scaled(k);
    for (final strict in [true, false]) {
      for (final v in views) {
        final map =
            PictureMap(screen, hutAlignment(screen, kc.picture, v), kc.picture);
        final book = map.rectToScreen(kc.tableBook);
        if (!_inside(book, screenRect)) continue;
        final door = map.rectToScreen(kc.door);
        final first = chooseGuideSide(map, guide,
            [for (final z in kc.hunt.zones) map.rectToScreen(z.rect)],
            door: door);
        for (final side in [first, first == 'left' ? 'right' : 'left']) {
          final layout = GuideLayout.compute(map, guide, guide.point, side);
          final r = layout.sprite;
          if (!_inside(r, screenRect)) continue;
          if (r.inflate(ec.bookMarginPx).overlaps(book)) continue;
          final stop = EntranceStop(side, v, k, layout);
          lastResort ??= stop;
          if (strict && r.overlaps(door)) continue;
          return stop;
        }
      }
    }
  }
  // Nothing fits (a screen far narrower than any phone): the smallest she
  // gets, at the middle view.
  if (lastResort != null) return lastResort;
  final guide = kc.guide.scaled(ec.minScale);
  final map =
      PictureMap(screen, hutAlignment(screen, kc.picture, 0.5), kc.picture);
  return EntranceStop('right', 0.5, ec.minScale,
      GuideLayout.compute(map, guide, guide.point, 'right'));
}

bool _inside(Rect r, Rect outer) =>
    r.left >= outer.left - 0.01 &&
    r.top >= outer.top - 0.01 &&
    r.right <= outer.right + 0.01 &&
    r.bottom <= outer.bottom + 0.01;
