import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/path_choice.dart';

import '../helpers/prop_test.dart';

const _ids = [PathChoice.yaga, PathChoice.wizard, PathChoice.centre];

void main() {
  // Feature: wizard-road, Property 17: The Wizard sign shortcut
  // Validates: Requirements 11.4, 11.6, 11.7, 12.10
  propTest('taps while helping start no route', (random) {
    final g = Gen(random);
    final choice = PathChoice();
    if (g.boolean()) choice.unlock();
    choice.holdForHelpers();
    for (var i = 0; i < g.intInRange(1, 20); i++) {
      expect(choice.tap(g.pick(_ids)), PathTapResult.ignored);
    }
    expect(choice.routesStarted, 0);
    expect(choice.phase, PathPhase.helping);
  });

  // Feature: wizard-road, Property 17: The Wizard sign shortcut
  propTest('the first tap on the Wizard sign opens exactly one route',
      (random) {
    final g = Gen(random);
    final choice = PathChoice()..holdForHelpers();
    choice.openShortcut(yagaOnly: g.boolean(), target: PathChoice.wizard);
    expect(choice.tap(PathChoice.wizard), PathTapResult.openedShortcut);
    expect(choice.routesStarted, 1);
    expect(choice.chosen, PathChoice.wizard);
    for (var i = 0; i < g.intInRange(1, 20); i++) {
      expect(choice.tap(g.pick(_ids)), PathTapResult.ignored);
    }
    expect(choice.routesStarted, 1);
  });

  // Feature: wizard-road, Property 17: The Wizard sign shortcut
  propTest('the Baba Yaga sign keeps its unchanged flow', (random) {
    final choice = PathChoice()..holdForHelpers();
    choice.openShortcut(target: PathChoice.wizard);
    expect(choice.tap(PathChoice.yaga), PathTapResult.startedLightPath);
    expect(choice.routesStarted, 0);
    expect(choice.lightPathsStarted, 1);

    final centre = PathChoice()..holdForHelpers();
    centre.openShortcut(target: PathChoice.wizard);
    expect(centre.tap(PathChoice.centre), PathTapResult.openedCentre);
    expect(centre.routesStarted, 0);
  });

  // Feature: wizard-road, Property 17: The Wizard sign shortcut
  propTest('with yagaOnly set, only the target sign works', (random) {
    final g = Gen(random);
    final choice = PathChoice()..holdForHelpers();
    choice.openShortcut(yagaOnly: true, target: PathChoice.wizard);
    for (var i = 0; i < g.intInRange(1, 20); i++) {
      final id = g.pick([PathChoice.yaga, PathChoice.centre]);
      expect(choice.tap(id), PathTapResult.ignored);
    }
    expect(choice.routesStarted, 0);
    expect(choice.lightPathsStarted, 0);
    expect(choice.tap(PathChoice.wizard), PathTapResult.openedShortcut);
  });

  // Feature: wizard-road, Property 17: The Wizard sign shortcut
  propTest('the default target gives the same results as before', (random) {
    final g = Gen(random);
    final yagaOnly = g.boolean();
    final plain = PathChoice()..holdForHelpers();
    final named = PathChoice()..holdForHelpers();
    plain.openShortcut(yagaOnly: yagaOnly);
    named.openShortcut(yagaOnly: yagaOnly, target: PathChoice.yaga);
    for (var i = 0; i < g.intInRange(1, 10); i++) {
      final id = g.pick(_ids);
      expect(named.tap(id), plain.tap(id));
      expect(named.phase, plain.phase);
      expect(named.routesStarted, plain.routesStarted);
    }
  });
}
