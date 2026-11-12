// Rules of Baba Yaga's kitchen: gathering, the once-only penalty, chopping,
// the vessels, saving, and the data file.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/recipe_data.dart';
import 'package:hex_and_herb/data/yaga_kitchen_config.dart';
import 'package:hex_and_herb/game/yaga_kitchen.dart';

import '../helpers/kitchen_rig.dart';

void main() {
  late YagaKitchenConfig cfg;
  late MemoryKitchenLedger ledger;
  late KitchenGame game;

  setUp(() {
    cfg = kitchenConfig();
    ledger = MemoryKitchenLedger(10);
    game = KitchenGame(cfg, ledger);
  });

  test('a right bundle is gathered and earns the points once', () {
    expect(game.tapBundle('h1'), GatherResult.right);
    expect(game.has('thyme'), isTrue);
    expect(ledger.score, 10 + cfg.pointsRight);
    expect(ledger.events.single.text, 'thyme');
    // It is gone from the string: a second tap does nothing.
    expect(game.tapBundle('h1'), GatherResult.ignored);
    expect(ledger.events, hasLength(1));
  });

  test('a wrong bundle costs one point, and only once', () {
    expect(game.tapBundle('h2'), GatherResult.wrong);
    expect(ledger.score, 10 - cfg.pointsWrong);
    expect(game.tapBundle('h2'), GatherResult.wrongAgain);
    expect(game.tapBundle('h2'), GatherResult.wrongAgain);
    expect(ledger.score, 10 - cfg.pointsWrong);
    expect(ledger.events, hasLength(1));
    // Another wrong bundle is a new mistake.
    expect(game.tapBundle('h4'), GatherResult.wrong);
    expect(ledger.score, 10 - 2 * cfg.pointsWrong);
  });

  test('a wrong jar costs one point once; the right jars are gathered', () {
    expect(game.tapJar('jar_paprika'), GatherResult.wrong);
    expect(game.tapJar('jar_paprika'), GatherResult.wrongAgain);
    expect(ledger.score, 9);
    expect(game.tapJar('jar_ginger'), GatherResult.right);
    expect(game.tapJar('jar_turmeric'), GatherResult.right);
    expect(game.has('ginger'), isTrue);
    expect(game.has('turmeric'), isTrue);
    expect(game.tapJar('jar_nothing'), GatherResult.ignored);
  });

  test('the score never goes below zero', () {
    final poor = KitchenGame(cfg, MemoryKitchenLedger(0));
    poor.tapBundle('h2');
    poor.tapBundle('h4');
    expect((poor.ledger as MemoryKitchenLedger).score, 0);
  });

  test('all six gathered unlocks the chopping', () {
    expect(game.stage, KitchenStage.gathering);
    game.tapBundle('h1');
    game.tapBundle('h3');
    game.tapBundle('h5');
    game.tapJar('jar_ginger');
    game.tapJar('jar_turmeric');
    expect(game.stage, KitchenStage.gathering);
    expect(game.chop(), 0, reason: 'no chopping before everything is here');
    game.tapAloe();
    expect(game.allGathered, isTrue);
    expect(game.stage, KitchenStage.chopping);
  });

  test('five strokes bring the vessels; more strokes change nothing', () {
    gatherAll(game);
    for (var i = 1; i <= cfg.strokes; i++) {
      expect(game.stage, KitchenStage.chopping);
      expect(game.chop(), i);
    }
    expect(game.stage, KitchenStage.vessels);
    expect(game.chop(), cfg.strokes);
  });

  test('the carved box makes the base', () {
    gatherAll(game);
    for (var i = 0; i < cfg.strokes; i++) {
      game.chop();
    }
    final before = ledger.score;
    expect(game.chooseVessel('box'), VesselResult.base);
    expect(ledger.score, before + cfg.pointsBase);
    expect(game.baseMade, isTrue);
    expect(game.stage, KitchenStage.done);
    expect(game.chooseVessel('box'), VesselResult.ignored);
  });

  test('a wrong vessel makes borscht, costs a point once, and you try again',
      () {
    gatherAll(game);
    for (var i = 0; i < cfg.strokes; i++) {
      game.chop();
    }
    final before = ledger.score;
    expect(game.chooseVessel('pot'), VesselResult.borscht);
    expect(ledger.score, before - 1);
    expect(game.stage, KitchenStage.vessels, reason: 'the herbs come back');
    expect(game.chooseVessel('pot'), VesselResult.borschtAgain);
    expect(ledger.score, before - 1);
    expect(game.chooseVessel('bowl'), VesselResult.borscht);
    expect(ledger.score, before - 2);
    expect(game.chooseVessel('box'), VesselResult.base);
  });

  test('no vessel is taken before the chopping is done', () {
    gatherAll(game);
    expect(game.chooseVessel('box'), VesselResult.ignored);
    expect(game.baseMade, isFalse);
  });

  test('the state comes back after a restart', () {
    game.tapBundle('h1');
    game.tapBundle('h2');
    game.tapJar('jar_ginger');
    final saved = jsonDecode(jsonEncode(game.toJson()));
    final again = KitchenGame(cfg, MemoryKitchenLedger(10))..restore(saved);
    expect(again.gathered, game.gathered);
    expect(again.penalised, game.penalised);
    // The paid mistake is not paid a second time.
    expect(again.tapBundle('h2'), GatherResult.wrongAgain);

    gatherAll(game);
    for (var i = 0; i < cfg.strokes; i++) {
      game.chop();
    }
    game.chooseVessel('box');
    final done = KitchenGame(cfg, MemoryKitchenLedger(0))
      ..restore(jsonDecode(jsonEncode(game.toJson())));
    expect(done.stage, KitchenStage.done);
  });

  test('a broken save is ignored', () {
    final g = KitchenGame(cfg, MemoryKitchenLedger(0))
      ..restore({'gathered': 5})
      ..restore('nonsense')
      ..restore(null);
    expect(g.gathered, isEmpty);
  });

  group('the data file', () {
    test('required ingredients are the Yaga group of recipes.json', () {
      final json = jsonDecode(File('assets/data/recipes.json').readAsStringSync())
          as Map<String, dynamic>;
      final recipe = RecipeDef.fromJson(
          (json['recipes'] as List).first as Map<String, dynamic>);
      final yaga = recipe.groups.firstWhere((g) => g.source == 'yaga');
      expect(cfg.required, [for (final i in yaga.ingredients) i.id]);
    });

    test('18 bundles: three right, fifteen wrong; 20 jars: two right', () {
      expect(cfg.herbs, hasLength(18));
      expect(cfg.herbs.where((h) => h.drawn != null), hasLength(6));
      expect(cfg.herbs.where((h) => h.correct).map((h) => h.item).toSet(),
          {'thyme', 'rosemary', 'marjoram'});
      expect(cfg.jars, hasLength(20));
      expect(cfg.jars.where((j) => j.correct).map((j) => j.item).toSet(),
          {'ginger', 'turmeric'});
    });

    test('the texts are the author\'s, word for word', () {
      expect(cfg.texts.containsKey('order'), isFalse,
          reason: 'the single order bubble is gone');
      expect(cfg.text('step1'),
          'Three herbs hang under my ceiling: thyme, marjoram and rosemary. Bring them down!');
      expect(cfg.text('step5_again'), 'Wood with a lid keeps magic. Think!');
      expect(cfg.text('base'),
          'Now that is a base! Take it to the Magician \u2014 he lacks the rest.');
      expect(cfg.text('borscht'),
          'Borscht! I asked for a potion, not dinner. Well\u2026 eat, you are thin.');
      expect(cfg.herb('h2')!.line,
          'That\'s wormwood \u2014 it would make the Vodyanoy cry for a week!');
      expect(cfg.herb('h4')!.line,
          'Garlic? Are we cooking a potion or chasing vampires?');
      expect(cfg.jar('jar_rice')!.line,
          'Rice is for weddings. Nobody is marrying the Vodyanoy.');
      expect(cfg.rubbish.line,
          'Rummaging in my rubbish? That\'s where the last apprentice ended up!');
    });

    test('a rectangle outside the picture is rejected, naming the field', () {
      final json = jsonDecode(File('assets/data/yaga_kitchen.json').readAsStringSync())
          as Map<String, dynamic>;
      (json['herbs'] as List)[0]['rect'] = [640, 95, 2000, 195];
      expect(() => YagaKitchenConfig.fromJson(json),
          throwsA(isA<KitchenConfigError>().having((e) => e.field, 'field', 'herbs[0].rect[2]')));
    });

    test('a missing section is rejected', () {
      final json = jsonDecode(File('assets/data/yaga_kitchen.json').readAsStringSync())
          as Map<String, dynamic>;
      json.remove('timings');
      expect(() => YagaKitchenConfig.fromJson(json),
          throwsA(isA<KitchenConfigError>()));
    });
  });
}
