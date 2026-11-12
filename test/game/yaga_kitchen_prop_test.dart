// Property tests for Baba Yaga's kitchen rules and for the taps on the
// picture (pure Dart, the real data file).
import 'dart:ui';

import 'package:flutter/widgets.dart' show Alignment;
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/hut_hit.dart';
import 'package:hex_and_herb/game/yaga_kitchen.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/prop_test.dart';

void main() {
  final cfg = kitchenConfig();

  // Every tap the player can make, as a call on the game.
  final taps = <String, void Function(KitchenGame)>{
    for (final h in cfg.herbs) h.id: (g) => g.tapBundle(h.id),
    for (final j in cfg.jars) j.id: (g) => g.tapJar(j.id),
    cfg.rubbish.id: (g) => g.tapJar(cfg.rubbish.id),
    'aloe': (g) => g.tapAloe(),
    'chop': (g) => g.chop(),
    for (final v in cfg.vessels) 'vessel_${v.id}': (g) => g.chooseVessel(v.id),
  };
  final names = taps.keys.toList();

  // Feature: yaga-kitchen, Property 1: the score never counts the same wrong
  // item twice, and the gathered set only grows.
  propTest('any order of taps: a wrong item is paid once, gathered only grows',
      (random) {
    final gen = Gen(random);
    final ledger = MemoryKitchenLedger(gen.intInRange(0, 30));
    final game = KitchenGame(cfg, ledger);
    var gathered = <String>{};
    var strokes = 0;
    final count = gen.intInRange(0, 120);
    for (var i = 0; i < count; i++) {
      final scoreBefore = ledger.score;
      taps[gen.pick(names)]!(game);

      // The gathered set only grows.
      expect(game.gathered.containsAll(gathered), isTrue);
      gathered = game.gathered;
      // Strokes only grow and stop at the limit.
      expect(game.strokes, greaterThanOrEqualTo(strokes));
      expect(game.strokes, lessThanOrEqualTo(cfg.strokes));
      strokes = game.strokes;
      // The score never goes below 0.
      expect(ledger.score, greaterThanOrEqualTo(0));
      // One tap changes the score by one event at most.
      expect((ledger.score - scoreBefore).abs(),
          lessThanOrEqualTo(cfg.pointsBase));
    }
    // Every journal id was written once: no wrong item is counted twice.
    final ids = ledger.events.map((e) => e.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    // Penalties: at most one per wrong item (15 bundles, 19 jars incl. the bucket, 2 vessels).
    final penalties = ledger.events
        .where((e) =>
            e.id.startsWith('yaga_wrong_') || e.id.startsWith('yaga_borscht_'))
        .length;
    expect(penalties, lessThanOrEqualTo(15 + 19 + 2));
    expect(game.penalised.length, penalties);
    // Right things are written once each and only for the six.
    final got = ledger.events.where((e) => e.id.startsWith('yaga_got_'));
    expect(got.length, game.gathered.length);
    // The base is made at most once and only after everything was done.
    if (game.baseMade) {
      expect(game.allGathered, isTrue);
      expect(game.strokes, cfg.strokes);
      expect(ledger.events.where((e) => e.id == 'yaga_base'), hasLength(1));
    }
  });

  // Feature: yaga-kitchen, Property 2: leaving and coming back keeps
  // everything.
  propTest('save and restore gives the same kitchen', (random) {
    final gen = Gen(random);
    final game = KitchenGame(cfg, MemoryKitchenLedger(5));
    for (var i = 0; i < gen.intInRange(0, 80); i++) {
      taps[gen.pick(names)]!(game);
    }
    final again = KitchenGame(cfg, MemoryKitchenLedger(5))
      ..restore(game.toJson());
    expect(again.gathered, game.gathered);
    expect(again.penalised, game.penalised);
    expect(again.strokes, game.strokes);
    expect(again.baseMade, game.baseMade);
    expect(again.stage, game.stage);
  });

  // Feature: yaga-kitchen, Property 3: a tap lands on the smaller area.
  propTest('overlapping areas: the smaller one wins, a miss hits nothing',
      (random) {
    final gen = Gen(random);
    final game = KitchenGame(cfg, MemoryKitchenLedger(0));
    final areas = activeAreas(game, cfg);
    expect(areas, isNotEmpty);
    final p = Offset(gen.doubleInRange(0, cfg.picture.width),
        gen.doubleInRange(0, cfg.picture.height));
    final hit = pickHit(areas, p);
    final inside = areas.where((a) => a.rect.contains(p)).toList();
    if (inside.isEmpty) {
      expect(hit, isNull);
    } else {
      expect(hit, isNotNull);
      expect(hit!.rect.contains(p), isTrue);
      for (final a in inside) {
        expect(hit.area, lessThanOrEqualTo(a.area));
      }
    }
  });

  // Feature: yaga-kitchen, Property 4: the picture map is the cover
  // transform, on any screen and at any point of the glide.
  propTest('picture map: screen and picture points map back and forth',
      (random) {
    final gen = Gen(random);
    final screen = Size(gen.doubleInRange(300, 2000), gen.doubleInRange(300, 1200));
    final map = PictureMap(
        screen, Alignment(gen.doubleInRange(-1, 1), 0), cfg.picture);
    final p = Offset(gen.doubleInRange(0, cfg.picture.width),
        gen.doubleInRange(0, cfg.picture.height));
    final back = map.toPicture(map.toScreen(p));
    expect((back - p).distance, lessThan(1e-6));
    // The picture always covers the screen.
    final r = map.rectToScreen(Offset.zero & cfg.picture);
    expect(r.left, lessThanOrEqualTo(0.0001));
    expect(r.top, lessThanOrEqualTo(0.0001));
    expect(r.right, greaterThanOrEqualTo(screen.width - 0.0001));
    expect(r.bottom, greaterThanOrEqualTo(screen.height - 0.0001));
  });
}
