import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Loads and caches all user-visible text strings from
/// `assets/data/dialogue.json`.
///
/// Usage:
/// ```dart
/// await DialogueService.instance.load();
/// final label = DialogueService.instance.get('title.play_button');
/// ```
class DialogueService {
  DialogueService._();

  /// The global singleton.
  static final DialogueService instance = DialogueService._();

  /// Null until [load] completes successfully; set to `{}` on malformed JSON.
  Map<String, String>? _cache;

  /// Loads `assets/data/dialogue.json` and caches the decoded map.
  ///
  /// Safe to call multiple times — subsequent calls are no-ops if the cache is
  /// already populated.  On any error (missing file, malformed JSON) the cache
  /// is set to an empty map so [get] falls back to returning key strings.
  Future<void> load() async {
    if (_cache != null) return;

    try {
      final raw = await rootBundle.loadString('assets/data/dialogue.json');
      final decoded = jsonDecode(raw);

      if (decoded is! Map<dynamic, dynamic>) {
        debugPrint(
          '[DialogueService] Warning: dialogue.json root is not a JSON object; '
          'falling back to empty cache.',
        );
        _cache = {};
        return;
      }

      _cache = {
        for (final entry in decoded.entries)
          entry.key.toString(): entry.value.toString(),
      };
    } on FormatException catch (e) {
      debugPrint(
        '[DialogueService] Warning: malformed dialogue.json — $e. '
        'Falling back to empty cache.',
      );
      _cache = {};
    } on FlutterError catch (e) {
      debugPrint(
        '[DialogueService] Warning: could not load dialogue.json — $e. '
        'Falling back to empty cache.',
      );
      _cache = {};
    } catch (e) {
      // Catches MissingPluginException and any other unexpected errors.
      debugPrint(
        '[DialogueService] Warning: unexpected error loading dialogue.json — $e. '
        'Falling back to empty cache.',
      );
      _cache = {};
    }
  }

  /// Returns the localised string for [key].
  ///
  /// Falls back to [key] itself when:
  /// - [load] has not been called yet (`_cache` is null), or
  /// - the key is absent from the loaded map.
  ///
  /// Every cache miss is logged via [debugPrint].
  String get(String key) {
    if (_cache == null) {
      debugPrint('[DialogueService] Miss (cache not loaded): $key');
      return key;
    }

    final value = _cache![key];
    if (value == null) {
      debugPrint('[DialogueService] Miss (key not found): $key');
      return key;
    }

    return value;
  }

  /// Resets the cache. Intended for use in tests only.
  @visibleForTesting
  void resetForTesting() {
    _cache = null;
  }

  /// Injects an arbitrary cache map. Intended for use in tests only.
  @visibleForTesting
  void setCacheForTesting(Map<String, String> cache) {
    _cache = Map.of(cache);
  }
}
