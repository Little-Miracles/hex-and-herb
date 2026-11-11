// The ropes: the whisper hint, the standing candle, the one-time hand
// gesture and the short "Pull me!" bubbles beside the creatures.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/rope_round.dart';
import 'package:hex_and_herb/widgets/candle_timer.dart';
import 'package:hex_and_herb/widgets/rope_stage.dart';
import 'package:hex_and_herb/widgets/tr_text.dart' as tr;

import '../helpers/road_rig.dart';

const _sizes = [Size(1280, 800), Size(390, 844), Size(1032, 1574)];

final Finder _hint = find.byKey(RopeStage.hintKey);
final Finder _candle = find.byKey(RopeStage.candleKey);
final Finder _hand = find.byKey(RopeStage.handKey);
final Finder _bubbleText = find.text('Pull me!');

bool _ropeKey(Widget w) =>
    w.key is ValueKey<String> &&
    (w.key! as ValueKey<String>).value.startsWith('rope_') &&
    w.key != RopeStage.hintKey;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in _sizes) {
    final name = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('$name: the hint is visible while the ropes are active',
        (tester) async {
      final rig = await pumpRoad(tester, size);
      final text = rig.cfg.texts['rope_hint']!;
      expect(text,
          'Three creatures know the way. Choose one and pull it down before the candle burns out!');
      for (final ms in [200, 1500, 3000, 3000, 2000]) {
        await pumpFor(tester, ms);
        expect(_hint, findsOneWidget);
        expect(tester.widget<tr.Text>(_hint).data, text);
        final r = tester.getRect(_hint);
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(size.width));
        expect(r.top, greaterThan(size.height * 0.75), reason: 'bottom block');
        expect(r.width, lessThanOrEqualTo(size.width * 0.8 + 1));
        // No bubble and no speaker: it is not a speech bubble.
        expect(find.byKey(const Key('bubble_rect_0')), findsNothing);
        // It breathes: never fully dim.
        final o = tester
            .widget<Opacity>(
                find.ancestor(of: _hint, matching: find.byType(Opacity)).first)
            .opacity;
        expect(o, inInclusiveRange(0.6, 1.0));
      }
      await leaveRoad(tester);
    });

    testWidgets('$name: the candle stands under the hint, not on a rope',
        (tester) async {
      final rig = await pumpRoad(tester, size);
      await pumpFor(tester, 1200);
      expect(_candle, findsOneWidget);
      // Not a child of any rope (hit box or line).
      expect(
          find.ancestor(
              of: _candle, matching: find.byWidgetPredicate(_ropeKey)),
          findsNothing);
      for (var i = 0; i < 3; i++) {
        expect(
            find.descendant(
                of: find.byKey(ValueKey<String>('rope_$i')), matching: _candle),
            findsNothing);
      }
      // Right under the hint text, about 40 px tall, clear of every rope.
      final c = tester.getRect(_candle);
      final h = tester.getRect(_hint);
      expect(c.height, closeTo(rig.cfg.ropes.candle.heightPx, 1.5));
      expect(c.height, closeTo(40, 3));
      for (final rope in rig.cfg.ropes.ropes) {
        final x = rope.x * size.width;
        expect(c.left >= x + 38 || c.right <= x - 38, isTrue,
            reason: 'candle keeps 40 px from the rope at $x');
      }
      expect(c.top, greaterThanOrEqualTo(h.bottom));
      expect(c.top - h.bottom, lessThan(40));
      expect(c.top, greaterThan(size.height * 0.75));
      // It burns down over the timer (10 s), standing still.
      final f0 = tester.widget<CandleTimer>(_candle).fraction;
      final top0 = tester.getRect(_candle).top;
      await pumpFor(tester, 5000);
      final f1 = tester.widget<CandleTimer>(_candle).fraction;
      expect(f1, lessThan(f0 - 0.3));
      expect(tester.getRect(_candle).top, top0);
      await leaveRoad(tester);
    });

    testWidgets('$name: the hand gesture shows once, never again',
        (tester) async {
      final rig = await pumpRoad(tester, size);
      final path = <Offset>[];
      final opacities = <double>[];
      var seen = 0;
      var inFrames = 0;
      var wasThere = false;
      // The ropes need ~2.4 s to come down; the gesture follows.
      for (var t = 0; t < 8000; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
        final there = _hand.evaluate().isNotEmpty;
        if (there) {
          final painter = tester.widget<CustomPaint>(_hand).painter as dynamic;
          path.add(painter.at as Offset);
          opacities.add(painter.opacity as double);
          expect(painter.runtimeType.toString(), '_HandPainter');
        }
        if (there) inFrames++;
        if (there && !wasThere) seen++;
        wasThere = there;
      }
      expect(seen, 1, reason: 'one gesture');
      expect(inFrames * 50, closeTo(rig.cfg.ropes.hint.handMs, 200));
      // The glowing hand print, semi-transparent, on the middle rope, slides
      // down by the pull distance.
      expect(opacities.every((o) => o >= 0 && o <= 0.55), isTrue);
      expect(opacities.reduce((a, b) => a > b ? a : b), closeTo(0.55, 0.02));
      for (final p in path) {
        expect(p.dx, closeTo(rig.cfg.ropes.ropes[1].x * size.width, 1));
      }
      // It starts at the middle creature and slides down towards the hint.
      final mid = rig.cfg.ropes.ropes[1];
      expect(
          path.first.dy,
          closeTo(
              (mid.length -
                      rig.cfg.ropes.pullDistance +
                      rig.cfg.ropes.creatureHeight / 2) *
                  size.height,
              size.height * 0.05));
      expect(path.last.dy, greaterThan(size.height * 0.7));
      expect(path.last.dy, lessThan(size.height * RopeStage.hintTop));
      for (var i = 1; i < path.length; i++) {
        expect(path[i].dy, greaterThanOrEqualTo(path[i - 1].dy));
      }
      // A second round (the timer runs out) shows no gesture again.
      var again = 0;
      for (var t = 0; t < 14000; t += 100) {
        await tester.pump(const Duration(milliseconds: 100));
        if (_hand.evaluate().isNotEmpty) again++;
      }
      expect(again, 0);
      expect(RopeStage.gestureShown, isTrue);
      await leaveRoad(tester);
    });

    testWidgets(
        '$name: "Pull me!" bubbles come one after another for 1.5 s, '
        'beside the creature', (tester) async {
      final rig = await pumpRoad(tester, size);
      final cfg = rig.cfg;
      await tester.pump(const Duration(milliseconds: 100));
      final round = tester.widget<RopeStage>(find.byType(RopeStage)).round;
      expect(round.phase, RoundPhase.running);

      // Which creature has the bubble, sampled every 50 ms.
      final owner = <int>[];
      var maxAtOnce = 0;
      for (var t = 0; t < 7000; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
        final n = _bubbleText.evaluate().length;
        if (n > maxAtOnce) maxAtOnce = n;
        if (n == 0) {
          owner.add(-1);
          continue;
        }
        owner.add(_expectBesideCreature(tester, size, cfg.ropes.creatureHeight,
            cfg.ropes.ropes.map((r) => r.x).toList()));
      }
      expect(maxAtOnce, 1, reason: 'one bubble at a time');
      // Runs of the same owner: three bubbles, each for the configured time.
      final runs = <({int who, int ms})>[];
      for (final who in owner) {
        if (who < 0) continue;
        if (runs.isNotEmpty && runs.last.who == who) {
          runs[runs.length - 1] = (who: who, ms: runs.last.ms + 50);
        } else {
          runs.add((who: who, ms: 50));
        }
      }
      expect(runs, hasLength(3));
      expect(runs.map((r) => r.who).toSet(), hasLength(3),
          reason: 'every creature gets its bubble');
      for (final r in runs) {
        expect(r.ms, closeTo(cfg.ropes.pullBubbleMs, 150));
      }
      await leaveRoad(tester);
    });
  }
}

/// Rope index of the bubble on screen (from its key), or -1.
int _bubbleOwner(WidgetTester tester) {
  final f = find.byWidgetPredicate((w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('pull_'));
  if (f.evaluate().isEmpty) return -1;
  return int.parse((f.evaluate().first.widget.key! as ValueKey<String>)
      .value
      .split('_')
      .last);
}

/// The bubble text is beside the creature it belongs to: never over that
/// creature or its rope.
int _expectBesideCreature(
    WidgetTester tester, Size size, double heightFraction, List<double> xs) {
  final owner = _bubbleOwner(tester);
  expect(owner, greaterThanOrEqualTo(0));
  final text = tester.getRect(_bubbleText);
  final h = heightFraction * size.height;
  final creature = tester.getRect(find.descendant(
      of: find.byKey(ValueKey<String>('rope_$owner')),
      matching: find.byWidgetPredicate((w) => w.key is ValueKey<Creature>)));
  final visible = Rect.fromCenter(
      center: creature.center, width: h * 0.8, height: creature.height);
  expect(text.overlaps(visible), isFalse,
      reason: 'the bubble must not cover its creature');
  // The rope runs from the top of the screen into the creature.
  final ropeX = xs[owner] * size.width;
  final ropeEnd = creature.top + h * 0.12;
  final onRope =
      text.left < ropeX + 3 && text.right > ropeX - 3 && text.top < ropeEnd;
  expect(onRope, isFalse, reason: 'the bubble must not cover its rope');
  expect(text.left, greaterThanOrEqualTo(0));
  expect(text.right, lessThanOrEqualTo(size.width));
  // Beside it: roughly at the creature's height, on its left or right.
  expect(
      text.center.dy, inInclusiveRange(creature.top - h, creature.bottom + h));
  return owner;
}
