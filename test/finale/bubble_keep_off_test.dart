// 2 Dec: while the player repeats the Dragon's beats or pours, the bubbles
// keep off the beats row, the glasses, the jug and the pepper pot.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/bubble_layout.dart';
import 'package:hex_and_herb/widgets/finale/brew_layer.dart';
import 'package:hex_and_herb/widgets/finale/pour_layer.dart';

void main() {
  const sizes = [Size(1280, 800), Size(390, 844), Size(844, 390)];

  for (final s in sizes) {
    test('the pour area holds every glass and the jug over it ($s)', () {
      final area = PourLayer.playArea(s, 3);
      for (var i = 0; i < 3; i++) {
        final b = PourLayer.glassBox(s, i, 3);
        final glass = Rect.fromLTWH(b.foot.dx - b.size.width / 2,
            b.foot.dy - b.size.height, b.size.width, b.size.height);
        expect(area.contains(glass.topLeft) && area.contains(glass.center),
            isTrue);
        // The jug: left of and above the glass being poured.
        final jug = Offset(b.foot.dx - b.size.width * 0.75,
            b.foot.dy - b.size.height * 1.12);
        expect(area.contains(jug), isTrue);
      }
    });

    test('a bubble over the pour goes up instead ($s)', () {
      final area = PourLayer.playArea(s, 3);
      final beats = BrewLayer.patternArea(
          s, Rect.fromLTWH(s.width * 0.3, s.height * 0.4, 100, 150));
      final slots = layoutBubbles(s, 60, [
        BubbleSpec(
          id: 1,
          anchor: Offset(s.width * 0.5, area.top + 10),
          side: BubbleSide.above,
          size: const Size(260, 70),
        ),
      ], avoid: [area, beats]);
      final r = slots[1]!.rect;
      expect(r.overlaps(area), isFalse);
    });
  }
}
