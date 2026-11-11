import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/pull_bubble_place.dart';

import '../helpers/prop_test.dart';

void main() {
  // Feature: yaga-road fixes, Property: a "Pull me!" bubble is never over its
  // creature or its rope, and always on screen.
  propTest('bubble beside its creature, off the creature and its rope',
      (random) {
    final g = Gen(random);
    final screen = Size(g.doubleInRange(320, 1400), g.doubleInRange(560, 1600));
    final h = screen.height * g.doubleInRange(0.08, 0.2);
    final w = h * 0.8;
    final xs = [for (final f in [0.25, 0.5, 0.75]) f * screen.width];
    final tops = [
      for (var i = 0; i < 3; i++)
        screen.height * g.doubleInRange(0.15, 0.6),
    ];
    final creatures = [
      for (var i = 0; i < 3; i++)
        Rect.fromLTWH(xs[i] - w / 2, tops[i], w, h),
    ];
    final ends = [for (final t in tops) t + h * 0.12];
    final bubble = Size(g.doubleInRange(80, 130), g.doubleInRange(34, 50));
    const inset = 54.0;
    for (var i = 0; i < 3; i++) {
      final r = placePullBubble(
        screen: screen,
        topInset: inset,
        bubble: bubble,
        index: i,
        creatures: creatures,
        ropeXs: xs,
        ropeEnds: ends,
      );
      if (r == null) continue; // no room at all: no bubble, nothing covered
      expect(r.overlaps(creatures[i]), isFalse, reason: 'over its creature');
      final onRope = r.left < xs[i] + 5 && r.right > xs[i] - 5 && r.top < ends[i];
      expect(onRope, isFalse, reason: 'over its rope');
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(screen.width));
      expect(r.top, greaterThanOrEqualTo(inset - 0.01));
      expect(r.bottom, lessThanOrEqualTo(screen.height));
      expect(r.width, closeTo(bubble.width, 1e-6));
      expect(r.height, closeTo(bubble.height, 1e-6));
    }
  }, iterations: 300);

  test('on a laptop screen every bubble finds a spot beside its creature', () {
    const screen = Size(1280, 800);
    const h = 0.14 * 800;
    final xs = [0.25 * 1280, 0.5 * 1280, 0.75 * 1280];
    final tops = [0.62 * 800, 0.74 * 800, 0.55 * 800];
    final creatures = [
      for (var i = 0; i < 3; i++)
        Rect.fromLTWH(xs[i] - h * 0.4, tops[i], h * 0.8, h),
    ];
    for (var i = 0; i < 3; i++) {
      final r = placePullBubble(
        screen: screen,
        topInset: 54,
        bubble: const Size(104, 40),
        index: i,
        creatures: creatures,
        ropeXs: xs,
        ropeEnds: [for (final t in tops) t + h * 0.12],
      );
      expect(r, isNotNull);
      for (var j = 0; j < 3; j++) {
        expect(r!.overlaps(creatures[j]), isFalse,
            reason: 'bubble $i over creature $j');
      }
      // Beside: level with its own creature.
      expect((r!.center.dy - creatures[i].center.dy).abs(), lessThan(h));
    }
  });
}
