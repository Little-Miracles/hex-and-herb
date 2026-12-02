import 'package:shared_preferences/shared_preferences.dart';

/// The game marks itself "open" while a run is played (2 Dec, Nataliia: the
/// power can go out at any moment). The exit door and the end of the demo
/// take the mark off; if it is still there at the next start, the last run
/// was interrupted and the title offers to continue from the last finished
/// step. Every step is saved as it is finished, so nothing else is needed.
class SessionFlag {
  SessionFlag._();

  static const String prefsKey = 'game_session_open';

  /// The title asks only once per app start, not every time it is shown.
  static bool checkedThisLaunch = false;

  /// True only if the mark is readable and set.
  static Future<bool> isOpen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(prefsKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// A run starts (Play or Continue). Best effort.
  static Future<void> open() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsKey, true);
    } catch (_) {/* best effort */}
  }

  /// The run ended the normal way (the exit door, the end of the demo).
  static Future<void> close() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(prefsKey);
    } catch (_) {/* best effort */}
  }
}
