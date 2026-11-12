// Baba Yaga's guided kitchen without any UI: the steps, the glow of each
// step, where the jars stand on each visit, and the data files.
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/painting.dart' show Alignment;
import 'package:hex_and_herb/game/hut_hit.dart';
import 'package:hex_and_herb/game/jar_placement.dart';
import 'package:hex_and_herb/game/kitchen_guide.dart';
import 'package:hex_and_herb/game/yaga_kitchen.dart';
import 'package:hex_and_herb/widgets/hut_spots.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/prop_test.dart';

void main() {
  final cfg = kitchenConfig();

  KitchenGame fresh([int score = 10]) =>
      KitchenGame(cfg, MemoryKitchenLedger(score));

  // Feature: yaga-guide, Property 1: the steps go in order and only forward.
  propTest('steps only move forward, in order, whatever the taps', (random) {
    final gen = Gen(random);
    final game = fresh();
    final guide = KitchenGuide(game, cfg);
    final taps = <void Function()>[
      for (final h in cfg.herbs) () => game.tapBundle(h.id),
      for (final j in cfg.jars) () => game.tapJar(j.id),
      () => game.tapAloe(),
      () => game.chop(),
      for (final v in cfg.vessels) () => game.chooseVessel(v.id),
    ];
    var last = guide.step;
    expect(last, 1);
    for (var i = 0; i < 200; i++) {
      gen.pick(taps)();
      guide.update();
      expect(guide.step, greaterThanOrEqualTo(last));
      for (var s = 1; s < guide.step; s++) {
        expect(guide.done(s), isTrue, reason: 'step $s is behind us');
      }
      if (guide.step <= KitchenGuide.lastOrder) {
        expect(guide.done(guide.step), isFalse);
        expect(guide.textKey, 'step${guide.step}');
        expect(guide.againKey, 'step${guide.step}_again');
      } else {
        expect(guide.textKey, isNull);
      }
      last = guide.step;
    }
  });

  test('the right order of work walks through steps 1 to 6', () {
    final game = fresh();
    final guide = KitchenGuide(game, cfg);
    expect(guide.step, 1);
    expect(guide.glow, GuideGlow.ceiling);
    expect(guide.pose, GuidePose.point);
    game
      ..tapBundle('h1')
      ..tapBundle('h3');
    expect(guide.update(), isFalse);
    game.tapBundle('h5');
    expect(guide.update(), isTrue);
    expect(guide.step, 2);
    expect(guide.glow, GuideGlow.none, reason: 'jars glow on their own');
    expect(guide.pose, GuidePose.herbs, reason: 'she holds the found herbs');
    game.tapJar('jar_ginger');
    guide.update();
    expect(guide.pose, GuidePose.point);
    game.tapJar('jar_turmeric');
    expect(guide.update(), isTrue);
    expect(guide.step, 3);
    expect(guide.glow, GuideGlow.aloe);
    game.tapAloe();
    expect(guide.update(), isTrue);
    expect(guide.step, 4);
    expect(guide.glow, GuideGlow.board);
    for (var i = 0; i < cfg.strokes; i++) {
      game.chop();
    }
    expect(guide.update(), isTrue);
    expect(guide.step, 5);
    expect(guide.glow, GuideGlow.vessels);
    game.chooseVessel('box');
    expect(guide.update(), isTrue);
    expect(guide.step, KitchenGuide.finished);
    expect(guide.glow, GuideGlow.none);
    expect(guide.glowRects(), isEmpty);
  });

  test('a step the player already did is skipped, never repeated', () {
    final game = fresh();
    game.tapAloe(); // the aloe first
    final guide = KitchenGuide(game, cfg);
    expect(guide.step, 1);
    game
      ..tapBundle('h1')
      ..tapBundle('h3')
      ..tapBundle('h5')
      ..tapJar('jar_ginger')
      ..tapJar('jar_turmeric');
    guide.update();
    expect(guide.step, 4, reason: 'step 3 (the aloe) was done already');
  });

  test('the glow of each step is the place of that step', () {
    final game = fresh();
    final guide = KitchenGuide(game, cfg);
    final ceiling = guide.glowRects().single;
    for (final h in cfg.herbs) {
      expect(ceiling.contains(h.rect.center), isTrue, reason: h.id);
    }
    game
      ..tapBundle('h1')
      ..tapBundle('h3')
      ..tapBundle('h5');
    guide.update();
    // Step 2: no area glow, each pickable jar glows on its own.
    expect(guide.glowRects(), isEmpty);
    game
      ..tapJar('jar_ginger')
      ..tapJar('jar_turmeric');
    guide.update();
    expect(guide.glowRects(), [cfg.aloe.hitRect]);
  });

  // Feature: yaga-guide, Property 2: ginger and turmeric stand on two
  // different places each visit, and every place can be reached.
  propTest('ginger and turmeric land on different places, every time',
      (random) {
    final game = fresh();
    final p = JarPlacement.draw(cfg, game, random);
    final ginger = p.placeOf('ginger');
    final turmeric = p.placeOf('turmeric');
    expect(ginger, isNotNull);
    expect(turmeric, isNotNull);
    expect(ginger, isNot(turmeric));
    final places = {JarPlacement.cupboardId, for (final s in cfg.jarSpots) s.id};
    expect(places, contains(ginger));
    expect(places, contains(turmeric));
    // Every spot has an item; no item stands twice anywhere.
    expect(p.spotItems.keys.toSet(), {for (final s in cfg.jarSpots) s.id});
    expect(p.cupboard, hasLength(8));
    final all = [...p.spotItems.values, ...p.cupboard.map((j) => j.item)];
    expect(all.toSet(), hasLength(all.length));
    expect(all.where((i) => i == 'ginger' || i == 'turmeric'), hasLength(2));
    // The cupboard is a tap target (the shelves) and every spot has a tap
    // area, so each place can be reached.
    for (final s in cfg.jarSpots) {
      expect(s.hitRect.width, greaterThan(20));
      expect(s.hitRect.height, greaterThan(20));
    }
  });

  test('over many visits every place holds the right jars sometimes', () {
    final game = fresh();
    final seen = <String>{};
    for (var s = 0; s < 400; s++) {
      final p = JarPlacement.draw(cfg, game, Random(s));
      seen.add(p.placeOf('ginger')!);
      seen.add(p.placeOf('turmeric')!);
    }
    expect(seen, {JarPlacement.cupboardId, for (final j in cfg.jarSpots) j.id});
  });

  test('a jar that is already in the satchel is not placed again', () {
    final game = fresh()..tapJar('jar_ginger');
    final p = JarPlacement.draw(cfg, game, Random(1));
    expect(p.placeOf('ginger'), isNull);
    expect(p.placeOf('turmeric'), isNotNull);
  });

  test('jar spots keep clear of the bundles, the bucket is a real picture', () {
    for (final s in cfg.jarSpots) {
      for (final h in cfg.herbs) {
        expect(s.hitRect.overlaps(h.rect), isFalse, reason: '${s.id} ${h.id}');
      }
    }
    expect(cfg.jarSpots, hasLength(8));
    expect(File(cfg.bucket.image).existsSync(), isTrue);
    expect(cfg.bucket.image, 'assets/images/yaga_road/trash_bucket.webp');
  });

  // Feature: yaga-guide, Property 3: every bundle sways within its limits.
  propTest('every bundle sways 2 to 4 seconds a swing, a few degrees',
      (random) {
    final gen = Gen(random);
    final id = 'h${gen.intInRange(1, 400)}${gen.word()}';
    final period = SwayingBundle.periodOf(id, cfg.sway);
    expect(period, inInclusiveRange(2.0, 4.0));
    final limit = cfg.sway.degrees * pi / 180 + 1e-9;
    for (var i = 0; i < 30; i++) {
      final a = SwayingBundle.angleAt(id, cfg.sway, gen.doubleInRange(0, 600));
      expect(a.abs(), lessThanOrEqualTo(limit));
    }
    expect(cfg.sway.degrees, inInclusiveRange(1.0, 6.0));
  });

  test('Baba Yaga stands where she covers less of what can be tapped', () {
    const screen = Size(1000, 800);
    final map = PictureMap(screen, const Alignment(0, 0), cfg.picture);
    final left0 = GuideLayout.compute(map, cfg.guide, cfg.guide.point, 'left');
    final right0 = GuideLayout.compute(map, cfg.guide, cfg.guide.point, 'right');
    final onLeft = [left0.sprite.deflate(10)];
    final onRight = [right0.sprite.deflate(10)];
    expect(chooseGuideSide(map, cfg.guide, onLeft), 'right');
    expect(chooseGuideSide(map, cfg.guide, onRight), 'left');
    expect(chooseGuideSide(map, cfg.guide, const []), 'left');
  });
  test('Baba Yaga is as tall as the door and her feet stand on the floor', () {
    expect(cfg.guide.heightFraction, inInclusiveRange(0.70, 0.78));
    expect(cfg.guide.feetY, inInclusiveRange(680, 705));
    for (final size in const [Size(390, 844), Size(820, 1180), Size(1280, 800)]) {
      for (final x in const [-1.0, 0.0, 1.0]) {
        final map = PictureMap(size, Alignment(x, 0), cfg.picture);
        for (final side in const ['left', 'right']) {
          final l = GuideLayout.compute(map, cfg.guide, cfg.guide.point, side);
          expect(l.sprite.height,
              closeTo(cfg.guide.heightFraction * cfg.picture.height * map.scale, 1e-6));
          expect(l.feet.dy, closeTo(map.toScreen(Offset(0, cfg.guide.feetY)).dy, 1e-6));
          expect(l.sprite.left, greaterThanOrEqualTo(0));
          expect(l.sprite.right, lessThanOrEqualTo(size.width));
          expect(l.sprite.contains(l.face.center), isTrue);
        }
      }
    }
  });
  // No text waiting for the author is left in any data file.
  test('no "TODO: text from author" is left in any JSON under assets/data', () {
    final files = Directory('assets/data')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'));
    expect(files, isNotEmpty);
    for (final f in files) {
      expect(f.readAsStringSync().contains('TODO: text from author'), isFalse,
          reason: f.path);
    }
  });
}
