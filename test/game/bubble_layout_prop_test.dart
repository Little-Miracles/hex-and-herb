// Property tests for the speech bubble timing and layout (pure Dart).
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/bubble_layout.dart';

import '../helpers/prop_test.dart';

void main() {
  propTest('a line stays at least 5 s, longer lines longer', (random) {
    final gen = Gen(random);
    final text = gen.string(maxLen: 300);
    final ms = bubbleDisplayMs(text);
    expect(ms, greaterThanOrEqualTo(5000));
    expect(ms, greaterThanOrEqualTo(2000 + 60 * text.runes.length));
  });

  propTest('bubbles never overlap, never cover a face and stay on screen',
      (random) {
    final gen = Gen(random);
    const screen = Size(1000, 700);
    const top = 62.0;
    final count = gen.intInRange(1, 4);
    final specs = <BubbleSpec>[];
    for (var i = 0; i < count; i++) {
      final player = i == 0 && gen.boolean();
      final anchor = player
          ? Offset(screen.width / 2, screen.height)
          : Offset(gen.doubleInRange(250, 750), gen.doubleInRange(200, 450));
      specs.add(BubbleSpec(
        id: i,
        anchor: anchor,
        side: player
            ? BubbleSide.player
            : gen.pick(const [BubbleSide.left, BubbleSide.right, BubbleSide.above]),
        size: const Size(380, 127),
        keepOut: player ? Rect.zero : Rect.fromCenter(center: anchor, width: 110, height: 140),
      ));
    }
    final slots = layoutBubbles(screen, top, specs);
    expect(slots.keys.toSet(), specs.map((s) => s.id).toSet());
    final rects = slots.values.map((s) => s.rect).toList();
    for (var i = 0; i < rects.length; i++) {
      expect(rects[i].top, greaterThanOrEqualTo(top - 0.01));
      expect(rects[i].left, greaterThanOrEqualTo(0));
      expect(rects[i].right, lessThanOrEqualTo(screen.width));
      expect(rects[i].bottom, lessThanOrEqualTo(screen.height));
      for (var j = i + 1; j < rects.length; j++) {
        expect(rects[i].overlaps(rects[j]), isFalse,
            reason: '${rects[i]} vs ${rects[j]}');
      }
      for (final s in specs) {
        if (!s.keepOut.isEmpty) {
          expect(rects[i].overlaps(s.keepOut), isFalse,
              reason: '${rects[i]} covers face ${s.keepOut}');
        }
      }
    }
  });

  test('the player bubble sits above the parts of the scene that are tapped', () {
    const screen = Size(1000, 700);
    final avoid = [const Rect.fromLTWH(0, 350, 1000, 350)];
    final slots = layoutBubbles(
      screen,
      62,
      [
        const BubbleSpec(
          id: 1,
          anchor: Offset(500, 700),
          side: BubbleSide.player,
          size: Size(380, 127),
        ),
      ],
      avoid: avoid,
    );
    expect(slots[1]!.rect.overlaps(avoid.first), isFalse);
    expect(slots[1]!.rect.center.dx, closeTo(500, 1));
  });

  test('a phone-sized screen keeps the newest bubble at its preferred spot', () {
    const screen = Size(390, 844);
    final slots = layoutBubbles(screen, 62, [
      BubbleSpec(
        id: 1,
        anchor: const Offset(120, 300),
        side: BubbleSide.right,
        size: const Size(312, 127),
        keepOut: Rect.fromCenter(center: const Offset(120, 300), width: 100, height: 140),
      ),
      BubbleSpec(
        id: 2,
        anchor: const Offset(280, 300),
        side: BubbleSide.left,
        size: const Size(312, 127),
        keepOut: Rect.fromCenter(center: const Offset(280, 300), width: 100, height: 140),
      ),
    ]);
    expect(slots[1]!.rect.overlaps(slots[2]!.rect), isFalse);
  });
}
