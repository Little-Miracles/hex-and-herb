import 'package:shared_preferences/shared_preferences.dart';

/// How many times places were visited. Pure counters, no UI. Inert until
/// [load] is called (the app does it at start): before that every count is 0
/// and [bump] changes nothing, so widget tests that never call it are
/// unaffected.
class VisitStore {
  VisitStore._();
  static final VisitStore instance = VisitStore._();

  static const String yagaHutVisits = 'yaga_hut_visits';
  static const String wizardLabVisits = 'wizard_lab_visits';
  static const String wrongRopePulls = 'wrong_rope_pulls_total';
  static const String wizardRoadTrips = 'wizard_road_trips';
  static const String yagaKicks = 'yaga_kicks_total';

  static const List<String> keys = [
    yagaHutVisits,
    wizardLabVisits,
    wrongRopePulls,
    wizardRoadTrips,
    yagaKicks,
  ];

  final Map<String, int> _counts = {};
  bool _loaded = false;

  bool get loaded => _loaded;

  int count(String key) => _counts[key] ?? 0;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in keys) {
        final v = prefs.getInt(k);
        if (v != null && v > 0) _counts[k] = v;
      }
    } catch (_) {/* counters start at 0 */}
    _loaded = true;
  }

  /// Adds one and returns the new count (0 while not loaded).
  int bump(String key) {
    if (!_loaded) return 0;
    final n = count(key) + 1;
    _counts[key] = n;
    _write(key, n);
    return n;
  }

  /// Play again: every counter back to 0, saved ones removed.
  Future<void> reset() async {
    _counts.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (_) {/* best effort */}
  }

  /// For tests: back to the not-loaded state.
  void forgetForTesting() {
    _counts.clear();
    _loaded = false;
  }

  Future<void> _write(String key, int n) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(key, n);
    } catch (_) {/* best effort */}
  }

  /// Index of the line to say for the [n]-th time (1 = first): list order,
  /// then from the start again. Two neighbouring [n] never give the same
  /// index when [length] > 1. -1 when the list is empty.
  static int lineIndex(int n, int length) {
    if (length <= 0) return -1;
    return (n < 1 ? 0 : n - 1) % length;
  }

  /// The line for the [n]-th time, or null when the list is empty.
  static String? line(List<String> lines, int n) {
    final i = lineIndex(n, lines.length);
    return i < 0 ? null : lines[i];
  }
}
