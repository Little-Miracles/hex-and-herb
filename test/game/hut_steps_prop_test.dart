// Property tests for the hut quest rules (pure Dart).
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/hut_steps.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/prop_test.dart';

void main() {
  final cfg = HuntConfig.forTesting();
  final zoneIds = cfg.zones.map((z) => z.id).toList();
  final rightIds = cfg.rightIds.toList();

  // A random thing that could sit in the save slot.
  Object? randomRaw(Gen gen) {
    final ids = [...zoneIds, 'nope', '7'];
    switch (gen.intInRange(0, 7)) {
      case 0:
        return null;
      case 1:
        return gen.string();
      case 2:
        return <String, dynamic>{'gathered': <String>[], 'base': gen.boolean()};
      case 3:
        return <String, dynamic>{'v': 2, 'step': gen.word()};
      case 4:
        return <String, dynamic>{
          'v': 2,
          'step': gen.pick(HutStep.values).name,
          'found': List.generate(gen.intInRange(0, 5), (_) => gen.pick(ids)),
          'penalised': List.generate(gen.intInRange(0, 5), (_) => gen.pick(ids)),
          'grind': gen.intInRange(-5, 20),
          'rewards': gen.boolean(),
        };
      case 5:
        return <String, dynamic>{'v': 2, 'step': 'mortar', 'found': 5};
      case 6:
        return <String, dynamic>{'v': 'x', 'step': 3, 'grind': 'a'};
      default:
        return <Object?, Object?>{1: 2};
    }
  }

  // Feature: play-clear, Property 1: Hut steps only move forward, one at a time
  // **Validates: Requirements 6.1, 6.7, 6.8, 26.1**
  propTest('hut step never goes back and moves by at most one', (random) {
    final gen = Gen(random);
    final steps = HutSteps(cfg, MemoryKitchenLedger(gen.intInRange(0, 30)));
    var index = steps.stepIndex;
    final count = gen.intInRange(1, 50);
    for (var i = 0; i < count; i++) {
      final foundBefore = steps.found;
      final grindBefore = steps.grindSteps;
      final stepBefore = steps.step;
      var loaded = false;
      switch (gen.intInRange(0, 3)) {
        case 0:
          steps.tapBundle(gen.pick(zoneIds));
        case 1:
          steps.tapBundle('unknown_${gen.word()}');
        case 2:
          steps.grind();
        default:
          // A restore is the load of a save, so it sets a new starting point.
          steps.restore(randomRaw(gen), baseTaskDone: gen.boolean());
          loaded = true;
      }
      if (loaded) {
        index = steps.stepIndex;
        continue;
      }
      expect(steps.stepIndex, greaterThanOrEqualTo(index));
      expect(steps.stepIndex, lessThanOrEqualTo(index + 1));
      // An event of another step changes nothing.
      if (stepBefore != HutStep.herbHunt) {
        expect(steps.found, foundBefore);
      }
      if (stepBefore != HutStep.mortar) {
        expect(steps.grindSteps, grindBefore);
      }
      index = steps.stepIndex;
    }
  }, iterations: 200);

  // Feature: play-clear, Property 2: The mortar opens exactly when three
  // different right bundles are found
  // **Validates: Requirements 6.5, 12.7, 14.12, 26.2**
  propTest('mortar is open iff three different right bundles are found',
      (random) {
    final gen = Gen(random);
    final steps = HutSteps(cfg, MemoryKitchenLedger());
    final seen = <String>{};
    final count = gen.intInRange(1, 50);
    for (var i = 0; i < count; i++) {
      final id = gen.intInRange(0, 9) == 0
          ? 'unknown_${gen.word()}'
          : gen.pick(zoneIds);
      final before = steps.found.length;
      steps.tapBundle(id);
      if (rightIds.contains(id)) seen.add(id);
      expect(steps.found, seen);
      expect(steps.mortarOpen, seen.length == 3);
      if (seen.length == 3) {
        expect(steps.step, HutStep.mortar);
      } else {
        expect(steps.step, HutStep.herbHunt);
      }
      // A repeat of a found bundle never raises the count.
      if (rightIds.contains(id) && before == steps.found.length) {
        expect(steps.tapBundle(id), isNot(BundleTap.found));
        expect(steps.found.length, before);
      }
    }
  }, iterations: 200);

  // Feature: play-clear, Property 3: Saved hut state is always normalised and
  // round-trips
  // **Validates: Requirements 6.2, 6.3, 6.4, 6.9, 16.5, 16.6, 16.7**
  propTest('restore never throws, normalises, and round-trips', (random) {
    final gen = Gen(random);
    final ledger = MemoryKitchenLedger(gen.intInRange(0, 30));
    final scoreBefore = ledger.score;
    final steps = HutSteps(cfg, ledger);
    final base = gen.boolean();
    final raw = randomRaw(gen);
    steps.restore(raw, baseTaskDone: base);
    // The journal is never touched by a restore.
    expect(ledger.events, isEmpty);
    expect(ledger.score, scoreBefore);
    // The state is consistent with the step.
    expect(steps.grindSteps, inInclusiveRange(0, cfg.grindSteps));
    if (steps.step != HutStep.herbHunt) {
      expect(steps.found.length, 3);
    }
    if (steps.step == HutStep.done) {
      expect(steps.grindSteps, cfg.grindSteps);
    }
    // Old format: done when the base task is done, else herbHunt.
    if (raw is Map && raw.containsKey('gathered') && !raw.containsKey('v')) {
      expect(steps.step, base ? HutStep.done : HutStep.herbHunt);
    }
    // Not a map: no save.
    if (raw is! Map) expect(steps.step, HutStep.herbHunt);
    // Round trip.
    final again = HutSteps(cfg, MemoryKitchenLedger());
    again.restore(steps.toJson(), baseTaskDone: false);
    expect(again.step, steps.step);
    expect(again.found, steps.found);
    expect(again.grindSteps, steps.grindSteps);
    expect(again.rewardsGiven, steps.rewardsGiven);
  }, iterations: 200);

  propTest('a played state round-trips', (random) {
    final gen = Gen(random);
    final steps = HutSteps(cfg, MemoryKitchenLedger());
    for (var i = 0; i < gen.intInRange(0, 40); i++) {
      if (gen.boolean()) {
        steps.tapBundle(gen.pick(zoneIds));
      } else {
        steps.grind();
      }
    }
    if (gen.boolean()) steps.payDoneRewards();
    final again = HutSteps(cfg, MemoryKitchenLedger());
    again.restore(steps.toJson(), baseTaskDone: gen.boolean());
    expect(again.step, steps.step);
    expect(again.found, steps.found);
    expect(again.penalised, steps.penalised);
    expect(again.grindSteps, steps.grindSteps);
    expect(again.rewardsGiven, steps.rewardsGiven);
  });

  test('old save format migrates by baseTaskDone', () {
    final old = {'gathered': ['thyme'], 'strokes': 3, 'base': false};
    final a = HutSteps(cfg, MemoryKitchenLedger())
      ..restore(old, baseTaskDone: true);
    expect(a.step, HutStep.done);
    final b = HutSteps(cfg, MemoryKitchenLedger())
      ..restore(old, baseTaskDone: false);
    expect(b.step, HutStep.herbHunt);
    final c = HutSteps(cfg, MemoryKitchenLedger())
      ..restore('garbage', baseTaskDone: true);
    expect(c.step, HutStep.herbHunt);
  });

  // Feature: play-clear, Property 4: every decoy touch costs one decoy price
  // (5 since 27 Nov) and herbs pay once
  // **Validates: Requirements 12.3, 12.5, 13.6, 13.7, 13.8, 13.10, 26.3**
  propTest('every decoy touch costs 5, herbs pay 5 once, never below 0',
      (random) {
    final gen = Gen(random);
    final start = gen.intInRange(0, 30);
    final ledger = MemoryKitchenLedger(start);
    final steps = HutSteps(cfg, ledger);
    final decoyIds = cfg.zones.where((z) => !z.right).map((z) => z.id).toSet();
    final decoyTapped = <String>{};
    final rightTapped = <String>{};
    var decoyTouches = 0;
    final count = gen.intInRange(1, 60);
    for (var i = 0; i < count; i++) {
      final id = gen.pick(zoneIds);
      final before = ledger.score;
      final huntOpen = rightTapped.length < 3;
      final result = steps.tapBundle(id);
      expect(ledger.score, greaterThanOrEqualTo(0));
      if (!huntOpen) {
        // The hunt is over: bundle taps are ignored.
        expect(result, BundleTap.ignored);
        expect(ledger.score, before);
      } else if (decoyIds.contains(id)) {
        expect(result,
            decoyTapped.contains(id) ? BundleTap.decoyAgain : BundleTap.decoyFirst);
        decoyTapped.add(id);
        decoyTouches++;
        // The same cost on the first and on every later touch.
        expect(before - ledger.score, math.min(cfg.pointsDecoy, before));
      } else if (rightTapped.contains(id)) {
        expect(ledger.score, before);
        expect(result, isNot(BundleTap.found));
      } else {
        expect(result, BundleTap.found);
        expect(ledger.score - before, 5);
        rightTapped.add(id);
      }
    }
    final lost = ledger.events.where((e) => e.points < 0).toList();
    expect(lost.length, lessThanOrEqualTo(decoyTouches));
    for (final e in lost) {
      expect(e.points, inInclusiveRange(-cfg.pointsDecoy, 0));
    }
    expect(ledger.events.where((e) => e.points == 5).length, rightTapped.length);
  }, iterations: 200);

  test('done rewards are paid once', () {
    final ledger = MemoryKitchenLedger();
    final steps = HutSteps(cfg, ledger);
    steps.payDoneRewards();
    expect(ledger.events, isEmpty);
    for (final id in rightIds) {
      steps.tapBundle(id);
    }
    for (var i = 0; i < cfg.grindSteps; i++) {
      steps.grind();
    }
    expect(steps.step, HutStep.done);
    final score = ledger.score;
    steps.payDoneRewards();
    steps.payDoneRewards();
    // 18 Nov: only the base is paid here; the gifts are taken by hand.
    expect(ledger.score - score, cfg.pointsBase);
    expect(ledger.events.where((e) => e.id == 'yaga_base').length, 1);
    expect(steps.gifts, isEmpty);
  });

  // 18 Nov: after the mortar the apprentice takes ginger, turmeric and aloe
  // (no points), then Baba Yaga gives her yarn ball (+pointsYarn, once).
  propTest('gifts in any order, any repeats: yarn once, after all gifts',
      (random) {
    final ledger = MemoryKitchenLedger();
    final steps = HutSteps(cfg, ledger);
    expect(steps.takeGift('ginger'), isFalse, reason: 'not before the base');
    for (final id in rightIds) {
      steps.tapBundle(id);
    }
    for (var i = 0; i < cfg.grindSteps; i++) {
      steps.grind();
    }
    steps.payDoneRewards();
    final score = ledger.score;
    var paidGifts = 0;
    final ids = [...cfg.doneItems, 'nope'];
    for (var i = 0; i < 12; i++) {
      final id = ids[random.nextInt(ids.length)];
      final before = steps.gifts.length;
      final took = steps.takeGift(id);
      expect(took, steps.gifts.length == before + 1);
      if (took) paidGifts++;
      if (!steps.giftsDone) {
        expect(steps.giveYarn(), isFalse);
        expect(steps.finished, isFalse);
      }
    }
    for (final id in cfg.doneItems) {
      if (steps.takeGift(id)) paidGifts++;
    }
    // 27 Nov: each gift pays +1 once, the yarn ball is only a thanks.
    expect(paidGifts, cfg.doneItems.length);
    expect(ledger.score - score, cfg.doneItems.length * cfg.pointsGift);
    final afterGifts = ledger.score;
    expect(steps.giveYarn(), isTrue);
    expect(steps.giveYarn(), isFalse);
    expect(steps.finished, isTrue);
    expect(ledger.score - afterGifts, cfg.pointsYarn);
    // It survives a reload.
    final again = HutSteps(cfg, MemoryKitchenLedger())
      ..restore(steps.toJson(), baseTaskDone: true);
    expect(again.gifts, cfg.doneItems.toSet());
    expect(again.finished, isTrue);
  });
}
