import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// On-the-fly translation service.
///
/// Mirrors the singleton style of `DialogueService` / `AudioService`
/// (`TranslationService._()` + `static final instance`). It fetches
/// translations over HTTP into an **in-memory-only** cache and bumps a
/// [revision] notifier whenever a new translation is stored, so the drop-in
/// translating `Text` widget can rebuild.
///
/// The cache is never serialized or written to disk, local storage, or any
/// persistent cache. No API key or secret is ever sent.
class TranslationService {
  TranslationService._();

  /// The global singleton.
  static final TranslationService instance = TranslationService._();

  /// Cache: language code -> (English source -> translated text).
  /// In memory only; never serialized or written to disk.
  final Map<String, Map<String, String>> _cache = {};

  /// Source+lang pairs with a request in flight (de-dupe).
  final Set<String> _inFlight = {};

  /// Bumped by 1 whenever a new translation is stored.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Injectable HTTP client so tests can mock responses. Defaults to a real
  /// client created lazily per request.
  http.Client Function() clientFactory = () => http.Client();

  static const String _endpoint = 'https://clients5.google.com/translate_a/t';

  /// The brand name, kept verbatim in every language.
  static const String _brand = 'Hex & Herb';

  /// Neutral token the translator leaves untouched, swapped in for the brand
  /// before sending and restored afterward.
  static const String _brandToken = 'HXHB1';

  /// Synchronous lookup used by the translating `Text` at build time.
  ///
  /// Returns the cached translation when present, otherwise returns the
  /// English [source] immediately and schedules a one-shot background fetch.
  String t(String source, String langCode) {
    if (langCode == 'en') return source;
    if (_shouldSkip(source, langCode)) return source;
    final cached = _cache[langCode]?[source];
    if (cached != null) return cached;
    _scheduleFetch(source, langCode);
    return source; // English fallback until the translation arrives
  }

  /// Future form: always resolves, never throws; English on failure.
  Future<String> translate(String source, String langCode) async {
    if (langCode == 'en') return source;
    if (_shouldSkip(source, langCode)) return source;
    final cached = _cache[langCode]?[source];
    if (cached != null) return cached;
    final result = await _fetchAndStore(source, langCode);
    return result ?? source;
  }

  // -- internal -------------------------------------------------------------

  /// Pauses before each retry of a failed fetch. Without them a single
  /// network hiccup left the line in English until some other translation
  /// happened to arrive and rebuild the screen.
  static const List<Duration> _retryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
  ];

  void _scheduleFetch(String source, String langCode) {
    final key = '$langCode\u0000$source';
    if (_inFlight.contains(key)) return; // de-dupe
    _inFlight.add(key);
    _fetchWithRetry(source, langCode)
        .whenComplete(() => _inFlight.remove(key));
  }

  /// One attempt, then up to three retries after a failure. A success bumps
  /// [revision], so the waiting text swaps to the translation by itself.
  Future<void> _fetchWithRetry(String source, String langCode) async {
    if (await _fetchAndStore(source, langCode) != null) return;
    for (final delay in _retryDelays) {
      await Future<void>.delayed(delay);
      if (_cache[langCode]?[source] != null) return; // arrived meanwhile
      if (await _fetchAndStore(source, langCode) != null) return;
    }
  }

  /// Translates [source], fetching every paragraph **in parallel** so a
  /// multi-paragraph text can resolve within the short wait window. Returns
  /// the final string on success (already cached + revision bumped) or null
  /// on any failure. Never throws.
  Future<String?> _fetchAndStore(String source, String langCode) async {
    try {
      // Replace the brand with a neutral token before sending; restored last.
      final protected = _protectBrand(source);
      final allCaps = _isAllCaps(protected);
      final paragraphs = _splitParagraphs(protected);
      // One concurrent request per paragraph (all-caps soft-cased per
      // paragraph), awaited together.
      final results = await Future.wait(
        paragraphs.pieces.map(
          (para) => _requestOne(allCaps ? _softCase(para) : para, langCode),
        ),
      );
      if (results.any((r) => r == null)) {
        return null; // any paragraph failed -> whole translation fails
      }
      final translatedParas = results.cast<String>();
      var joined = paragraphs.rejoin(translatedParas); // preserve breaks
      if (allCaps) {
        joined = joined.toUpperCase();
      } else {
        joined = _matchFirstLetterCase(joined, protected);
      }
      // Last step: put the literal brand back, after all casing transforms.
      joined = _restoreBrand(joined);
      (_cache[langCode] ??= {})[source] = joined;
      revision.value += 1;
      return joined;
    } catch (_) {
      return null; // never throws
    }
  }

  /// Single-paragraph request. Returns the parsed translation or null when
  /// the response does not match the expected shapes or the request fails.
  Future<String?> _requestOne(String text, String langCode) async {
    final uri = Uri.parse(_endpoint).replace(queryParameters: {
      'client': 'dict-chrome-ex',
      'sl': 'en',
      'tl': langCode,
      'q': text,
    });
    final client = clientFactory();
    try {
      final resp = await client.get(uri).timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return null;
      return _parseResponse(resp.body);
    } finally {
      client.close();
    }
  }

  /// Returns true if the source already matches a stored translation value for
  /// [langCode] (so translating it again would be pointless).
  bool _isAlreadyTranslation(String source, String langCode) {
    final map = _cache[langCode];
    if (map == null) return false;
    return map.values.contains(source);
  }

  /// Skip set: exactly "Hex & Herb", empty, digits-only, emoji/flag-only, or
  /// an already-stored translation for this language.
  bool _shouldSkip(String s, String langCode) {
    if (s == 'Hex & Herb') return true;
    final trimmed = s.trim();
    if (trimmed.isEmpty) return true;
    if (_isDigitsOnly(trimmed)) return true;
    if (_isEmojiOnly(trimmed)) return true; // covers flag symbols
    if (_isAlreadyTranslation(s, langCode)) return true;
    return false;
  }

  /// Resets all state. Intended for use in tests only.
  @visibleForTesting
  void resetForTesting() {
    _cache.clear();
    _inFlight.clear();
    revision.value = 0;
  }
}

// -- pure helpers -----------------------------------------------------------

/// Swaps every occurrence of the brand (any casing) for the neutral token so
/// the translator leaves it untouched.
String _protectBrand(String s) => s.replaceAll(
      RegExp(RegExp.escape(TranslationService._brand), caseSensitive: false),
      TranslationService._brandToken,
    );

/// Restores the literal brand wherever the token survived, matching the token
/// in any casing (soft-casing may have lowered it to "hxhb1").
String _restoreBrand(String s) => s.replaceAll(
      RegExp(RegExp.escape(TranslationService._brandToken),
          caseSensitive: false),
      TranslationService._brand,
    );

/// Parses `["translation"]` or `[["translation","en"]]`; returns the first
/// string element, or null when the shape does not match.
String? _parseResponse(String body) {
  final decoded = jsonDecode(body);
  if (decoded is List && decoded.isNotEmpty) {
    final first = decoded.first;
    if (first is String) return first; // ["t"]
    if (first is List && first.isNotEmpty && first.first is String) {
      return first.first as String; // [["t","en"]]
    }
  }
  return null;
}

/// True when the string is made only of digits and simple numeric separators.
bool _isDigitsOnly(String s) => RegExp(r'^[0-9\s.,:%+\-/]+$').hasMatch(s);

/// True when a rune is a cased letter (its lower and upper forms differ).
bool _isCasedLetter(int rune) {
  final c = String.fromCharCode(rune);
  return c.toLowerCase() != c.toUpperCase();
}

/// True when the string contains no cased/alphabetic letters and consists only
/// of emoji / symbol / flag (regional-indicator) codepoints. Whitespace is
/// ignored. An empty remainder is not treated as emoji-only.
bool _isEmojiOnly(String s) {
  var sawSymbol = false;
  for (final rune in s.runes) {
    final c = String.fromCharCode(rune);
    if (c.trim().isEmpty) continue; // skip whitespace
    // Any cased or otherwise alphabetic letter disqualifies the string.
    if (_isCasedLetter(rune)) return false;
    if (RegExp(r'[A-Za-z]').hasMatch(c)) return false;
    if (!_isSymbolRune(rune)) return false;
    sawSymbol = true;
  }
  return sawSymbol;
}

/// True when a rune is a pictographic emoji, a regional-indicator (flag)
/// symbol, a variation selector / zero-width joiner, or a miscellaneous
/// symbol / dingbat. Covers flags built from paired regional indicators.
bool _isSymbolRune(int rune) {
  // Regional indicator symbols (flags): U+1F1E6..U+1F1FF.
  if (rune >= 0x1F1E6 && rune <= 0x1F1FF) return true;
  // Miscellaneous symbols and pictographs, emoticons, transport/map,
  // supplemental symbols and pictographs, extended-A.
  if (rune >= 0x1F300 && rune <= 0x1FAFF) return true;
  // Miscellaneous symbols, dingbats, misc technical.
  if (rune >= 0x2190 && rune <= 0x2BFF) return true;
  // Variation selectors and zero-width joiner used to compose emoji.
  if (rune == 0x200D) return true;
  if (rune >= 0xFE00 && rune <= 0xFE0F) return true;
  // Skin-tone modifiers and keycap combining enclosure.
  if (rune >= 0x1F3FB && rune <= 0x1F3FF) return true;
  if (rune == 0x20E3) return true;
  return false;
}

/// True when every cased letter is uppercase. Strings with no cased letters
/// are not treated as all-caps.
bool _isAllCaps(String s) {
  final hasCased = s.runes.any(_isCasedLetter);
  return hasCased && s == s.toUpperCase();
}

/// Lower-cases an all-caps label so the engine returns a natural phrase, which
/// is re-uppercased afterward.
String _softCase(String s) => s.toLowerCase();

/// Forces the first cased letter of [result] to match the case of the first
/// cased letter of [source]. Leaves [result] unchanged if either string has no
/// cased letter.
String _matchFirstLetterCase(String result, String source) {
  final sourceUpper = _firstCasedIsUpper(source);
  if (sourceUpper == null) return result;

  final runes = result.runes.toList();
  for (var i = 0; i < runes.length; i++) {
    if (!_isCasedLetter(runes[i])) continue;
    final ch = String.fromCharCode(runes[i]);
    final fixed = sourceUpper ? ch.toUpperCase() : ch.toLowerCase();
    if (fixed == ch) return result; // already correct
    final buffer = StringBuffer();
    for (var j = 0; j < runes.length; j++) {
      buffer.write(j == i ? fixed : String.fromCharCode(runes[j]));
    }
    return buffer.toString();
  }
  return result; // no cased letter in result
}

/// Returns true if the first cased letter in [s] is uppercase, false if it is
/// lowercase, or null when [s] has no cased letter.
bool? _firstCasedIsUpper(String s) {
  for (final rune in s.runes) {
    if (!_isCasedLetter(rune)) continue;
    final ch = String.fromCharCode(rune);
    return ch == ch.toUpperCase();
  }
  return null;
}

/// Splits [s] on paragraph breaks (runs of newlines, with any surrounding
/// spaces/tabs), remembering the exact separators so [._Paragraphs.rejoin]
/// restores them byte-for-byte.
_Paragraphs _splitParagraphs(String s) {
  final pieces = <String>[];
  final separators = <String>[];
  // A separator is one or more newlines, optionally padded by spaces/tabs,
  // e.g. "\n\n" between paragraphs or " \n " in loosely formatted text.
  final sepPattern = RegExp(r'[ \t]*\n[ \t\n]*');
  var cursor = 0;
  for (final match in sepPattern.allMatches(s)) {
    pieces.add(s.substring(cursor, match.start));
    separators.add(match.group(0)!);
    cursor = match.end;
  }
  pieces.add(s.substring(cursor));
  return _Paragraphs(pieces, separators);
}

/// A split string: its paragraph [pieces] and the original [separators] that
/// sat between them (one fewer separator than pieces).
class _Paragraphs {
  _Paragraphs(this.pieces, this._separators);

  final List<String> pieces;
  final List<String> _separators;

  /// Restores the exact original break sequence around [translated] pieces.
  String rejoin(List<String> translated) {
    final buffer = StringBuffer();
    for (var i = 0; i < translated.length; i++) {
      buffer.write(translated[i]);
      if (i < _separators.length) buffer.write(_separators[i]);
    }
    return buffer.toString();
  }
}
