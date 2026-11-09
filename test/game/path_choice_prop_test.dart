import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/path_choice.dart';

import '../helpers/prop_test.dart';

enum _Op { unlock, tapYaga, tapWizard, tapCentre, tapOther, light, skip, finish, route }

const _ids = {
  _Op.tapYaga: PathChoice.yaga,
  _Op.tapWizard: PathChoice.wizard,
  _Op.tapCentre: PathChoice.centre,
  _Op.tapOther: 'unknown_sign',
};

void _apply(PathChoice c, _Op op) {
  switch (op) {
    case _Op.unlock:
      c.unlock();
    case _Op.light:
      c.lightReachedForest();
    case _Op.skip:
      c.clipSkipped();
    case _Op.finish:
      c.clipFinished();
    case _Op.route:
      c.routeOpened();
    default:
      c.tap(_ids[op]!);
  }
}

void main() {
  // Feature: recipe-and-path-choice, Property 1
  // **Validates: Requirements 5.12, 5.13, 6.6**
  propTest('Property 1: exactly one light path, one clip and one route',
      (random) {
    final g = Gen(random);
    final c = PathChoice();
    final length = g.intInRange(0, 60);
    for (var i = 0; i < length; i++) {
      _apply(c, g.pick(_Op.values));
      expect(c.lightPathsStarted, lessThanOrEqualTo(1));
      expect(c.clipsStarted, lessThanOrEqualTo(1));
      expect(c.routesStarted, lessThanOrEqualTo(1));
    }
  }, iterations: 200);

  propTest('Property 1: a full run with repeated calls counts one of each',
      (random) {
    final g = Gen(random);
    final c = PathChoice()..unlock();
    final id = g.pick([PathChoice.yaga, PathChoice.wizard]);
    for (var i = 0; i < g.intInRange(1, 5); i++) {
      c.tap(id);
    }
    for (var i = 0; i < g.intInRange(1, 5); i++) {
      c.lightReachedForest();
    }
    for (var i = 0; i < g.intInRange(1, 5); i++) {
      c.clipFinished();
    }
    for (var i = 0; i < g.intInRange(1, 5); i++) {
      c.routeOpened();
    }
    expect(c.lightPathsStarted, 1);
    expect(c.clipsStarted, 1);
    expect(c.routesStarted, 1);
    expect(c.phase, PathPhase.done);
  });

  propTest('Property 1: skipping the clip still opens exactly one route',
      (random) {
    final g = Gen(random);
    final c = PathChoice()..unlock();
    c.tap(g.pick([PathChoice.yaga, PathChoice.wizard]));
    for (var i = 0; i < g.intInRange(1, 4); i++) {
      c.clipSkipped();
    }
    c.lightReachedForest();
    c.clipFinished();
    c.routeOpened();
    expect(c.clipsStarted, 0);
    expect(c.routesStarted, 1);
    expect(c.phase, PathPhase.done);
  });

  // Feature: recipe-and-path-choice, Property 2
  // **Validates: Requirements 1.17, 5.4**
  propTest('Property 2: taps are ignored until the story unlocks the choice',
      (random) {
    final g = Gen(random);
    final c = PathChoice();
    final taps = [
      PathChoice.yaga,
      PathChoice.wizard,
      PathChoice.centre,
      g.word(),
    ];
    for (var i = 0; i < g.intInRange(1, 20); i++) {
      expect(c.tap(g.pick(taps)), PathTapResult.ignored);
      // Later steps must not move a locked choice either.
      switch (g.intInRange(0, 3)) {
        case 0:
          c.lightReachedForest();
        case 1:
          c.clipSkipped();
        case 2:
          c.clipFinished();
        default:
          c.routeOpened();
      }
    }
    expect(c.phase, PathPhase.locked);
    expect(c.chosen, isNull);
    expect(c.lightPathsStarted, 0);
    expect(c.clipsStarted, 0);
    expect(c.routesStarted, 0);
  });

  propTest('Property 2: after unlock only the first valid tap counts',
      (random) {
    final g = Gen(random);
    final c = PathChoice()..unlock();
    final first = g.pick([PathChoice.yaga, PathChoice.wizard]);
    expect(c.tap(first), PathTapResult.startedLightPath);
    for (var i = 0; i < g.intInRange(1, 10); i++) {
      expect(
        c.tap(g.pick([PathChoice.yaga, PathChoice.wizard, PathChoice.centre])),
        PathTapResult.ignored,
      );
    }
    expect(c.chosen, first);
  });

  // Feature: recipe-and-path-choice, Property 3
  // **Validates: Requirements 5.5, 5.7, 5.8, 6.1, 9.4**
  propTest('Property 3: the chosen sign decides the clip and the route',
      (random) {
    final g = Gen(random);
    final c = PathChoice()..unlock();
    final id = g.pick([PathChoice.yaga, PathChoice.wizard]);
    expect(c.tap(id), PathTapResult.startedLightPath);
    expect(c.chosen, id);
    expect(c.phase, PathPhase.lifting);
    c.lightReachedForest();
    expect(c.chosen, id);
    expect(c.phase, PathPhase.clip);
    c.clipFinished();
    expect(c.chosen, id);
    expect(c.phase, PathPhase.leaving);
    c.routeOpened();
    expect(c.chosen, id);
    expect(c.phase, PathPhase.done);
  });

  propTest('Property 3: the centre sign opens the title and chooses no path',
      (random) {
    final c = PathChoice()..unlock();
    expect(c.tap(PathChoice.centre), PathTapResult.openedCentre);
    expect(c.phase, PathPhase.done);
    expect(c.chosen, isNull);
    expect(c.lightPathsStarted, 0);
    expect(c.routesStarted, 0);
  }, iterations: 5);
}
