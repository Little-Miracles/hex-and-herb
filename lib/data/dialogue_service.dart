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

  /// Becomes true when [load] has finished (also after a failure), so labels
  /// built earlier can rebuild with the loaded texts.
  final ValueNotifier<bool> ready = ValueNotifier<bool>(false);

  /// Loads `assets/data/dialogue.json` and caches the decoded map.
  ///
  /// Safe to call multiple times — subsequent calls are no-ops if the cache is
  /// already populated.  On any error (missing file, malformed JSON) the cache
  /// is set to an empty map so [get] uses the caller's fallback.
  Future<void> load() async {
    if (_cache != null) return;

    try {
      await _loadInto();
    } finally {
      ready.value = true;
    }
  }

  Future<void> _loadInto() async {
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
          // Only texts; objects such as "voices" are read by VoiceService.
          if (entry.value is String) entry.key.toString(): entry.value as String,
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

  /// Returns the text for [key]. Never returns the key itself: a miss (or
  /// texts not loaded yet) gives [fallback], or '' when there is none.
  ///
  /// Every cache miss is logged via [debugPrint].
  String get(String key, {String? fallback}) {
    final cache = _cache;
    if (cache == null) {
      debugPrint('[DialogueService] Miss (cache not loaded): $key');
      return fallback ?? '';
    }
    final value = cache[key];
    if (value == null) {
      debugPrint('[DialogueService] Miss (key not found): $key');
      return fallback ?? '';
    }
    return value;
  }

  /// Resets the cache. Intended for use in tests only.
  @visibleForTesting
  void resetForTesting() {
    _cache = null;
    ready.value = false;
  }

  /// Injects an arbitrary cache map. Intended for use in tests only.
  @visibleForTesting
  void setCacheForTesting(Map<String, String> cache) {
    _cache = Map.of(cache);
    ready.value = true;
  }
}
