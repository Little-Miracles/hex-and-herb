// Property-based test for the Academy "completed" flag.
//
// SharedPreferences.setMockInitialValues installs an in-memory backing store
// (same approach as academy_prefs_test.dart), so no disk access and no extra
// package. Random action sequences come from the seeded Random per iteration.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hex_and_herb/data/academy_prefs.dart';

import '../helpers/prop_test.dart';

/// The three things the player can do on the Academy screen, modelled as an
/// action the flag has to react to. Only `continueAction` completes the
/// academy (it is the Continue control); open/close never touch the flag.
enum _Action { open, close, continueAction }

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Property: the completed flag is false until the first Continue and true
  // ever after, and never goes back to false. — Validates: requirement 7.
  propTest('academy-completed flag is monotonic: false until Continue, then true',
      (random) async {
    final gen = Gen(random);
    SharedPreferences.setMockInitialValues(<String, Object>{});

    // A random sequence of 0..12 open/close/continue actions.
    final length = gen.intInRange(0, 12);
    final actions = List.generate(
      length,
      (_) => gen.pick(_Action.values),
    );

    var everContinued = false;
    var previouslyTrue = false;

    for (final action in actions) {
      if (action == _Action.continueAction) {
        await AcademyPrefs.markCompleted();
        everContinued = true;
      }
      // open/close are no-ops for the flag.

      final completed = await AcademyPrefs.isCompleted();

      // 1. Matches whether a Continue has happened yet.
      expect(completed, everContinued,
          reason: 'after actions ${actions.map((a) => a.name)} '
              'the flag should be $everContinued');

      // 2. Monotonic: once true it never returns to false.
      if (previouslyTrue) {
        expect(completed, isTrue, reason: 'flag must never revert to false');
      }
      previouslyTrue = completed;
    }

    // Final state agrees with whether any Continue occurred.
    expect(await AcademyPrefs.isCompleted(), everContinued);
  });
}
