import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// The last scene the player was in: its route and small JSON arguments.
class Place {
  const Place(this.route, [this.args = const <String, Object?>{}]);

  final String route;
  final Map<String, Object?> args;

  String encode() => jsonEncode({'route': route, 'args': args});

  /// Null when [raw] is not a valid place (unknown route, bad JSON).
  static Place? decode(String? raw) {
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return null;
      final route = j['route'];
      if (route is! String || !PlaceStore.routes.contains(route)) return null;
      final a = j['args'];
      return Place(route, a is Map ? Map<String, Object?>.from(a) : const {});
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Place &&
      other.route == route &&
      jsonEncode(other.args) == jsonEncode(args);

  @override
  int get hashCode => Object.hash(route, jsonEncode(args));
}

/// Keeps the last [Place] in memory and in SharedPreferences (`last_place`).
/// Inert until [load] is called (the app does it at start), so widget tests
/// that never call it are unaffected.
class PlaceStore {
  PlaceStore._();
  static final PlaceStore instance = PlaceStore._();

  static const String prefsKey = 'last_place';

  /// The scene routes that can be continued (same strings as `Routes`).
  static const Set<String> routes = {
    '/crossroads',
    '/yaga',
    '/yaga-hut',
    '/wizard',
    '/wizard-lab',
  };

  bool _loaded = false;
  Place? _place;

  bool get loaded => _loaded;
  Place? get place => _place;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _place = Place.decode(prefs.getString(prefsKey));
    } catch (_) {
      _place = null;
    }
    _loaded = true;
  }

  /// Remembers [place]. Unknown routes are ignored.
  void save(String route, [Map<String, Object?> args = const {}]) {
    if (!_loaded || !routes.contains(route)) return;
    final p = Place(route, args);
    if (p == _place) return;
    _place = p;
    _write(p.encode());
  }

  /// Forgets the place (Play again).
  Future<void> clear() async {
    _place = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(prefsKey);
    } catch (_) {/* best effort */}
  }

  /// For tests: back to the not-loaded state.
  void forgetForTesting() {
    _loaded = false;
    _place = null;
  }

  Future<void> _write(String raw) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, raw);
    } catch (_) {/* best effort */}
  }
}
