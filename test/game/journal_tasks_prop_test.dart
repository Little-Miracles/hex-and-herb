// Feature: recipe-and-path-choice, Property 4: Journal tasks are added once.
// Uses the real journal.json and mock preferences.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/game/journal_state.dart';

import '../helpers/prop_test.dart';

const _otherIds = ['forest_walk', 'crossroads_reached', 'spell', 'unknown'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  propTest('Scene 6 journal tasks are added once and announced once',
      (random) async {
    final gen = Gen(random);
    SharedPreferences.setMockInitialValues({});
    final journal = JournalState();
    await journal.load();
    expect(journal.loaded, isTrue);

    // Counts the "+" awards raised by the two Scene 6 tasks only.
    var taskAwards = 0;
    final plays = gen.intInRange(1, 6);
    for (var play = 1; play <= plays; play++) {
      // Other journal calls may come before or after, in any mix.
      for (var i = 0; i < gen.intInRange(0, 4); i++) {
        final id = gen.pick(_otherIds);
        if (gen.boolean()) {
          journal.open(id, announce: gen.boolean());
        } else {
          journal.complete(id, attempt: gen.intInRange(1, 4));
        }
      }
      final before = journal.lastAward.value;
      final first = journal.open('yaga_base', announce: true);
      final afterFirst = journal.lastAward.value;
      final second = journal.open('magician_essence', announce: true);
      final afterSecond = journal.lastAward.value;

      expect(first, play == 1);
      expect(second, play == 1);
      if (play == 1) {
        // Each task raised its own award with a plain "+" (0 points).
        expect(identical(afterFirst, before), isFalse);
        expect(afterFirst!.points, 0);
        expect(afterSecond!.serial, greaterThan(afterFirst.serial));
        expect(afterSecond.points, 0);
        taskAwards += 2;
      } else {
        expect(identical(afterFirst, before), isTrue);
        expect(identical(afterSecond, before), isTrue);
      }

      for (final id in ['yaga_base', 'magician_essence']) {
        expect(journal.entries.where((e) => e.def.id == id), hasLength(1));
      }
    }
    expect(taskAwards, 2);
    // Let the best-effort saves finish so they cannot leak into the next run.
    await Future<void>.delayed(const Duration(milliseconds: 5));
  });
}
