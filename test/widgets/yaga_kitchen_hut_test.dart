// Baba Yaga's kitchen on the hut screen: the hut opens, taps land on the
// right bundle on two screen sizes, the cupboard opens and closes, chopping
// and the vessels work, and nothing gathered is lost.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/yaga_kitchen_config.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/hut_hit.dart';
import 'package:hex_and_herb/game/hut_exit.dart';
import 'package:hex_and_herb/game/jar_placement.dart';
import 'package:hex_and_herb/game/hut_guide_layout.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/yaga_kitchen.dart';
import 'package:hex_and_herb/screens/yaga_hut_screen.dart';
import 'package:hex_and_herb/widgets/exit_question.dart';
import 'package:hex_and_herb/widgets/herb_motion.dart';
import 'package:hex_and_herb/widgets/hut_spots.dart';
import 'package:hex_and_herb/widgets/jar_zoom.dart';
import 'package:hex_and_herb/widgets/score_counter.dart';
import 'package:hex_and_herb/widgets/yaga_guide_figure.dart';
import 'package:hex_and_herb/widgets/kitchen_table.dart';
import 'package:hex_and_herb/widgets/placeholder_asset.dart';
import 'package:hex_and_herb/widgets/skeleton_pop.dart';
import 'package:hex_and_herb/widgets/story_bubble.dart';
import 'package:hex_and_herb/widgets/yaga_cupboard.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/road_rig.dart';

/// All text on screen, one line per `RichText`.
String allText(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((w) => w.text.toPlainText())
    .join('\n');

class _Rig {
  _Rig(this.kc, this.ledger, this.game, this.size);
  final YagaKitchenConfig kc;
  final MemoryKitchenLedger ledger;
  final KitchenGame game;
  final Size size;
}

Future<_Rig> _pump(
  WidgetTester tester,
  Size size, {
  bool Function(KitchenGame game)? prepare,
  int seed = 1,
  KitchenGame? useGame,
  bool glide = true,
  JarPlacement? placement,
  GlobalKey<NavigatorState>? navKey,
  List<Object?>? popped,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final road = await prepareRoad(tester);
  final kc = kitchenConfig();
  final ledger = MemoryKitchenLedger(10);
  final game = useGame ?? KitchenGame(kc, ledger);
  if (prepare != null) prepare(game);
  await tester.pumpWidget(LanguageScope(
    notifier: LanguageState(),
    child: AudioStateScope(
      notifier: AudioState(),
      child: MaterialApp(
        navigatorKey: navKey,
        home: popped == null
            ? YagaHutScreen(
                config: road,
                kitchen: kc,
                game: game,
                random: Random(seed),
                placement: placement ?? _placementWith(kc, ginger: 'cupboard', turmeric: 'table'))
            : Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: TextButton(
                      key: const Key('open_hut'),
                      onPressed: () async {
                        popped.add(await Navigator.of(context).push<Object?>(
                            MaterialPageRoute<Object?>(
                                builder: (_) => YagaHutScreen(
                                    config: road,
                                    kitchen: kc,
                                    game: game,
                                    random: Random(seed),
                                    placement: placement ??
                                        _placementWith(kc,
                                            ginger: 'cupboard',
                                            turmeric: 'table')))));
                      },
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
      ),
    ),
  ));
  await tester.pump();
  if (glide) await pumpFor(tester, road.hut.glideMs + 300);
  return _Rig(kc, ledger, game, size);
}

/// A placement with ginger and turmeric where the test wants them; the rest
/// are decoys in a fixed order.
JarPlacement _placementWith(YagaKitchenConfig kc,
    {required String ginger, required String turmeric}) {
  final decoys = kc.decoyJars;
  var next = 0;
  final spots = <String, String>{};
  String? at(String place) =>
      place == ginger ? 'ginger' : (place == turmeric ? 'turmeric' : null);
  for (final s in kc.jarSpots) {
    spots[s.id] = at(s.id) ?? decoys[next++].item;
  }
  final cupboard = <JarDef>[
    if (at('cupboard') != null) kc.jar('jar_${at('cupboard')}')!,
  ];
  while (cupboard.length < 8) {
    cupboard.add(decoys[next++]);
  }
  return JarPlacement(spots, cupboard);
}

PictureMap _map(WidgetTester tester, _Rig rig) {
  final image = tester.widget<Image>(find.byKey(const Key('hut_picture')));
  return PictureMap(
      rig.size, image.alignment.resolve(TextDirection.ltr), rig.kc.picture);
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

void main() {
  testWidgets('the hut has the same exit button as the lab, always in the bar',
      (tester) async {
    await _pump(tester, const Size(390, 844));
    final button = find.byKey(ExitDoorButton.buttonKey);
    expect(button, findsOneWidget);
    expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(44));
    await tester.tap(button);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ExitQuestion), findsOneWidget);
    await _leave(tester);
  });

  testWidgets('the hut opens: picture, no placeholder, Yaga gives step 1',
      (tester) async {
    await _pump(tester, const Size(1280, 800));
    expect(find.byKey(const Key('hut_picture')), findsOneWidget);
    expect(find.byType(PlaceholderWidget), findsNothing);
    expect(find.byKey(const Key('aloe_leaf')), findsOneWidget);

    // The apprentice speaks first, then Yaga.
    await pumpFor(tester, 9000);
    final entries =
        tester.widget<BubbleStage>(find.byType(BubbleStage)).entries;
    expect(entries.map((e) => e.speaker), contains('yaga'));
    expect(entries.firstWhere((e) => e.speaker == 'yaga').text,
        'Three herbs hang under my ceiling: thyme, marjoram and rosemary. Bring them down!');
    await _leave(tester);
  });

  for (final size in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('hit map ${size.width.toInt()}x${size.height.toInt()}: '
        'a tap lands on its own bundle', (tester) async {
      final rig = await _pump(tester, size);
      final map = _map(tester, rig);
      final areas = activeAreas(rig.game, rig.kc);

      var checked = 0;
      for (final h in rig.kc.herbs) {
        final screen = map.rectToScreen(h.rect);
        final visible = Offset.zero & size;
        if (!visible.contains(screen.center) ||
            screen.center.dy < 60 ||
            screen.center.dy > size.height - 120) {
          continue;
        }
        // The map sends the point back to the same bundle.
        expect(pickHit(areas, map.toPicture(screen.center))?.id, h.id,
            reason: h.id);
        checked++;
      }
      expect(checked, greaterThanOrEqualTo(6));

      // Real taps: the wrong wormwood (h2) and the right thyme (h1).
      await tester.tapAt(map.toScreen(rig.kc.herb('h2')!.rect.center));
      await tester.pump();
      expect(rig.game.penalised, contains('bundle:h2'));
      expect(rig.ledger.events.last.text, 'wormwood');
      expect(rig.ledger.events.last.points, -1);
      expect(find.byType(HerbMotionView), findsOneWidget);

      await tester.tapAt(map.toScreen(rig.kc.herb('h1')!.rect.center));
      await tester.pump();
      expect(rig.game.has('thyme'), isTrue);
      expect(rig.ledger.score, 10 - 1 + 5);

      // The wrong bundle again: still no second penalty.
      await tester.tapAt(map.toScreen(rig.kc.herb('h2')!.rect.center));
      await tester.pump();
      expect(rig.ledger.events.where((e) => e.points < 0), hasLength(1));

      // The wrong bundle's line and the skeleton that points.
      await pumpFor(tester, 500);
      expect(find.byType(SkeletonPop), findsWidgets);
      await _leave(tester);
    });
  }

  testWidgets('a bundle that comes off leaves a dark gap, and stays gone',
      (tester) async {
    final rig = await _pump(tester, const Size(1280, 800));
    final map = _map(tester, rig);
    await tester.tapAt(map.toScreen(rig.kc.herb('h3')!.rect.center));
    await pumpFor(tester, 300);
    var gaps = tester.widget<HerbGaps>(find.byType(HerbGaps));
    expect(gaps.rects, [rig.kc.herb('h3')!.rect]);
    await pumpFor(tester, 2500);
    expect(find.byType(HerbMotionView), findsNothing);

    // Tapping the gap does nothing more.
    final before = rig.ledger.events.length;
    await tester.tapAt(map.toScreen(rig.kc.herb('h3')!.rect.center));
    await pumpFor(tester, 100);
    expect(rig.ledger.events.length, before);
    await _leave(tester);
  });

  testWidgets('the aloe on the table joins the gathered set', (tester) async {
    final rig = await _pump(tester, const Size(1280, 800));
    final map = _map(tester, rig);
    await tester.tapAt(map.toScreen(rig.kc.aloe.center));
    await pumpFor(tester, 200);
    expect(rig.game.has('aloe_gel'), isTrue);
    expect(find.byKey(const Key('aloe_leaf')), findsNothing);
    await pumpFor(tester, 1500);
    await _leave(tester);
  });

  testWidgets('the cupboard opens from a shelf, shows eight jars, and closes',
      (tester) async {
    final rig = await _pump(tester, const Size(1280, 800));
    final map = _map(tester, rig);
    expect(find.byKey(const Key('cupboard')), findsNothing);

    await tester.tapAt(map.toScreen(rig.kc.shelves.first.rect.center));
    await pumpFor(tester, 200);
    expect(find.byType(YagaCupboard), findsOneWidget);
    final inCupboard = tester.widget<YagaCupboard>(find.byType(YagaCupboard)).jars;
    expect(inCupboard, hasLength(8));
    for (final j in inCupboard) {
      expect(find.byKey(ValueKey(j.id)), findsOneWidget, reason: j.id);
    }
    expect(inCupboard.where((j) => j.correct).map((j) => j.item), ['ginger']);

    // A decoy rattles and costs a point once.
    final decoy = inCupboard.firstWhere((j) => !j.correct);
    await tester.tap(find.byKey(ValueKey(decoy.id)));
    await pumpFor(tester, 100);
    await tester.tap(find.byKey(ValueKey(decoy.id)));
    await pumpFor(tester, 700);
    expect(rig.ledger.events.where((e) => e.points < 0), hasLength(1));

    // A right jar goes to the satchel.
    await tester.tap(find.byKey(const ValueKey('jar_ginger')));
    await pumpFor(tester, 200);
    expect(rig.game.has('ginger'), isTrue);

    await tester.tap(find.byKey(const Key('cupboard_close')));
    await pumpFor(tester, 1200);
    expect(find.byType(YagaCupboard), findsNothing);
    await _leave(tester);
  });

  testWidgets('the cupboard closes by itself when its right jar is taken',
      (tester) async {
    final rig = await _pump(tester, const Size(390, 844));
    final map = _map(tester, rig);
    // On a narrow screen only the right shelf is in view.
    final shelf = map
        .rectToScreen(rig.kc.shelves.last.rect)
        .intersect(Offset.zero & rig.size);
    await tester.tapAt(shelf.center);
    await pumpFor(tester, 200);
    expect(find.byType(YagaCupboard), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('jar_ginger')));
    await pumpFor(tester, 2000);
    expect(find.byType(YagaCupboard), findsNothing);
    expect(rig.game.has('ginger'), isTrue);
    await _leave(tester);
  });

  testWidgets('chopping, a wrong vessel (borscht), then the carved box',
      (tester) async {
    final rig = await _pump(tester, const Size(1280, 800),
        prepare: (g) {
      gatherAll(g);
      return true;
    });
    expect(rig.game.stage, KitchenStage.chopping);
    expect(find.byKey(const Key('chop_board')), findsOneWidget);
    expect(find.byKey(const Key('vessel_box')), findsNothing);

    // One swipe and four taps.
    await tester.drag(find.byKey(const Key('chop_board')), const Offset(140, 0));
    await pumpFor(tester, 600);
    expect(rig.game.strokes, 1);
    for (var i = 2; i <= 5; i++) {
      await tester.tap(find.byKey(const Key('chop_board')));
      await pumpFor(tester, 600);
      expect(rig.game.strokes, i);
    }
    expect(rig.game.stage, KitchenStage.vessels);
    await pumpFor(tester, 1600); // the vessels slide onto the table
    expect(find.byKey(const Key('vessel_pot')), findsOneWidget);
    expect(find.byKey(const Key('vessel_bowl')), findsOneWidget);
    expect(find.byKey(const Key('vessel_box')), findsOneWidget);

    // Clay pot: borscht, one point, try again.
    final score = rig.ledger.score;
    await tester.tap(find.byKey(const Key('vessel_pot')));
    await pumpFor(tester, 800);
    expect(rig.ledger.score, score - 1);
    final entries =
        tester.widget<BubbleStage>(find.byType(BubbleStage)).entries;
    expect(entries.map((e) => e.text),
        contains('Borscht! I asked for a potion, not dinner. Well\u2026 eat, you are thin.'));
    await pumpFor(tester, 3500);
    expect(find.byKey(const Key('herb_pile')), findsOneWidget,
        reason: 'the chopped herbs are back on the board');
    expect(rig.game.stage, KitchenStage.vessels);

    // Dragging the herbs onto the bowl works too.
    await tester.drag(find.byKey(const Key('herb_pile')),
        tester.getCenter(find.byKey(const Key('vessel_bowl'))) -
            tester.getCenter(find.byKey(const Key('herb_pile'))));
    await pumpFor(tester, 800);
    expect(rig.game.penalised, contains('vessel:bowl'));
    await pumpFor(tester, 3500);

    // The carved box makes the base.
    final before = rig.ledger.score;
    await tester.tap(find.byKey(const Key('vessel_box')));
    await pumpFor(tester, 4000);
    expect(rig.game.baseMade, isTrue);
    expect(rig.ledger.score, before + 20);
    final lines =
        tester.widget<BubbleStage>(find.byType(BubbleStage)).entries;
    expect(lines.map((e) => e.text),
        contains('Now that is a base! Take it to the Magician \u2014 he lacks the rest.'));
    await pumpFor(tester, 2000);
    expect(find.byType(KitchenTable), findsOneWidget);
    expect(find.byKey(const Key('chop_board')), findsNothing);
    await _leave(tester);
  });

  testWidgets('coming back finds the gathered herbs gathered', (tester) async {
    final kc = kitchenConfig();
    final ledger = MemoryKitchenLedger(10);
    final game = KitchenGame(kc, ledger);
    game.tapBundle('h1');
    game.tapBundle('h5');
    game.tapJar('jar_ginger');

    final rig = await _pump(tester, const Size(1280, 800), useGame: game);
    final gaps = tester.widget<HerbGaps>(find.byType(HerbGaps));
    expect(gaps.rects.toSet(),
        {kc.herb('h1')!.rect, kc.herb('h5')!.rect});
    // Baba Yaga says the step the kitchen is at (still step 1: one herb left).
    await pumpUntil(
        tester,
        () =>
            find.byType(BubbleStage).evaluate().isNotEmpty &&
            tester
                .widget<BubbleStage>(find.byType(BubbleStage))
                .entries
                .any((e) => e.speaker == 'yaga'),
        9000,
        step: 100);
    final lines = tester.widget<BubbleStage>(find.byType(BubbleStage)).entries;
    expect(lines.firstWhere((e) => e.speaker == 'yaga').text,
        startsWith('Three herbs hang under my ceiling'));
    expect(rig.game.gathered, {'thyme', 'marjoram', 'ginger'});
    await _leave(tester);
  });

  group('the guided hut', () {
    BubbleEntry? yagaLine(WidgetTester tester) {
      final f = find.byType(BubbleStage);
      if (f.evaluate().isEmpty) return null;
      for (final e in tester.widget<BubbleStage>(f).entries) {
        if (e.speaker == 'yaga') return e;
      }
      return null;
    }

    testWidgets('Baba Yaga stands in the hut: size, shadow, breath, tilt, tail',
        (tester) async {
      final rig = await _pump(tester, const Size(1280, 800));
      final fig = tester.widget<YagaGuideFigure>(find.byKey(YagaGuideFigure.figureKey));
      final map0 = _map(tester, rig);
      expect(
          fig.layout.sprite.height,
          closeTo(
              rig.kc.guide.heightFraction * rig.kc.picture.height * map0.scale,
              0.5));
      expect(rig.kc.guide.heightFraction, inInclusiveRange(0.70, 0.78));
      expect(find.byKey(YagaGuideFigure.shadowKey), findsOneWidget);

      // She breathes: scale between 1.00 and 1.015, and it changes.
      final scales = <double>{};
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        final t = tester
            .widgetList<Transform>(find.descendant(
                of: find.byKey(YagaGuideFigure.figureKey),
                matching: find.byType(Transform)))
            .first;
        final k = t.transform.getMaxScaleOnAxis();
        expect(k, inInclusiveRange(1.0, 1.0151));
        scales.add((k * 1e5).round() / 1e5);
      }
      expect(scales.length, greaterThan(3));

      // Her bubble tail stops at her face, on the side away from the edge.
      await pumpUntil(tester, () => yagaLine(tester) != null, 12000, step: 100);
      final line = yagaLine(tester)!;
      final a = line.anchor;
      final face = GuideLayout.compute(_map(tester, rig), rig.kc.guide,
              rig.kc.guide.point, fig.side)
          .face;
      expect(a.x * rig.size.width, closeTo(face.center.dx, 0.5));
      expect(a.y * rig.size.height, closeTo(face.center.dy, 0.5));
      expect(a.faceW * rig.size.height, closeTo(face.width, 0.5));
      expect(a.faceH * rig.size.height, closeTo(face.height, 0.5));
      expect(a.side, fig.side == 'left' ? 'right' : 'left');

      // While she speaks she tilts toward the player.
      await pumpFor(tester, 600);
      final tilt = tester
          .widgetList<Transform>(find.descendant(
              of: find.byKey(YagaGuideFigure.figureKey),
              matching: find.byType(Transform)))
          .map((t) => t.transform.storage[1].abs())
          .reduce(max);
      expect(tilt, greaterThan(0.01));
      await _leave(tester);
    });

    testWidgets('every bundle that can be picked sways; the list ticks',
        (tester) async {
      final rig = await _pump(tester, const Size(1280, 800));
      for (final h in rig.kc.herbs) {
        expect(find.byKey(ValueKey('sway_${h.id}')), findsOneWidget,
            reason: h.id);
      }
      expect(rig.kc.herbs.where((h) => h.drawn != null), hasLength(6));
      // Two moments: the angles differ.
      final first = tester
          .widget<Transform>(find.descendant(
              of: find.byKey(const ValueKey('sway_h2')),
              matching: find.byType(Transform)).first)
          .transform
          .storage[1];
      await tester.pump(const Duration(milliseconds: 700));
      final second = tester
          .widget<Transform>(find.descendant(
              of: find.byKey(const ValueKey('sway_h2')),
              matching: find.byType(Transform)).first)
          .transform
          .storage[1];
      expect(first, isNot(second));

      // The list: six grey icons, none ticked.
      for (final id in rig.kc.guide.list) {
        expect(find.byKey(IngredientList.iconKey(id)), findsOneWidget);
        expect(find.byKey(IngredientList.tickKey(id)), findsNothing);
      }
      rig.game.tapBundle('h1');
      await pumpFor(tester, 300);
      expect(find.byKey(IngredientList.tickKey('thyme')), findsOneWidget);
      expect(find.byKey(IngredientList.tickKey('rosemary')), findsNothing);
      // The picked bundle no longer sways.
      await pumpFor(tester, 1500);
      expect(find.byKey(const ValueKey('sway_h1')), findsNothing);
      expect(find.byKey(const ValueKey('sway_h13')), findsOneWidget);
      await _leave(tester);
    });

    testWidgets('steps follow each other: step 1, then step 2 with its glow',
        (tester) async {
      final rig = await _pump(tester, const Size(1280, 800));
      await pumpUntil(tester, () => yagaLine(tester) != null, 12000, step: 100);
      expect(find.byKey(const Key('step_glow')), findsOneWidget);
      rig.game
        ..tapBundle('h1')
        ..tapBundle('h3')
        ..tapBundle('h5');
      await pumpFor(tester, 300);
      expect(yagaLine(tester)!.text,
          'Good eyes! Now my jars: find the ginger and the turmeric. My jars are everywhere, look around!');
      // She holds the herbs now.
      expect(find.byKey(const ValueKey('yaga_guide_herbs')), findsWidgets);
      rig.game
        ..tapJar('jar_ginger')
        ..tapJar('jar_turmeric');
      await pumpFor(tester, 300);
      expect(yagaLine(tester)!.text, 'The aloe lies on my table. Take it.');
      rig.game.tapAloe();
      await pumpFor(tester, 300);
      expect(yagaLine(tester)!.text,
          'Now chop! Quick, before the fire gets bored.');
      expect(find.byKey(KitchenTable.boardGlowKey), findsOneWidget);
      expect(find.byKey(KitchenTable.vesselsGlowKey), findsNothing);
      await _leave(tester);
    });

    testWidgets('after 12 s of waiting she repeats the step in other words',
        (tester) async {
      await _pump(tester, const Size(1280, 800));
      await pumpUntil(tester, () => yagaLine(tester) != null, 12000, step: 100);
      expect(yagaLine(tester)!.text, startsWith('Three herbs hang'));
      await pumpUntil(
          tester,
          () => yagaLine(tester)?.text == 'Look up, child! The bundles under the ceiling.',
          30000,
          step: 100);
      expect(yagaLine(tester)!.text, 'Look up, child! The bundles under the ceiling.');
      await _leave(tester);
    });

    testWidgets('the vessels slide onto the table one by one', (tester) async {
      final rig = await _pump(tester, const Size(1280, 800), prepare: (g) {
        gatherAll(g);
        return true;
      });
      double opacityOf(String id) {
        final o = find
            .ancestor(
                of: find.byKey(Key('vessel_$id')), matching: find.byType(Opacity))
            .first;
        return tester.widget<Opacity>(o).opacity;
      }

      for (var i = 0; i < rig.kc.strokes; i++) {
        rig.game.chop();
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final early = [for (final v in rig.kc.vessels) opacityOf(v.id)];
      expect(early.first, greaterThan(early.last),
          reason: 'the first lands before the last');
      await pumpFor(tester, 1600);
      for (final v in rig.kc.vessels) {
        expect(opacityOf(v.id), 1.0);
      }
      expect(yagaLine(tester)!.text,
          'Put it where magic keeps. Only one of those keeps magic!');
      expect(find.byKey(KitchenTable.vesselsGlowKey), findsOneWidget);
      await _leave(tester);
    });

    testWidgets('a jar spot: closer, right goes to the satchel, spot empty',
        (tester) async {
      final rig = await _pump(tester, const Size(1280, 800));
      final map = _map(tester, rig);
      final spot = rig.kc.jarSpots.firstWhere((s) => s.id == 'table');
      expect(find.byKey(JarSpotsLayer.spotKey('table')), findsOneWidget);
      await tester.tapAt(map.toScreen(spot.rect.center));
      await pumpFor(tester, 300);
      expect(find.byKey(JarZoom.zoomKey), findsOneWidget);
      expect(rig.game.has('turmeric'), isFalse, reason: 'not yet answered');
      await pumpFor(tester, 1200);
      expect(rig.game.has('turmeric'), isTrue);
      expect(rig.ledger.events.last.points, 5);
      expect(find.byKey(JarZoom.zoomKey), findsNothing);
      await pumpFor(tester, 1500);
      expect(find.byKey(JarSpotsLayer.spotKey('table')), findsNothing,
          reason: 'its place stays empty');
      await _leave(tester);
    });

    testWidgets('a wrong jar shakes, speaks, costs one point once, rim dims',
        (tester) async {
      final rig = await _pump(tester, const Size(1280, 800));
      final map = _map(tester, rig);
      final spot = rig.kc.jarSpots.firstWhere((s) => s.id == 'sill');
      RimGlow rim() => tester.widget<RimGlow>(find.descendant(
          of: find.byKey(JarSpotsLayer.spotKey('sill')),
          matching: find.byType(RimGlow)));
      expect(rim().dim, isFalse, reason: 'a jar to try glows');
      await tester.tapAt(map.toScreen(spot.rect.center));
      await pumpFor(tester, 2200);
      expect(rig.ledger.events.where((e) => e.points < 0), hasLength(1));
      expect(rig.ledger.events.last.points, -1);
      expect(rim().dim, isTrue, reason: 'tried and wrong');
      expect(rig.game.gathered, isEmpty);
      final line = tester
          .widget<BubbleStage>(find.byType(BubbleStage))
          .entries
          .map((e) => e.text)
          .toList();
      expect(line.any((t) => t != 'TODO: text from author' && t.isNotEmpty), isTrue);
      expect(allText(tester), isNot(contains('TODO: text from author')));
      // Again: the line again, no second point.
      await tester.tapAt(map.toScreen(spot.rect.center));
      await pumpFor(tester, 2200);
      expect(rig.ledger.events.where((e) => e.points < 0), hasLength(1));
      await _leave(tester);
    });

    testWidgets('the bucket holds rubbish: its line, one point once',
        (tester) async {
      final rig = await _pump(tester, const Size(1280, 800));
      // Look at the left of the room.
      await tester.dragFrom(const Offset(300, 400), const Offset(700, 0));
      await pumpFor(tester, 300);
      final map = _map(tester, rig);
      expect(find.byKey(JarSpotsLayer.spotKey('bucket')), findsOneWidget);
      await tester.tapAt(map.toScreen(rig.kc.bucket.hitRect.center));
      await pumpFor(tester, 1000);
      expect(find.byKey(JarZoom.zoomKey), findsOneWidget);
      await pumpFor(tester, 2500);
      expect(rig.ledger.events.where((e) => e.points < 0), hasLength(1));
      expect(rig.ledger.events.last.text, 'rubbish');
      await _leave(tester);
    });

    testWidgets('the hut door asks; Stay closes, Yes goes back with progress',
        (tester) async {
      final popped = <Object?>[];
      final rig = await _pump(tester, const Size(1280, 800),
          popped: popped, glide: false);
      rig.game.tapBundle('h1');
      await tester.tap(find.byKey(const Key('open_hut')));
      await pumpFor(tester, 1500);
      await tester.dragFrom(const Offset(300, 400), const Offset(700, 0));
      await pumpFor(tester, 300);
      final map = _map(tester, rig);
      expect(find.byKey(ExitQuestion.questionKey), findsNothing);

      await tester.tapAt(map.toScreen(rig.kc.door.center));
      await pumpFor(tester, 300);
      expect(find.byKey(ExitQuestion.questionKey), findsOneWidget);
      expect(allText(tester), contains('Back to the crossroads?'));
      expect(allText(tester), contains('Yes'));
      expect(allText(tester), contains('Stay'));

      await tester.tap(find.byKey(ExitQuestion.stayKey));
      await pumpFor(tester, 300);
      expect(find.byKey(ExitQuestion.questionKey), findsNothing);
      expect(popped, isEmpty);

      await tester.tapAt(map.toScreen(rig.kc.door.center));
      await pumpFor(tester, 300);
      await tester.tap(find.byKey(ExitQuestion.yesKey));
      await pumpFor(tester, 1500);
      expect(popped, [HutExit.left]);
      expect(find.byType(YagaHutScreen), findsNothing);
      expect(rig.game.has('thyme'), isTrue, reason: 'progress is kept');
      expect(rig.ledger.score, 10 + 5);
      await _leave(tester);
    });

    testWidgets('the door glows once the base is made, and leaves with it',
        (tester) async {
      final popped = <Object?>[];
      final rig = await _pump(tester, const Size(1280, 800),
          popped: popped, glide: false, prepare: (g) {
        gatherAll(g);
        for (var i = 0; i < g.cfg.strokes; i++) {
          g.chop();
        }
        return true;
      });
      await tester.tap(find.byKey(const Key('open_hut')));
      await pumpFor(tester, 1500);
      expect(find.byKey(const Key('door_glow')), findsNothing);
      rig.game.chooseVessel('box');
      await pumpFor(tester, 300);
      expect(find.byKey(const Key('door_glow')), findsOneWidget);
      await tester.dragFrom(const Offset(300, 400), const Offset(700, 0));
      await pumpFor(tester, 300);
      final map = _map(tester, rig);
      await tester.tapAt(map.toScreen(rig.kc.door.center));
      await pumpFor(tester, 300);
      await tester.tap(find.byKey(ExitQuestion.yesKey));
      await pumpFor(tester, 1500);
      expect(popped, [HutExit.leftWithBase]);
      await _leave(tester);
    });

    testWidgets('the score counter is in the top bar of the hut', (tester) async {
      await _pump(tester, const Size(390, 844));
      expect(find.byKey(ScoreCounter.counterKey), findsOneWidget);
      await _leave(tester);
    });
  });
}
