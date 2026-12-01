import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// The cards earned in the first completed run (1 Dec). "My treasures" shows
/// them and a replay marks them as owned. It has a key of its own, so neither
/// `resetAll()` nor the exit door removes it, and it is written only once:
/// the first time the last scene opens. Later runs never change it.
class TreasureVault {
  TreasureVault._();
  static const String prefsKey = 'treasure_vault_v1';

  /// The saved card ids (empty when nothing was saved or it cannot be read).
  static Future<Set<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null) return <String>{};
      return {for (final e in jsonDecode(raw) as List) e.toString()};
    } catch (_) {
      return <String>{};
    }
  }

  /// Saves [taken] if the vault was never written. An empty set counts as
  /// written (the player took no cards). Returns true when it wrote.
  static Future<bool> fillOnce(Set<String> taken) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey(prefsKey)) return false;
      return await prefs.setString(prefsKey, jsonEncode(taken.toList()));
    } catch (_) {
      return false;
    }
  }
}
