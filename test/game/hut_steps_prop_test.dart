// Property tests for the hut quest rules (pure Dart).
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
}
