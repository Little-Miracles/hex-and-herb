import 'package:shared_preferences/shared_preferences.dart';

/// The stars left after the cards are bought (27 Nov): the Academy keeps
/// them for the next journey. They survive "Play again" and "Leave without
/// saving" (the progress reset does not touch this key), and the next
/// journey starts with them as one journal line.
///
/// The bank holds the stars of the last finished visit: each time the
/// treasures plate opens it is overwritten with the score of that moment
/// (which already includes the stars carried in), so nothing is counted
/// twice.
class StarBank {
  StarBank._();
  static final StarBank instance = StarBank._();

  static const String prefsKey = 'hex_herb_carried_stars_v1';

  /// The journal line of the stars carried into a new journey.
  static const String entryId = 'carried_stars';

  /// The stars kept for the next journey (0 when none).
  Future<int> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(prefsKey) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Keeps [stars] (never below 0) for the next journey.
  Future<void> keep(int stars) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(prefsKey, stars < 0 ? 0 : stars);
    } catch (_) {/* best effort */}
  }
}
