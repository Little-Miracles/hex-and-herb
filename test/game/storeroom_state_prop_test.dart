// Property tests for packing the satchel in the Academy storeroom.
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/storeroom_state.dart';

import '../helpers/prop_test.dart';

const _all = [
  'book',
  'crossroads_spell',
  'scroll_2',
  'candle',
  'chicken_bbq',
  'frying_pan',
  'slippers',
  'teddy_bear',
  'umbrella',
  'apple',
];
const _needed = {'book', 'crossroads_spell', 'scroll_2', 'candle'};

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

  propTest('the check shows once every needed item is in (extras allowed)',
      (random) {
    final gen = Gen(random);
    final s = _fresh();
    for (var i = 0; i < gen.intInRange(0, 40); i++) {
      s.toggle(gen.pick([..._all, 'unknown']));
      expect(s.isCorrect, s.inSatchel.toSet().containsAll(_needed),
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

  test('a not-needed item is flagged so the giggle plays; the note follows',
      () {
    final s = _fresh();
    s.toggle('apple');
    expect(s.lastAddedWrong, isTrue);
    expect(s.lastAddedId, 'apple');
    expect(s.toggle('apple'), StoreroomToggle.removed);
    expect(s.isInSatchel('apple'), isFalse);
    expect(s.lastAddedId, isNull);
    s.toggle('candle');
    expect(s.lastAddedWrong, isFalse);
    expect(s.lastAddedId, 'candle');
  });

  test('useless extras do not block Continue', () {
    final s = _fresh()
      ..toggle('apple')
      ..toggle('candle')
      ..toggle('crossroads_spell')
      ..toggle('scroll_2');
    expect(s.canContinue, isTrue);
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
        // Exactly one place, and it follows the number of accepted taps.
        final startedInside = item == 'book';
        expect(s.isInSatchel(item), startedInside != accepted[item]!.isOdd,
            reason: item);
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

  propTest('isCorrect is true exactly when every needed id is inside',
      (random) {
    final gen = Gen(random);
    final s = _fresh();
    for (final id in _all) {
      if (gen.boolean() && !s.isInSatchel(id)) s.toggle(id);
    }
    final inside = s.inSatchel.toSet();
    expect(s.isCorrect, _needed.every(inside.contains));
    // One needed id short flips it.
    final missing = gen.pick(_needed.toList());
    if (s.isInSatchel(missing)) s.toggle(missing);
    expect(s.isCorrect, isFalse);
  });

  propTest('the journal sum equals the score; needed +5/-5, useless -5/0',
      (random) {
    final gen = Gen(random);
    final s = _fresh();
    final journal = JournalState.fromDefs(const []);
    var n = 0;
    // The same rule as the storeroom window applies to the journal.
    for (var i = 0; i < gen.intInRange(0, 40); i++) {
      final id = gen.pick(_all);
      final before = journal.score;
      final r = s.toggle(id);
      final needed = s.isNeeded(id);
      var points = 0;
      if (r == StoreroomToggle.added) {
        points = needed ? s.pointsNeeded : s.pointsUseless;
      } else if (needed) {
        points = -s.pointsNeeded;
      }
      if (points != 0) {
        journal.record('e${n++}', text: id, points: points);
      }
      final expected = r == StoreroomToggle.added
          ? (needed ? 5 : -5)
          : (needed ? -5 : 0);
      expect(journal.score - before, expected);
      expect(journal.score,
          journal.entries.fold<int>(0, (a, e) => a + e.points));
    }
  });
}
