import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'replay_mode.dart';

/// Loads and caches the Academy's player-facing text from
/// `assets/data/academy_texts.json`.
///
/// The author's text lives in the JSON data file, never hard-coded here.
///
/// Usage:
/// ```dart
/// await AcademyTexts.instance.load();
/// final scroll = AcademyTexts.instance.scrollText;
/// ```
class AcademyTexts {
  AcademyTexts._();

  /// The global singleton.
  static final AcademyTexts instance = AcademyTexts._();

  /// Null until [load] runs; `[]` on failure (distinguishes failed from
  /// never-loaded while the getters still return an empty string either way).
  List<String>? _scrollParagraphs;
  List<String>? _bookFirstPageParagraphs;

  /// Null until [load] runs; `''` on failure.
  String? _pageUnavailable;

  /// Texts of the book pages that are still locked (tab id → text).
  Map<String, String> _lockedPages = const {};

  /// Reads and decodes `assets/data/academy_texts.json`.
  ///
  /// On any error (missing file, malformed JSON, unexpected shape) the fields
  /// fall back to empty lists / an empty string so the getters never throw.
  Future<void> load() async {
    try {
      final raw = await rootBundle.loadString('assets/data/academy_texts.json');
      final decoded = jsonDecode(raw);

      if (decoded is! Map<dynamic, dynamic>) {
        debugPrint(
          '[AcademyTexts] Warning: academy_texts.json root is not a JSON '
          'object; falling back to empty text.',
        );
        _scrollParagraphs = const [];
        _bookFirstPageParagraphs = const [];
        _pageUnavailable = '';
        return;
      }

      _scrollParagraphs = _coerceStringList(decoded['scroll_text']);
      _replayNote = decoded['replay_note']?.toString() ?? '';
      _bookFirstPageParagraphs = _coerceStringList(decoded['book_first_page']);
      _pageUnavailable = decoded['page_unavailable']?.toString() ?? '';
      final locked = decoded['locked_pages'];
      _lockedPages = locked is Map
          ? {
              for (final e in locked.entries)
                e.key.toString(): e.value.toString(),
            }
          : const {};
    } on FormatException catch (e) {
      debugPrint(
        '[AcademyTexts] Warning: malformed academy_texts.json — $e. '
        'Falling back to empty text.',
      );
      _scrollParagraphs = const [];
      _bookFirstPageParagraphs = const [];
      _pageUnavailable = '';
    } on FlutterError catch (e) {
      debugPrint(
        '[AcademyTexts] Warning: could not load academy_texts.json — $e. '
        'Falling back to empty text.',
      );
      _scrollParagraphs = const [];
      _bookFirstPageParagraphs = const [];
      _pageUnavailable = '';
    } catch (e) {
      // Catches MissingPluginException and any other unexpected errors.
      debugPrint(
        '[AcademyTexts] Warning: unexpected error loading academy_texts.json '
        '— $e. Falling back to empty text.',
      );
      _scrollParagraphs = const [];
      _bookFirstPageParagraphs = const [];
      _pageUnavailable = '';
    }
  }

  /// Coerces a decoded JSON value into a list of strings, dropping nulls.
  List<String> _coerceStringList(dynamic value) {
    if (value is! List) return const [];
    return [
      for (final item in value)
        if (item != null) item.toString(),
    ];
  }

  /// Scroll paragraphs joined with a blank line; empty string when unavailable.
  /// In a replay of the demo the scroll ends with the replay rules (2 Dec:
  /// the stars count but buy nothing, the first night's cards stay).
  String get scrollText => [
        ...(_scrollParagraphs ?? const <String>[]),
        if (ReplayMode.on.value && _replayNote.isNotEmpty) _replayNote,
      ].join('\n\n');

  String _replayNote = '';

  /// Book first-page paragraphs joined with a blank line; empty when missing.
  String get bookFirstPage =>
      (_bookFirstPageParagraphs ?? const []).join('\n\n');

  /// The data-driven "page not available" message; empty when unavailable.
  String get pageUnavailable => _pageUnavailable ?? '';

  /// The text of a still-locked book page ('recipes', 'herbarium'); empty
  /// when missing.
  String lockedPage(String tab) => _lockedPages[tab] ?? '';

  /// True once the scroll text has loaded with at least one paragraph.
  bool get scrollLoaded =>
      _scrollParagraphs != null && _scrollParagraphs!.isNotEmpty;

  /// True once the book first page has loaded with at least one paragraph.
  bool get bookFirstPageLoaded =>
      _bookFirstPageParagraphs != null && _bookFirstPageParagraphs!.isNotEmpty;

  /// Resets the loaded text. Intended for use in tests only.
  @visibleForTesting
  void resetForTesting() {
    _scrollParagraphs = null;
    _bookFirstPageParagraphs = null;
    _pageUnavailable = null;
    _lockedPages = const {};
  }
}
