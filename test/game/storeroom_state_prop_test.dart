// Property tests for packing the satchel in the Academy storeroom.
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/storeroom_state.dart';

import '../helpers/prop_test.dart';

const _all = [
  'book',
  'crossroads_spell',
  'candle',
  'chicken_bbq',
  'frying_pan',
  'slippers',
  'teddy_bear',
  'umbrella',
  'apple',
];
const _needed = {'book', 'crossroads_spell', 'candle'};

StoreroomState _fresh() => StoreroomState.fromData(
      items: [
        for (final id in _all)
          StoreroomItem(
              id: id, label: id, image: id, startInSatchel: id == 'book'),
      ],
      needed: _needed,
    );

void main() {
  test('the book starts in the satchel and the check is red', () {
    final s = _fresh();
    expect(s.inSatchel, ['book']);
    expect(s.isCorrect, isFalse);
    expect(s.canContinue, isFalse);
  });

  propTest('the check shows only when the satchel holds exactly the needed items',
      (random) {
    final gen = Gen(random);
    final s = _fresh();
    for (var i = 0; i < gen.intInRange(0, 40); i++) {
      s.toggle(gen.pick([..._all, 'unknown']));
      expect(s.isCorrect, setEquals(s.inSatchel.toSet(), _needed),
          reason: '${s.inSatchel}');
      expect(s.inSatchel.toSet(), hasLength(s.inSatchel.length));
    }
  });

  propTest('adding then removing an item returns the same state', (random) {
    final gen = Gen(random);
    final s = _fresh();
    for (var i = 0; i < gen.intInRange(0, 15); i++) {
      s.toggle(gen.pick(_all));
    }
    final outside = _all.where((id) => !s.isInSatchel(id)).toList();
    if (outside.isEmpty) return;
    final id = gen.pick(outside);
    final before = List.of(s.inSatchel);
    final correctBefore = s.isCorrect;
    expect(s.toggle(id), StoreroomToggle.added);
    expect(s.toggle(id), StoreroomToggle.removed);
    expect(s.inSatchel, before);
    expect(s.isCorrect, correctBefore);
  });

  propTest('Continue is never available with a wrong item inside', (random) {
    final gen = Gen(random);
    final s = _fresh();
    for (var i = 0; i < gen.intInRange(0, 40); i++) {
      s.toggle(gen.pick(_all));
      final wrongInside = s.inSatchel.any((id) => !_needed.contains(id));
      if (wrongInside) expect(s.canContinue, isFalse);
      if (s.canContinue) expect(wrongInside, isFalse);
    }
  });

  test('a not-needed item is flagged so the giggle plays', () {
    final s = _fresh();
    s.toggle('apple');
    expect(s.lastAddedWrong, isTrue);
    s.toggle('apple');
    s.toggle('candle');
    expect(s.lastAddedWrong, isFalse);
  });

  test('solve() packs exactly the needed items', () {
    final s = _fresh()..toggle('apple');
    s.solve();
    expect(s.isCorrect, isTrue);
  });

  propTest('with the 400 ms guard an item is never in both places', (random) {
    final gen = Gen(random);
    final s = _fresh();
    final accepted = {for (final id in _all) id: 0};
    var now = 0;
    for (var i = 0; i < gen.intInRange(1, 80); i++) {
      // Taps come fast (double taps) or slowly.
      now += gen.pick([0, 10, 120, 399, 400, 401, 900]);
      final id = gen.pick(_all);
      final before = List.of(s.inSatchel);
      final r = s.tap(id, now);
      if (r == StoreroomToggle.ignored) {
        expect(s.inSatchel, before, reason: 'an ignored tap changes nothing');
      } else {
        accepted[id] = accepted[id]! + 1;
      }
      for (final item in _all) {
        final inStoreroom = !s.isInSatchel(item);
        final inSatchel = s.isInSatchel(item);
        expect(inStoreroom != inSatchel, isTrue, reason: item);
        // Exactly one place, and it follows the number of accepted taps.
        final startedInside = item == 'book';
        expect(inSatchel, startedInside != accepted[item]!.isOdd, reason: item);
      }
      expect(s.inSatchel.toSet(), hasLength(s.inSatchel.length));
    }
  });

  test('a second tap on the same item within 400 ms is ignored', () {
    final s = _fresh();
    expect(s.tap('apple', 1000), StoreroomToggle.added);
    expect(s.tap('apple', 1399), StoreroomToggle.ignored);
    expect(s.isInSatchel('apple'), isTrue);
    expect(s.tap('apple', 1400), StoreroomToggle.removed);
    // Another item is not blocked by the first one.
    expect(s.tap('candle', 1401), StoreroomToggle.added);
  });
}
