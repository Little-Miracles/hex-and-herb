// Property tests for the spell game logic (pure Dart, no widgets).
//
// The lines are synthetic on purpose: the real spell text lives only in
// assets/data/crossroads_story.json.
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/spell_game.dart';

import '../helpers/prop_test.dart';

const _lines = ['line 1', 'line 2', 'line 3', 'line 4', 'line 5'];
const _pool = ['decoy A', 'decoy B', 'decoy C', 'decoy D'];

SpellGame _newGame(Gen gen) =>
    SpellGame(lines: _lines, decoyPool: _pool, random: gen.random)..light();

void main() {
  // A random sequence of taps (valid or not) and candle ticks.
  propTest('progress stays in 0..5, a wrong tap never raises it, '
      'frame = clamp(progress * 8 + 1, 1, 40)', (random) {
    final gen = Gen(random);
    final game = _newGame(gen);
    final steps = gen.intInRange(0, 80);
    for (var i = 0; i < steps; i++) {
      final before = game.progress;
      final index = gen.intInRange(-1, game.shown.length); // incl. out of range
      final result = game.tap(index);
      if (result == SpellTap.wrong) {
        expect(game.progress, lessThanOrEqualTo(before));
        expect(game.progress, before == 0 ? 0 : before - 1);
      }
      if (result == SpellTap.correct) {
        expect(game.progress, before + 1);
      }
      if (result == SpellTap.ignored) {
        expect(game.progress, before);
      }
      if (gen.boolean()) game.tick(gen.intInRange(0, 3000));
      expect(game.progress, inInclusiveRange(0, 5));
      expect(game.frameIndex, (game.progress * 8 + 1).clamp(1, 40));
      if (game.burnedOut || game.won) {
        if (gen.boolean()) game.restart();
      }
    }
  });

  propTest('decoys are always 2 distinct lines from the 4', (random) {
    final gen = Gen(random);
    final game = _newGame(gen);
    for (var i = 0; i < 20; i++) {
      expect(game.decoys, hasLength(2));
      expect(game.decoys.toSet(), hasLength(2));
      expect(game.decoys.every(_pool.contains), isTrue);
      game.restart();
    }
  });

  propTest('the 7 shown lines hold all 5 spell lines exactly once', (random) {
    final gen = Gen(random);
    final game = _newGame(gen);
    for (var i = 0; i < 20; i++) {
      final shown = game.shown;
      expect(shown, hasLength(7));
      for (var n = 1; n <= 5; n++) {
        final matches = shown.where((s) => s.order == n).toList();
        expect(matches, hasLength(1), reason: 'order $n');
        expect(matches.single.text, _lines[n - 1]);
      }
      expect(shown.where((s) => s.isDecoy), hasLength(2));
      game.restart();
    }
  });

  propTest('a wrong tap costs 5 seconds of candle (never below 0); '
      'restart gives a new candle and the next attempt number', (random) {
    final gen = Gen(random);
    final game = _newGame(gen);
    final wrongIndex = game.shown.indexWhere((s) => s.order != 1);
    final left = game.candleLeftMs;
    expect(game.tap(wrongIndex), SpellTap.wrong);
    expect(game.candleLeftMs, left - 3000);
    game.tick(gen.intInRange(0, 100000));
    expect(game.candleLeftMs, greaterThanOrEqualTo(0));
    final attempt = game.attempt;
    game.restart();
    expect(game.attempt, attempt + 1);
    expect(game.candleLeftMs, 60000);
    expect(game.progress, 0);
    expect(game.frameIndex, 1);
  });

  test('tapping the lines in order wins and ends on frame 40', () {
    final game = SpellGame(lines: _lines, decoyPool: _pool)..light();
    for (var n = 1; n <= 5; n++) {
      final i = game.shown.indexWhere((s) => s.order == n);
      expect(game.tap(i), SpellTap.correct);
    }
    expect(game.won, isTrue);
    expect(game.frameIndex, 40);
  });

  propTest('the timer never starts before the candle is tapped', (random) {
    final gen = Gen(random);
    final game = SpellGame(lines: _lines, decoyPool: _pool, random: gen.random);
    final steps = gen.intInRange(1, 40);
    for (var i = 0; i < steps; i++) {
      game.tick(gen.intInRange(0, 60000));
      expect(game.tap(gen.intInRange(0, 6)), SpellTap.ignored);
      expect(game.candleLeftMs, 60000);
      expect(game.burnedOut, isFalse);
      expect(game.progress, 0);
    }
    game.light();
    game.tick(1000);
    expect(game.candleLeftMs, 59000);
  });
}
