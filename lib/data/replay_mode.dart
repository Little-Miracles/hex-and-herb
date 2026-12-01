import 'package:shared_preferences/shared_preferences.dart';

/// "Replay the demo" (1 Dec): while it is on, the Academy shop is closed.
/// Kept apart from the progress keys, so `resetAll()` and the exit door do
/// not turn it off in the middle of a replay.
class ReplayMode {
  ReplayMode._();
  static const String prefsKey = 'demo_replay';

  /// True only if the flag is readable and true.
  static Future<bool> isOn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(prefsKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Best effort. A failed write to "on" leaves the shop open, so the caller
  /// writes it before the replay starts.
  static Future<void> set(bool on) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsKey, on);
    } catch (_) {/* best effort */}
  }
}
