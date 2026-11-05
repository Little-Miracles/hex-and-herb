// Unit tests for the academy-completed flag (task 7.2).
//
// SharedPreferences.setMockInitialValues installs an in-memory backing store,
// so these tests exercise the real read/write paths without any disk access
// or extra packages.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hex_and_herb/data/academy_prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AcademyPrefs', () {
    test('isCompleted() is false when the flag is unset', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      expect(await AcademyPrefs.isCompleted(), isFalse);
    });

    test('markCompleted() sets the flag true', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      await AcademyPrefs.markCompleted();

      expect(await AcademyPrefs.isCompleted(), isTrue);
    });

    test('a fresh isCompleted() read returns true after markCompleted()',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      // First read observes the default (false), then the flag is written.
      expect(await AcademyPrefs.isCompleted(), isFalse);
      await AcademyPrefs.markCompleted();

      // A separate, fresh read must see the persisted true value.
      expect(await AcademyPrefs.isCompleted(), isTrue);
    });
  });
}
