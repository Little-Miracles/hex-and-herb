import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Optional picture paths for the code-drawn objects of the finale
/// (`assets/data/finale_slots.json`). A slot without a path always uses the
/// code drawing.
class SlotConfig {
  const SlotConfig(this.paths);

  static const String assetPath = 'assets/data/finale_slots.json';

  /// Slot id -> picture path (null when the slot has no path).
  final Map<String, String?> paths;

  String? pathOf(String slot) {
    final p = paths[slot];
    if (p == null || p.trim().isEmpty) return null;
    return p;
  }

  /// Tolerant: anything unreadable is skipped, never thrown.
  factory SlotConfig.fromJson(Object? raw) {
    final out = <String, String?>{};
    if (raw is Map && raw['slots'] is Map) {
      (raw['slots'] as Map).forEach((k, v) {
        if (k is! String) return;
        final path = v is Map ? v['path'] : null;
        out[k] = path is String && path.trim().isNotEmpty ? path : null;
      });
    }
    return SlotConfig(out);
  }

  static SlotConfig? _cached;

  /// An empty config (all slots use the code drawing) when the file fails.
  static Future<SlotConfig> load({String? source}) async {
    if (source == null && _cached != null) return _cached!;
    try {
      final text = source ?? await rootBundle.loadString(assetPath);
      final cfg = SlotConfig.fromJson(jsonDecode(text));
      if (source == null) _cached = cfg;
      return cfg;
    } catch (e) {
      debugPrint('finale_slots.json could not be read: $e');
      return const SlotConfig({});
    }
  }
}
