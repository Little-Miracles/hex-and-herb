import 'package:shared_preferences/shared_preferences.dart';

/// Persists whether the player has finished the Academy screen at least once,
/// so returning visits skip the first-time animation and reveal Continue.
class AcademyPrefs {
  AcademyPrefs._();

  static const String flagKey = 'academy_completed';
  static const String _flagKey = flagKey;

  /// Returns true only if the flag is readable AND true. Any read failure
  /// returns false → treated as a first visit (3.4).
  static Future<bool> isCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_flagKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Writes the flag true. Called exactly once, on the first Book_Overlay
  /// close (8.1). Best-effort; swallows write errors.
  static Future<void> markCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_flagKey, true);
    } catch (_) {/* best effort */}
  }
}
