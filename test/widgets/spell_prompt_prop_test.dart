import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/rope_round.dart';
import 'package:hex_and_herb/widgets/hut_glade.dart';
import 'package:hex_and_herb/widgets/spell_prompt.dart';
import 'package:hex_and_herb/widgets/wizard_view.dart';

import '../helpers/memory_ledger.dart';
import '../helpers/prop_test.dart';

const _glade = GladeCfg(
  3,
  300,
  ClipCfg('assets/images/yaga_road', 'hut_wait', 2, 30),
  ClipCfg('assets/images/yaga_road', 'hut_turn', 2, 60),
  DoorCfg(0.5, 0.5, 0.1, 2),
  64,
  6000,
  SpellCardsCfg(700, 350, 600, 8),
);

/// Gets a round into the Wizard menu (a wrong pull, then the 50/50 draw).
RopeRound _roundInWizardMenu(Random random, MemoryLedger ledger) {
  final round = RopeRound(ledger: ledger, pullDistance: 10, random: random);
  for (var guard = 0; guard < 200; guard++) {
    round.startRound();
    final wrong = Creature.values.firstWhere((c) => c != round.rightCreature);
    round.grab(wrong);
    round.drag(wrong, 10);
    if (round.chooseWrongOutcome() == WrongOutcome.wizardRoad) return round;
  }
  throw StateError('no wizard road in 200 draws');
}

void main() {
  // Feature: yaga-road, Property 20: The spell tap starts the turn once
  propTest('FirstTapGuard fires exactly once for any number of taps',
      (random) {
    final guard = FirstTapGuard();
    final taps = Gen(random).intInRange(1, 60);
    var fired = 0;
    for (var i = 0; i < taps; i++) {
      if (guard.tryFire()) fired++;
      expect(guard.fired, isTrue);
    }
    expect(fired, 1);
  });

  // Feature: yaga-road, Property 20: The spell tap starts the turn once
  testWidgets(
      'HutGladeController starts the turn once for any taps and any '
      'preload timing', (tester) async {
    for (var i = 0; i < 25; i++) {
      final seed = 7 + i;
      final random = Random(seed);
      final gen = Gen(random);
      final preload = Completer<void>();
      final controller = HutGladeController();
      var turnStarts = 0;
      var tapped = false;

      // Sometimes the tap comes before the glade is even in the tree.
      final earlyTaps = gen.boolean() ? gen.intInRange(1, 4) : 0;
      for (var t = 0; t < earlyTaps; t++) {
        controller.startTurn();
        tapped = true;
      }

      await tester.pumpWidget(MaterialApp(
        home: HutGlade(
          config: _glade,
          controller: controller,
          onTurnStart: () => turnStarts++,
          frameProbe: (path) async {
            // Only the turn frames wait for the preload to complete.
            if (path.contains('hut_turn')) await preload.future;
            return true;
          },
        ),
      ));

      var completed = false;
      final steps = gen.intInRange(1, 30);
      final completeAt = gen.intInRange(0, steps);
      for (var s = 0; s <= steps; s++) {
        if (s == completeAt && !completed) {
          completed = true;
          preload.complete();
        }
        if (s < steps && gen.boolean()) {
          controller.startTurn();
          tapped = true;
        }
        await tester.pump(Duration(milliseconds: gen.intInRange(0, 40)));
        expect(turnStarts, lessThanOrEqualTo(1), reason: 'seed $seed');
        if (!tapped) expect(turnStarts, 0, reason: 'seed $seed');
        expect(controller.turnStarted, tapped, reason: 'seed $seed');
      }
      if (!completed) preload.complete();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(turnStarts, tapped ? 1 : 0, reason: 'seed $seed');

      // More taps after everything is done change nothing.
      controller.startTurn();
      controller.startTurn();
      await tester.pump(const Duration(milliseconds: 50));
      expect(turnStarts, tapped ? 1 : 0, reason: 'seed $seed');

      // Remove the glade so its timers stop.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 50));
    }
  });

  // Feature: yaga-road, Property 21: Wizard buttons act once
  propTest('WizardBusyGuard lets one action through until reset', (random) {
    final gen = Gen(random);
    final guard = WizardBusyGuard();
    var busyModel = false;
    final ops = gen.intInRange(1, 80);
    for (var i = 0; i < ops; i++) {
      if (gen.intInRange(0, 4) == 0) {
        guard.reset();
        busyModel = false;
      } else {
        final expected = !busyModel;
        expect(guard.tryAct(), expected);
        busyModel = true;
      }
      expect(guard.busy, busyModel);
    }
  });

  // Feature: yaga-road, Property 21: Wizard buttons act once
  propTest('Any taps on the three buttons: only the first choice counts',
      (random) {
    final gen = Gen(random);
    final start = gen.intInRange(0, 6);
    final ledger = MemoryLedger(start);
    final round = _roundInWizardMenu(random, ledger);
    // Each wrong pull on the way here took one point (never below 0).
    final afterWrongPull = ledger.score;
    expect(afterWrongPull, lessThanOrEqualTo(start));
    final rounds = round.round;
    final guard = WizardBusyGuard();

    final taps = List.generate(
        gen.intInRange(1, 20), (_) => gen.pick(WizardChoice.values));
    final first = taps.first;
    // 27 Nov: back to Baba Yaga pays 1, the crossroads costs 1, going on
    // costs nothing yet. Only the first tap acts.
    final afterChoice = first == WizardChoice.backToYaga
        ? afterWrongPull + 1
        : first == WizardChoice.crossroads
            ? afterWrongPull - (afterWrongPull > 0 ? 1 : 0)
            : afterWrongPull;
    for (final c in taps) {
      if (guard.tryAct()) round.wizardChoose(c);
      expect(ledger.score, afterChoice);
    }

    switch (first) {
      case WizardChoice.goOn:
        expect(round.phase, RoundPhase.wizardAngry);
        expect(round.round, rounds);
      case WizardChoice.crossroads:
        expect(round.phase, RoundPhase.idle);
        expect(round.round, rounds);
      case WizardChoice.backToYaga:
        expect(round.phase, RoundPhase.running);
        expect(round.round, rounds + 1);
    }

    // The anger costs exactly one point, once, however often it is reported.
    final before = ledger.score;
    for (var i = 0; i < gen.intInRange(1, 5); i++) {
      round.wizardAngerDone();
    }
    final expectedTaken =
        first == WizardChoice.goOn && before > 0 ? 1 : 0;
    expect(before - ledger.score, expectedTaken);
  });

  // Feature: yaga-road, Property 21: Wizard buttons act once
  propTest('wizardChoose outside the Wizard menu changes nothing', (random) {
    final gen = Gen(random);
    final ledger = MemoryLedger(gen.intInRange(0, 5));
    final round = RopeRound(ledger: ledger, pullDistance: 10, random: random);
    // Idle, running, and after a right pull (glade).
    final states = <void Function()>[
      () {},
      () => round.startRound(),
      () {
        round.startRound();
        final right = round.rightCreature!;
        round.grab(right);
        round.drag(right, 10);
      },
    ];
    gen.pick(states)();
    final phase = round.phase;
    final rounds = round.round;
    final score = ledger.score;
    for (var i = 0; i < gen.intInRange(1, 10); i++) {
      round.wizardChoose(gen.pick(WizardChoice.values));
      round.wizardAngerDone();
    }
    expect(round.phase, phase);
    expect(round.round, rounds);
    expect(ledger.score, score);
  });
}
