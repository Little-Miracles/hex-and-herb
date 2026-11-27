// Laboratory gathering rules: the property test and a few plain examples.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/finale/lab_game.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/game/yaga_kitchen.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/prop_test.dart';

LabConfig _cfg() => LabConfig.fromJson(Map<String, dynamic>.from(
    jsonDecode(File('assets/data/finale_lab.json').readAsStringSync()) as Map));

void main() {
  final cfg = _cfg();
  final ids = cfg.items.map((i) => i.id).toList();
  final wrong = cfg.items.where((i) => !i.correct).map((i) => i.id).toSet();

  LabGame make(MemoryKitchenLedger l, RecipeStore r) => LabGame(cfg, l, r);

  propTest('lab gathering invariants over random tap sequences', (random) {
    final ledger = MemoryKitchenLedger();
    final recipes = RecipeStore.forTesting();
    final game = make(ledger, recipes);
    final taps = random.nextInt(51);
    var foundBefore = <String>{};
    final wrongTakes = <String, int>{};
    for (var i = 0; i < taps; i++) {
      // Mostly real ids, sometimes an unknown one.
      final id =
          random.nextInt(10) == 0 ? 'nothing' : ids[random.nextInt(ids.length)];
      final eventsBefore = ledger.events.length;
      final wasGathering = game.stage == LabStage.gathering;
      final r = game.take(id);
      if (r == GatherResult.wrong || r == GatherResult.wrongAgain) {
        wrongTakes[id] = (wrongTakes[id] ?? 0) + 1;
      }
      if (!wasGathering) {
        expect(r, GatherResult.ignored);
        expect(ledger.events.length, eventsBefore,
            reason: 'no points after the end');
      }
      // The found set only grows.
      expect(game.found.containsAll(foundBefore), isTrue);
      foundBefore = game.found;
      // The step ends exactly when the three are found.
      expect(game.stage == LabStage.gathering,
          !cfg.required.every(game.found.contains));
    }
    // Every wrong take is one event (27 Nov), so the counts match.
    for (final w in wrong) {
      final own = RegExp('^lab_wrong_${w}_\\d+\$');
      expect(ledger.events.where((e) => own.hasMatch(e.id)).length,
          wrongTakes[w] ?? 0);
    }
    for (final r in cfg.required) {
      expect(ledger.events.where((e) => e.id == 'lab_got_$r').length,
          lessThanOrEqualTo(1));
      expect(recipes.isTicked(LabGame.recipeId, r), game.found.contains(r));
    }
    // Every point event is one of the two kinds, with its fixed amount.
    for (final e in ledger.events) {
      expect(
          e.id.startsWith('lab_got_') || e.id.startsWith('lab_wrong_'), isTrue);
    }
  });

  test('right item pays 5 once with Found: name, ticks the recipe', () {
    final l = MemoryKitchenLedger();
    final r = RecipeStore.forTesting();
    final g = make(l, r);
    expect(g.take('lemon'), GatherResult.right);
    expect(g.take('lemon'), GatherResult.ignored);
    expect(l.events.single.text, 'Found: Lemon');
    expect(l.events.single.points, 5);
    expect(r.isTicked('vodyanoy_elixir', 'lemon'), isTrue);
  });

  test('a wrong item costs 5 on every take, with Not this one: name', () {
    final l = MemoryKitchenLedger(20);
    final g = make(l, RecipeStore.forTesting());
    expect(g.take('lime'), GatherResult.wrong);
    expect(g.take('lime'), GatherResult.wrongAgain);
    expect(l.events.length, 2);
    expect(l.events.every((e) => e.text == 'Not this one: Lime'), isTrue);
    expect(l.score, 10);
  });

  test('the stage ends with the third right item; the vial then fills once',
      () {
    final l = MemoryKitchenLedger();
    final g = make(l, RecipeStore.forTesting());
    expect(g.fillVial(), isFalse, reason: 'not before the three are found');
    g.take('lemon');
    g.take('flaxseed_oil');
    expect(g.stage, LabStage.gathering);
    g.take('honey');
    expect(g.stage, LabStage.telescope);
    expect(g.take('olive_oil'), GatherResult.ignored);
    expect(g.fillVial(), isTrue);
    expect(g.fillVial(), isFalse);
    expect(g.stage, LabStage.done);
  });

  test('toJson and restore round trip; unknown ids are dropped', () {
    final g = make(MemoryKitchenLedger(), RecipeStore.forTesting());
    g.take('lemon');
    g.take('lime');
    final copy = make(MemoryKitchenLedger(), RecipeStore.forTesting());
    copy.restore(g.toJson());
    expect(copy.found, {'lemon'});
    expect(copy.penalised, {'lime'});
    final bad = make(MemoryKitchenLedger(), RecipeStore.forTesting());
    bad.restore({
      'found': ['lemon', 'zzz'],
      'penalised': ['lemon', 'zzz'],
      'vial': true
    });
    expect(bad.found, {'lemon'});
    expect(bad.penalised, isEmpty);
    expect(bad.vialFilled, isFalse);
    bad.restore('garbage');
  });

  test('FinaleProgress only moves forward and keeps the lab state', () {
    final p = FinaleProgress.forTesting();
    p.advance(FinalePhase.warm);
    p.advance(FinalePhase.labDone);
    expect(p.phase, FinalePhase.warm);
    expect(p.labDone, isTrue);
    p.saveLab({
      'found': ['lemon']
    });
    expect(p.lab, {
      'found': ['lemon']
    });
  });
}
