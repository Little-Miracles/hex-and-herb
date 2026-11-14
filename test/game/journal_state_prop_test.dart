// Property tests for the journal and the score (pure Dart + the real data file).
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/game/journal_state.dart';

import '../helpers/prop_test.dart';

const _defs = [
  JournalEntryDef(id: 'walk', text: 'w', points: [10]),
  JournalEntryDef(id: 'reached', text: 'r', points: [10]),
  JournalEntryDef(id: 'spell', text: 's', doneText: 'd', points: [30, 20, 10]),
];

const _ids = ['walk', 'reached', 'spell', 'unknown'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  propTest('the score never goes down', (random) {
    final gen = Gen(random);
    final journal = JournalState.fromDefs(_defs);
    var last = 0;
    for (var i = 0; i < gen.intInRange(0, 25); i++) {
      final id = gen.pick(_ids);
      if (gen.boolean()) {
        journal.open(id);
      } else {
        journal.complete(id, attempt: gen.intInRange(0, 6));
      }
      expect(journal.score, greaterThanOrEqualTo(last));
      last = journal.score;
    }
  });

  propTest('each journal entry is added at most once', (random) {
    final gen = Gen(random);
    final journal = JournalState.fromDefs(_defs);
    for (var i = 0; i < gen.intInRange(0, 30); i++) {
      final id = gen.pick(_ids);
      if (gen.boolean()) {
        journal.open(id);
      } else {
        journal.complete(id, attempt: gen.intInRange(1, 5));
      }
      final ids = journal.entries.map((e) => e.def.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids, isNot(contains('unknown')));
    }
    // Points are counted once per entry.
    expect(journal.score,
        journal.entries.fold<int>(0, (sum, e) => sum + e.points));
  });

  propTest('the spell entry gives 30 / 20 / 10 by attempt, once', (random) {
    final gen = Gen(random);
    final journal = JournalState.fromDefs(_defs);
    final attempt = gen.intInRange(1, 12);
    if (gen.boolean()) journal.open('spell'); // the task may be open first
    expect(journal.complete('spell', attempt: attempt), isTrue);
    final expected = attempt == 1 ? 30 : (attempt == 2 ? 20 : 10);
    expect(journal.score, expected);
    expect(journal.entry('spell')!.done, isTrue);
    // A second completion changes nothing.
    expect(journal.complete('spell', attempt: gen.intInRange(1, 12)), isFalse);
    expect(journal.score, expected);
  });

  test('an open task has no points and becomes done with its done text', () {
    final journal = JournalState.fromDefs(_defs);
    expect(journal.open('spell'), isTrue);
    expect(journal.score, 0);
    expect(journal.entry('spell')!.text, 's');
    journal.complete('spell');
    expect(journal.entry('spell')!.text, 'd');
  });

  test(
      'the real journal.json: 20 starting stars, no free walk points, 30 / 20 / 10',
      () async {
    SharedPreferences.setMockInitialValues({});
    final journal = JournalState();
    await journal.load();
    expect(journal.loaded, isTrue);
    journal.complete('academy_trust');
    journal.complete('forest_walk');
    journal.complete('crossroads_reached');
    expect(journal.score, 20, reason: 'only the starting stars');
    for (final entry in {1: 30, 2: 20, 3: 10, 7: 10}.entries) {
      await Future<void>.delayed(
          const Duration(milliseconds: 30)); // let saves finish
      SharedPreferences.setMockInitialValues({});
      final fresh = JournalState();
      await fresh.load();
      fresh.complete('spell', attempt: entry.key);
      expect(fresh.score, entry.value, reason: 'attempt ${entry.key}');
    }
  });

  test('the journal and score survive a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final first = JournalState();
    await first.load();
    first.complete('academy_trust');
    first.open('spell');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final second = JournalState();
    await second.load();
    expect(second.score, 20);
    expect(second.entries.map((e) => e.def.id), ['academy_trust', 'spell']);
    expect(second.entry('spell')!.done, isFalse);
  });

  propTest('the score may go below 0 and equals the sum of the entries',
      (random) {
    final gen = Gen(random);
    final journal = JournalState.fromDefs(const []);
    var sawNegative = false;
    for (var i = 0; i < gen.intInRange(1, 30); i++) {
      journal.record('e$i', text: 't', points: gen.intInRange(-8, 8));
      sawNegative = sawNegative || journal.score < 0;
      expect(journal.score,
          journal.entries.fold<int>(0, (a, e) => a + e.points));
    }
    journal.record('low', text: 't', points: -(journal.score.abs() + 3));
    expect(journal.score, lessThan(0));
    expect(sawNegative || journal.score < 0, isTrue);
  });
}
