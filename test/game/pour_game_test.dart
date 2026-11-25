// The pour step without UI: three glasses, the golden line, the Dragon's
// jumping line, the pepper.
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/finale/pour_game.dart';

/// Holds until the current glass is at [level], then lets go.
void _pourTo(PourGame g, double level) {
  final i = g.glass;
  var guard = 0;
  while (g.level(i) < level && guard++ < 1000) {
    g.tick(0.01, held: true);
  }
  g.tick(0.01, held: false);
}

/// Fills the Dragon's glass: lets go when the level is near the moving line.
void _pourDragonGlass(PourGame g) {
  var guard = 0;
  while (g.stage == PourStage.pouring && guard++ < 5000) {
    final i = g.glass;
    final ready = (g.level(i) - g.lineOf(i)).abs() < g.band * 0.5;
    g.tick(0.01, held: !ready);
  }
}

PourGame _atPepper() {
  final g = PourGame();
  _pourTo(g, g.line);
  _pourTo(g, g.line);
  _pourDragonGlass(g);
  expect(g.stage, PourStage.pepper);
  return g;
}

void main() {
  test('starts at the first empty glass', () {
    final g = PourGame();
    expect(g.stage, PourStage.pouring);
    expect(g.glass, 0);
    expect(g.glasses, 3);
    expect(g.dragonGlass, 2);
    for (var i = 0; i < 3; i++) {
      expect(g.level(i), 0);
    }
    expect(g.done, isFalse);
  });

  test('letting go at the golden line fills the glass and moves on', () {
    final g = PourGame();
    final events = <PourEvent>[];
    g.onEvent = events.add;
    _pourTo(g, g.line);
    expect(events, [PourEvent.filled]);
    expect(g.lastFilled, 0);
    expect(g.glass, 1);
    expect(g.spills, 0);
  });

  test('letting go too early says "short" and keeps the level', () {
    final g = PourGame();
    final events = <PourEvent>[];
    g.onEvent = events.add;
    _pourTo(g, 0.3);
    expect(events, [PourEvent.short]);
    expect(g.glass, 0);
    expect(g.level(0), greaterThan(0.25));
    // Pouring on from there still works.
    _pourTo(g, g.line);
    expect(events.last, PourEvent.filled);
    expect(g.glass, 1);
  });

  test('pouring past the band spills: the glass is emptied, a spill counts',
      () {
    final g = PourGame();
    final events = <PourEvent>[];
    g.onEvent = events.add;
    for (var i = 0; i < 300; i++) {
      g.tick(0.02, held: true);
    }
    expect(events, contains(PourEvent.spilled));
    expect(g.spills, greaterThan(0));
    expect(g.glass, 0, reason: 'the same glass again');
    expect(events, isNot(contains(PourEvent.filled)));
  });

  test('time passing without a hold changes nothing', () {
    final g = PourGame();
    final events = <PourEvent>[];
    g.onEvent = events.add;
    for (var i = 0; i < 20; i++) {
      g.tick(0.05, held: false);
    }
    expect(events, isEmpty);
    expect(g.level(0), 0);
  });

  test("the Dragon's line jumps; the other lines stay", () {
    final g = PourGame();
    final seen = <double>{};
    for (var i = 0; i < 100; i++) {
      g.tick(0.05, held: false);
      expect(g.lineOf(0), g.line);
      expect(g.lineOf(1), g.line);
      seen.add(g.lineOf(g.dragonGlass));
    }
    expect(seen.length, greaterThan(10));
    for (final v in seen) {
      expect(v,
          inInclusiveRange(g.line - g.jumpAmp - 1e-9, g.line + g.jumpAmp + 1e-9));
    }
  });

  test('three glasses lead to the pepper', () {
    final g = _atPepper();
    expect(g.lastFilled, 2);
    expect(g.done, isFalse);
  });

  group('the pepper', () {
    test('three shakes, then a short pause, then it is done', () {
      final g = _atPepper();
      final events = <PourEvent>[];
      g.onEvent = events.add;
      g.shake();
      g.shake();
      g.shake();
      expect(g.shook, 3);
      for (var i = 0; i < 5; i++) {
        g.tick(0.1, held: false);
      }
      expect(g.done, isFalse, reason: 'it settles for a second first');
      for (var i = 0; i < 10; i++) {
        g.tick(0.1, held: false);
      }
      expect(g.done, isTrue);
      expect(events.where((e) => e == PourEvent.pepperShake), hasLength(3));
      expect(events.last, PourEvent.pepperOk);
      expect(g.sneezes, 0);
    });

    test('a fourth shake is a sneeze and the count starts again', () {
      final g = _atPepper();
      final events = <PourEvent>[];
      g.onEvent = events.add;
      for (var i = 0; i < 4; i++) {
        g.shake();
      }
      expect(events.last, PourEvent.sneeze);
      expect(g.sneezes, 1);
      expect(g.shook, 0);
      expect(g.done, isFalse);
      for (var i = 0; i < 3; i++) {
        g.shake();
      }
      for (var i = 0; i < 20; i++) {
        g.tick(0.1, held: false);
      }
      expect(g.done, isTrue);
    });

    test('shaking before the pepper stage does nothing', () {
      final g = PourGame();
      g.shake();
      expect(g.shook, 0);
      expect(g.stage, PourStage.pouring);
    });
  });

  test('a long frame is clamped, NaN is ignored', () {
    final g = PourGame();
    g.tick(5, held: true);
    expect(g.level(0), lessThanOrEqualTo(0.32 * 0.1 + 1e-9));
    g.tick(double.nan, held: true);
    expect(g.level(0).isNaN, isFalse);
  });
}
