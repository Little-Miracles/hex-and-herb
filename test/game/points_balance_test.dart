// Spec points-balance: "one action, one number" (27 Nov). Pure Dart, the
// real data files.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/game/finale/lab_game.dart';
import 'package:hex_and_herb/game/finale/pour_game.dart';
import 'package:hex_and_herb/game/hut_steps.dart';
import 'package:hex_and_herb/game/points_rules.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/game/rope_round.dart';
import 'package:hex_and_herb/game/round_logic.dart';
import 'package:hex_and_herb/game/spell_choice.dart';
import 'package:hex_and_herb/game/yaga_kitchen.dart';
import 'package:hex_and_herb/game/yaga_trip.dart';
import 'package:hex_and_herb/widgets/finale/brew_bench.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/memory_ledger.dart';
import '../helpers/prop_test.dart';

Map<String, dynamic> _json(String path) =>
    Map<String, dynamic>.from(jsonDecode(File(path).readAsStringSync()) as Map);

int _int(Object? v) => (v as num).toInt();

/// The points of a journal.json entry at the first attempt.
int _journal(Map<String, dynamic> j, String id) {
  final e = (j['entries'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((e) => e['id'] == id);
  return _int((e['points'] as List).first);
}

/// The best possible run, from the data files: every right action once, no
/// mistake, the telescope bonus, the spell at the first attempt. Returns the
/// stars by part, so a failing number is easy to trace.
Map<String, int> bestRun() {
  final journal = _json('assets/data/journal.json');
  final store = _json('assets/data/storeroom.json');
  final hunt = Map<String, dynamic>.from(
      _json('assets/data/yaga_kitchen.json')['hunt'] as Map);
  final lab = _json('assets/data/finale_lab.json');
  final brew = Map<String, dynamic>.from(
      _json('assets/data/finale_brew.json')['vodyanoy'] as Map);
  final shelf = Map<String, dynamic>.from(
      _json('assets/data/academy_return.json')['shelf'] as Map);

  // The storeroom: the needed things the player packs (the book starts in
  // the satchel and pays nothing).
  final startIn = (store['items'] as List)
      .cast<Map<String, dynamic>>()
      .where((i) => i['start_in_satchel'] == true)
      .map((i) => i['id'])
      .toSet();
  final packed = ((store['needed'] as Map)['crossroads'] as List)
      .where((id) => !startIn.contains(id))
      .length;
  final storePts = packed * _int((store['points'] as Map)['needed']);

  final rightHerbs =
      (hunt['zones'] as List).where((z) => (z as Map)['right'] == true).length;
  final gifts = const HuntConfig(zones: []).doneItems.length;
  final labRight =
      (lab['items'] as List).where((i) => (i as Map)['correct'] == true).length;
  final crystals = ((lab['texts'] as Map).keys)
      .where((k) => k.toString().startsWith('stone_caught_'))
      .length;
  final rules = Map<String, dynamic>.from(
      (lab['telescope'] as Map)['rules'] as Map);
  final p = Map<String, dynamic>.from(brew['points'] as Map);
  final rounds = ((brew['rhythm'] as Map)['patterns'] as List).length;

  return {
    'academy': _journal(journal, 'academy_trust'),
    'storeroom': storePts,
    'intro': 2 * PointsRules.introRightItem +
        PointsRules.candleLit +
        _journal(journal, 'spell'),
    // Right rope, right hut spell card; right gate, right tower card.
    'roads': 4 * PointsRules.rightChoice,
    'hut': 1 /* the book opened */ +
        rightHerbs * _int(hunt['pointsHerb']) +
        _journal(journal, 'yaga_base') +
        gifts * _int(hunt['pointsGift']) +
        _int(hunt['pointsYarn']),
    'lab': labRight * _int(lab['points_right']) +
        _int(rules['fast_bonus']) +
        crystals * PointsRules.crystalCaught +
        _journal(journal, 'magician_essence'),
    'brew': _int(p['warm']) +
        (rounds - 1) * _int(p['rhythm_round']) +
        _int(p['water']) +
        _int(p['herbs']) +
        _int(p['stir']) +
        BrewBench.pouchNeeded.length * _int(p['pouch_item']) +
        _int(p['elixir']) +
        PourGame().glasses * _int(p['glass']) +
        _int(p['pepper']),
    'guest': _journal(journal, 'guest_vodyanoy'),
    'shelf': _int(shelf['leafPoints']),
  };
}

void main() {
  group('symmetry: a mistake costs what the right action pays', () {
    test('hut herb and decoy', () {
      final h = _json('assets/data/yaga_kitchen.json')['hunt'] as Map;
      expect(h['pointsDecoy'], h['pointsHerb']);
    });
    test('lab right and wrong, traps included', () {
      final lab = _json('assets/data/finale_lab.json');
      expect(lab['points_wrong'], lab['points_right']);
      for (final i in (lab['items'] as List).cast<Map>()) {
        if (i['correct'] == true) continue;
        expect(i['penalty'] ?? lab['points_wrong'], lab['points_right'],
            reason: '${i['id']}');
      }
    });
    test('crystal caught and missed', () {
      expect(PointsRules.crystalMissed, PointsRules.crystalCaught);
    });
    test('shelf right and wrong place', () {
      final s = _json('assets/data/academy_return.json')['shelf'] as Map;
      expect(s['wrongPenalty'], s['leafPoints']);
    });
    test('intro right and wrong item', () {
      expect(PointsRules.introWrongItem, PointsRules.introRightItem);
    });
    test('storeroom needed and useless', () {
      final p = _json('assets/data/storeroom.json')['points'] as Map;
      expect(-_int(p['useless']), _int(p['needed']));
    });
    test('road choices: right and wrong', () {
      expect(PointsRules.wrongChoice, PointsRules.rightChoice);
    });
  });

  group('every touch counts', () {
    final hunt = HuntConfig.forTesting();
    final decoy = hunt.zones.firstWhere((z) => !z.right).id;

    test('the same hut decoy 3 times costs 3 x its price', () {
      final cfg = HuntConfig(
          zones: hunt.zones,
          pointsDecoy: _int((_json('assets/data/yaga_kitchen.json')['hunt']
              as Map)['pointsDecoy']));
      final l = MemoryKitchenLedger(100);
      final s = HutSteps(cfg, l);
      for (var i = 0; i < 3; i++) {
        s.tapBundle(decoy);
      }
      expect(l.score, 100 - 3 * 5);
      expect(l.events, hasLength(3));
    });

    test('the same wrong lab item 3 times costs 3 x 5', () {
      final cfg = LabConfig.fromJson(_json('assets/data/finale_lab.json'));
      final l = MemoryKitchenLedger(100);
      final g = LabGame(cfg, l, RecipeStore.forTesting());
      expect(g.take('lime'), GatherResult.wrong);
      expect(g.take('lime'), GatherResult.wrongAgain);
      expect(g.take('lime'), GatherResult.wrongAgain);
      expect(l.score, 100 - 3 * 5);
    });

    // Any number of touches on any decoys: the loss is touches x price.
    propTest('hut: n decoy touches cost n x price', (random) {
      final g = Gen(random);
      final decoys =
          hunt.zones.where((z) => !z.right).map((z) => z.id).toList();
      final cfg = HuntConfig(zones: hunt.zones, pointsDecoy: 5);
      final l = MemoryKitchenLedger(1000);
      final s = HutSteps(cfg, l);
      final n = g.intInRange(0, 40);
      for (var i = 0; i < n; i++) {
        s.tapBundle(g.pick(decoys));
      }
      expect(l.score, 1000 - 5 * n);
    }, iterations: 100);
  });

  group('right choices pay', () {
    test('a right rope adds exactly 1', () {
      final l = MemoryLedger(10);
      final r = RopeRound(ledger: l, pullDistance: 100, random: Random(1))
        ..startRound();
      r.grab(r.rightCreature!);
      expect(r.drag(r.rightCreature!, 100), PullResult.right);
      expect(l.score, 11);
    });

    RopeRound atWizard(MemoryLedger l) {
      final r = RopeRound(ledger: l, pullDistance: 100, random: Random(2))
        ..startRound();
      r.grab(Creature.bat);
      r.drag(Creature.bat, 100);
      expect(r.chooseWrongOutcome(), WrongOutcome.wizardRoad);
      return r;
    }

    test('back to Baba Yaga adds 1', () {
      final l = MemoryLedger(10);
      final r = atWizard(l);
      expect(l.score, 9, reason: 'the wrong pull');
      r.wizardChoose(WizardChoice.backToYaga);
      expect(l.score, 10);
    });

    test('running off to the crossroads costs 1', () {
      final l = MemoryLedger(10);
      final r = atWizard(l);
      r.wizardChoose(WizardChoice.crossroads);
      expect(l.score, 8);
    });

    test('the right gate adds exactly 1', () {
      final l = MemoryLedger(10);
      final g = RoundLogic(
          ledger: l, holdTimeMs: 2000, percentStep: 10, trip: YagaTrip())
        ..startRound();
      g.press(g.rightGate!);
      expect(g.tick(2000), HoldEvent.completedRight);
      expect(l.score, 11);
    });

    propTest('the right spell card adds exactly 1, after any wrong cards',
        (random) {
      final l = MemoryLedger(20);
      final c = SpellChoice(ledger: l, random: random);
      final wrong = SpellCardId.values
          .where((e) => e != SpellCardId.right)
          .where((_) => random.nextBool())
          .toList();
      for (final w in wrong) {
        c.tap(w);
      }
      final before = l.score;
      expect(c.tap(SpellCardId.right), SpellTap.right);
      expect(l.score, before + 1);
      expect(before, 20 - wrong.length);
    }, iterations: 50);
  });

  group('max score of a perfect run', () {
    test('computed from the data; two hero cards are affordable', () {
      final parts = bestRun();
      final max = parts.values.fold<int>(0, (s, v) => s + v);
      // ignore: avoid_print
      print('Best run: $parts = $max');
      final cards = (_json('assets/data/academy_return.json')['cards']
              as Map)['list'] as List;
      final hero = cards
          .cast<Map>()
          .where((c) => c['id'] != 'crossroads')
          .map((c) => _int(c['price']))
          .reduce((a, b) => a > b ? a : b);
      expect(2 * hero, lessThanOrEqualTo(max));
      // The number written in the build log (27 Nov).
      expect(max, 278);
    });
  });
}
