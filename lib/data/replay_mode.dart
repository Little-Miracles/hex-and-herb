import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// "Replay the demo" (1 Dec): while it is on, the Academy shop is closed.
/// Kept apart from the progress keys, so `resetAll()` and the exit door do
/// not turn it off in the middle of a replay.
class ReplayMode {
  ReplayMode._();
  static const String prefsKey = 'demo_replay';

  /// The flag in memory, for widgets that cannot wait (the score counter:
  /// grey "demo" stars in a replay, 2 Dec). Read at start by [isOn].
  static final ValueNotifier<bool> on = ValueNotifier<bool>(false);

  /// True only if the flag is readable and true.
  static Future<bool> isOn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return on.value = prefs.getBool(prefsKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Best effort. A failed write to "on" leaves the shop open, so the caller
  /// writes it before the replay starts.
  static Future<void> set(bool value) async {
    on.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefsKey, value);
    } catch (_) {/* best effort */}
  }
}
