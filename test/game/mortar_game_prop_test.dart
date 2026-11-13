// Property tests for the mortar grinding (pure Dart).
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/hut_steps.dart';
import 'package:hex_and_herb/game/mortar_game.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/prop_test.dart';

void main() {
  final cfg = HuntConfig.forTesting();

  HutSteps openMortar() {
    final steps = HutSteps(cfg, MemoryKitchenLedger());
    for (final id in cfg.rightIds) {
      steps.tapBundle(id);
    }
    return steps;
  }

  // Feature: play-clear, Property 6: Mortar progress is monotonic, capped and
  // frozen at 100 percent
  // **Validates: Requirements 14.4, 14.5, 14.9, 14.10, 14.11**
  propTest('grind progress never falls, stops at 10 and ignores later input',
      (random) {
    final gen = Gen(random);
    final steps = openMortar();
    final mortar = MortarGame(maxSteps: cfg.grindSteps);
    expect(steps.mortarOpen, isTrue);

    void feed(bool stepped) {
      if (stepped) steps.grind();
    }

    var progress = steps.grindSteps;
    final count = gen.intInRange(1, 60);
    for (var i = 0; i < count; i++) {
      final before = steps.grindSteps;
      final frozenBefore = mortar.frozen;
      switch (gen.intInRange(0, 3)) {
        case 0:
          // A partial circle (total travel under 330) then lift: nothing.
          mortar.pointerDown();
          final dir = gen.boolean() ? 1.0 : -1.0;
          var left = 329.0;
          while (left > 3 && gen.boolean()) {
            final d = gen.doubleInRange(1, left - 1 < 120 ? left - 1 : 120);
            left -= d;
            expect(mortar.addAngle(dir * d), isFalse);
          }
          feed(mortar.pointerUp(wasTap: false));
          expect(steps.grindSteps, before);
        case 1:
          // A full circle in either direction.
          final dir = gen.boolean() ? 1.0 : -1.0;
          mortar.pointerDown();
          var done = false;
          for (var a = 0; a < 12 && !done; a++) {
            final hit = mortar.addAngle(dir * 30);
            feed(hit);
            done = hit;
          }
          feed(mortar.pointerUp(wasTap: false));
          if (!frozenBefore) expect(done, isTrue);
          if (frozenBefore) expect(done, isFalse);
        case 2:
          // A tap.
          mortar.pointerDown();
          feed(mortar.pointerUp(wasTap: true));
        default:
          // Random wiggle with lifts.
          mortar.pointerDown();
          for (var k = 0; k < gen.intInRange(0, 6); k++) {
            feed(mortar.addAngle(gen.doubleInRange(-180, 180)));
          }
          feed(mortar.pointerUp(wasTap: gen.boolean()));
      }
      expect(steps.grindSteps, greaterThanOrEqualTo(progress));
      expect(steps.grindSteps, lessThanOrEqualTo(cfg.grindSteps));
      // Once the 10th step is reached, nothing changes any more.
      if (before == cfg.grindSteps) expect(steps.grindSteps, before);
      progress = steps.grindSteps;
    }
    // The two counts agree while the game runs.
    expect(mortar.circles, steps.grindSteps);
    if (steps.grindSteps == cfg.grindSteps) {
      expect(steps.step, HutStep.done);
    }
  }, iterations: 200);

  test('a tap is under 300 ms and under 10 px', () {
    expect(MortarGame.isTap(299, 9.9), isTrue);
    expect(MortarGame.isTap(300, 1), isFalse);
    expect(MortarGame.isTap(100, 10), isFalse);
  });

  test('a circle needs 330 degrees in one stroke', () {
    final m = MortarGame()..pointerDown();
    expect(m.addAngle(329), isFalse);
    expect(m.addAngle(1), isTrue);
    expect(m.circles, 1);
  });
}
