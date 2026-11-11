// The ropes screen is balanced: ropes and creatures fill the middle, the hint
// and the candle sit low, and the apprentice's dark line is gone.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/rope_round.dart';
import 'package:hex_and_herb/widgets/rope_stage.dart';
import 'package:hex_and_herb/widgets/story_bubble.dart';

import '../helpers/road_rig.dart';

const _sizes = [Size(390, 844), Size(1032, 1574)];

Rect _creatureRect(WidgetTester tester, int rope) => tester.getRect(
    find.descendant(
        of: find.byKey(ValueKey<String>('rope_$rope')),
        matching: find.byWidgetPredicate((w) => w.key is ValueKey<Creature>)));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in _sizes) {
    final name = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('$name: hint and candle low, creatures spread, ropes clear',
        (tester) async {
      final rig = await pumpRoad(tester, size);
      final cfg = rig.cfg.ropes;
      final peak = [0.0, 0.0, 0.0]; // lowest centre of each creature, in px
      for (var t = 0; t < 3200; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
        for (var i = 0; i < 3; i++) {
          if (find.byKey(ValueKey<String>('rope_$i')).evaluate().isEmpty) {
            continue;
          }
          final y = _creatureRect(tester, i).center.dy;
          if (y > peak[i]) peak[i] = y;
        }
      }

      // Creatures: left 0.38, middle 0.55, right 0.45 of the height.
      const wanted = [0.38, 0.55, 0.45];
      for (var i = 0; i < 3; i++) {
        expect(peak[i] / size.height, closeTo(wanted[i], 0.03),
            reason: 'creature on rope $i');
        expect(peak[i] / size.height, greaterThan(0.3),
            reason: 'no creature high at the top');
      }

      // Hint and candle: the bottom block.
      final hint = tester.getRect(find.byKey(RopeStage.hintKey));
      final candle = tester.getRect(find.byKey(RopeStage.candleKey));
      expect(hint.top, greaterThan(size.height * 0.75));
      expect(candle.top, greaterThan(size.height * 0.75));
      expect(candle.bottom, lessThanOrEqualTo(size.height * 0.95));
      expect(hint.width, lessThanOrEqualTo(size.width * 0.8 + 1));
      expect(candle.top, greaterThanOrEqualTo(hint.bottom));

      // The candle is clear of every rope line.
      for (final r in cfg.ropes) {
        final x = r.x * size.width;
        final line = Rect.fromLTRB(x - 2, 0, x + 2, size.height);
        expect(candle.overlaps(line), isFalse);
        // 40 px where there is room; a 390 px phone has only 38.5 px each
        // side between the 40 px candle and the ropes.
        expect(candle.left >= x + 38 || candle.right <= x - 38, isTrue,
            reason: 'candle too close to the rope at $x');
      }

      // Nothing but ropes between the top bar and the creatures.
      expect(find.byType(BubbleStage), findsNothing);
      await leaveRoad(tester);
    });

    testWidgets('$name: the apprentice bubble is gone while the ropes are up',
        (tester) async {
      final rig = await pumpRoad(tester, size, startAtRopes: false);
      final line = rig.cfg.texts['apprentice_dark']!;
      var sawBubble = false;
      var ropesUp = false;
      for (var t = 0; t < 40000 && !ropesUp; t += 100) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find.byType(BubbleStage).evaluate().isNotEmpty) sawBubble = true;
        ropesUp = find.byType(RopeStage).evaluate().isNotEmpty;
      }
      expect(sawBubble, isTrue, reason: 'the apprentice speaks in the dark');
      expect(ropesUp, isTrue);
      for (var t = 0; t < 12000; t += 100) {
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(BubbleStage), findsNothing);
        expect(find.text(line), findsNothing);
      }
      await leaveRoad(tester);
    });
  }
}
