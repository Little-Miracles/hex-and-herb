import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/path_choice.dart';

import '../helpers/prop_test.dart';

const _ids = [PathChoice.yaga, PathChoice.wizard, PathChoice.centre];

void main() {
  // Feature: yaga-road, Property 19: Shortcut gating at the crossroads
  // Validates: Requirements 8.4, 8.5, 8.6, 10.8, 10.9
  propTest('taps while helping start no route', (random) {
    final g = Gen(random);
    final choice = PathChoice();
    if (g.boolean()) choice.unlock();
    choice.holdForHelpers();
    expect(choice.phase, PathPhase.helping);
    for (var i = 0; i < g.intInRange(1, 20); i++) {
      expect(choice.tap(g.pick(_ids)), PathTapResult.ignored);
    }
    expect(choice.routesStarted, 0);
    expect(choice.phase, PathPhase.helping);
  });

  // Feature: yaga-road, Property 19: Shortcut gating at the crossroads
  propTest('after openShortcut the Baba Yaga sign starts exactly one route',
      (random) {
    final g = Gen(random);
    final choice = PathChoice()..holdForHelpers();
    choice.openShortcut(yagaOnly: g.boolean());
    expect(choice.tap(PathChoice.yaga), PathTapResult.openedShortcut);
    expect(choice.routesStarted, 1);
    for (var i = 0; i < g.intInRange(1, 20); i++) {
      expect(choice.tap(g.pick(_ids)), PathTapResult.ignored);
    }
    expect(choice.routesStarted, 1);
  });

  // Feature: yaga-road, Property 19: Shortcut gating at the crossroads
  propTest('with yagaOnly the other signs never start a route', (random) {
    final g = Gen(random);
    final choice = PathChoice()..holdForHelpers();
    choice.openShortcut(yagaOnly: true);
    for (var i = 0; i < g.intInRange(1, 20); i++) {
      final id = g.pick([PathChoice.wizard, PathChoice.centre]);
      expect(choice.tap(id), PathTapResult.ignored);
    }
    expect(choice.routesStarted, 0);
    expect(choice.lightPathsStarted, 0);
    expect(choice.phase, PathPhase.waiting);
    expect(choice.tap(PathChoice.yaga), PathTapResult.openedShortcut);
    expect(choice.routesStarted, 1);
  });
}
