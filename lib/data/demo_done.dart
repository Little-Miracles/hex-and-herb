import 'package:shared_preferences/shared_preferences.dart';

/// The demo is one run (1 Dec): once the last scene has opened, the title
/// shows "The demo is complete" instead of Play and Continue. Kept apart from
/// the progress keys, so neither the exit door nor a reset brings Play back.
class DemoDone {
  DemoDone._();

  static const String prefsKey = 'demo_finished';

  /// True only if the flag is readable and true.
  static Future<bool> isDone() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(prefsKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Best effort; a write failure leaves Play on the title.
  static Future<void> mark() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsKey, true);
    } catch (_) {/* best effort */}
  }
}
