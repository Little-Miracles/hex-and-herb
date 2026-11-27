// Property tests for the laboratory steps (pure Dart, the real data file).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/game/finale/lab_exit.dart';
import 'package:hex_and_herb/game/finale/lab_game.dart';
import 'package:hex_and_herb/game/finale/lab_steps.dart';
import 'package:hex_and_herb/game/recipe_store.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/prop_test.dart';

void main() {
  final cfg = LabConfig.fromJson(Map<String, dynamic>.from(
      jsonDecode(File('assets/data/finale_lab.json').readAsStringSync())
          as Map));
  final ids = cfg.items.map((i) => i.id).toList();
  final decoys = cfg.items.where((i) => !i.correct).map((i) => i.id).toSet();

  LabSteps make(MemoryKitchenLedger ledger) =>
      LabSteps(LabGame(cfg, ledger, RecipeStore.forTesting()));

  // Feature: play-clear, Property 5: Laboratory steps and decoy items
  // **Validates: Requirements 17.2, 18.6, 18.7, 18.8, 18.9, 18.11, 26.3, 26.4**
  propTest('table ends exactly at three needed items; every decoy take costs its own penalty',
      (random) {
    final gen = Gen(random);
    final ledger = MemoryKitchenLedger(gen.intInRange(0, 30));
    final steps = make(ledger);
    final needed = <String>{};
    var index = steps.step.index;
    final count = gen.intInRange(1, 60);
    for (var i = 0; i < count; i++) {
      final before = steps.step;
      if (gen.intInRange(0, 5) == 0) {
        // The starlight can only be caught at the telescope.
        final ok = steps.starlightCaught();
        expect(ok, before == LabStepId.telescope);
      } else {
        final id = gen.intInRange(0, 9) == 0 ? 'nothing' : gen.pick(ids);
        steps.tapItem(id);
        if (before == LabStepId.table && cfg.required.contains(id)) {
          needed.add(id);
        }
      }
      // Never back, never a jump of two.
      expect(steps.step.index, greaterThanOrEqualTo(index));
      expect(steps.step.index, lessThanOrEqualTo(index + 1));
      index = steps.step.index;
      // Left the table iff all three needed items were found.
      expect(steps.step != LabStepId.table, needed.length == 3);
      expect(ledger.score, greaterThanOrEqualTo(0));
    }
    final lost = ledger.events.where((e) => e.points < 0).toList();
    // 27 Nov: every wrong take costs its penalty (5), not only the first.
    // The test ledger cuts a loss at the score left, so the amount may be
    // smaller, never larger.
    for (final e in lost) {
      final item = cfg.item(
          RegExp(r'^lab_wrong_(.+)_\d+$').firstMatch(e.id)!.group(1)!)!;
      expect(decoys, contains(item.id));
      expect(e.points, inInclusiveRange(-(item.penalty ?? cfg.pointsWrong), 0));
    }
    expect(steps.exitResult,
        steps.step == LabStepId.done ? LabExit.leftWithEssence : LabExit.left);
  }, iterations: 200);

  test('starlight is accepted once and the step is saved', () {
    final steps = make(MemoryKitchenLedger());
    for (final id in cfg.required) {
      steps.tapItem(id);
    }
    expect(steps.step, LabStepId.telescope);
    expect(steps.starlightCaught(), isTrue);
    expect(steps.starlightCaught(), isFalse);
    expect(steps.toJson()['step'], 'done');
    final again = make(MemoryKitchenLedger())..restore(steps.toJson());
    expect(again.step, LabStepId.done);
    again.restore('garbage');
    expect(again.step, LabStepId.done);
  });
}
