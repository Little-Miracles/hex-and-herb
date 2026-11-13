// Property tests for the tap fallback of drags (pure Dart).
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/tap_carry.dart';

import '../helpers/prop_test.dart';

const _items = ['a', 'b', 'c'];
const _targets = [1, 2, 3, 4];

/// Item 'a' fits targets 1 and 2, 'b' fits 2 and 3, 'c' fits nothing.
bool _fits(String item, int target) =>
    (item == 'a' && (target == 1 || target == 2)) ||
    (item == 'b' && (target == 2 || target == 3));

void main() {
  // Feature: play-clear, Property 7: A tap sequence gives the same result as a drag
  // **Validates: Requirements 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8, 24.10**
  propTest('random taps follow the carry rules and match a drag', (random) {
    final gen = Gen(random);
    final drops = <String>[];
    final carry = TapCarry<String, int>(
      (item, target) {
        drops.add('$item$target');
        return _fits(item, target);
      },
      targetsFor: (item) => [for (final t in _targets) if (_fits(item, t)) t],
    );
    String? model; // the picked item in the reference model
    for (var i = 0; i < gen.intInRange(1, 60); i++) {
      switch (gen.intInRange(0, 2)) {
        case 0:
          final item = gen.pick(_items);
          final r = carry.tapItem(item);
          if (model == null) {
            model = item;
            expect(r, CarryResult.picked);
            expect(carry.validTargets,
                {for (final t in _targets) if (_fits(item, t)) t});
          } else if (model == item) {
            model = null;
            expect(r, CarryResult.putBack);
            expect(carry.validTargets, isEmpty);
          } else {
            expect(r, CarryResult.ignored);
          }
        case 1:
          final target = gen.pick(_targets);
          drops.clear();
          final r = carry.tapTarget(target);
          if (model == null) {
            expect(r, CarryResult.ignored);
            expect(drops, isEmpty);
          } else {
            expect(drops, ['$model$target']);
            if (_fits(model, target)) {
              expect(r, CarryResult.droppedOk);
              model = null;
            } else {
              expect(r, CarryResult.droppedRejected);
            }
          }
        default:
          expect(carry.tapElsewhere(), CarryResult.ignored);
      }
      expect(carry.picked, model);
    }
  }, iterations: 200);

  propTest('pick then tap target equals dropping the item on the target',
      (random) {
    final gen = Gen(random);
    final item = gen.pick(_items);
    final target = gen.pick(_targets);
    final byTap = TapCarry<String, int>(_fits);
    final byDrag = TapCarry<String, int>(_fits);
    byTap.tapItem(item);
    final tapOk = byTap.tapTarget(target) == CarryResult.droppedOk;
    expect(tapOk, byDrag.drop(item, target));
    // A rejected target keeps the item picked, an accepted one clears it.
    expect(byTap.picked, tapOk ? isNull : item);
  });
}
