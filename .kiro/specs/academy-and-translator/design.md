# Design Document: academy-and-translator

## Overview

This feature inserts a new **Academy_Screen** between the existing
`Title_Screen` and the existing `Intro_Sequence`, and adds a global, on-the-fly
**translator** reachable from every screen.

New player flow:

```
Title_Screen → (Play) → Academy_Screen → (Continue) → Intro_Sequence → … (existing flow unchanged)
```

The work breaks into three cooperating feature areas:

1. **Academy screen** (`lib/screens/academy_screen.dart`) — a scene-layout
   backdrop (`scroll_open_bg.webp`) that, on a **first visit**, unrolls the
   scroll (`scroll_unroll_01…30.webp` as a `FrameAnimationWidget`), plays the
   rustle sound, types the welcome text with a chimes loop, then raises the
   player's book and flies it up to the book slot in the top bar. On a **returning
   visit** it shows the open scroll with full text, the Book_Button already in
   the top bar, and the Continue button immediately. Covers Requirements 1–8, 13.

2. **Persistent Book_Button + Book_Overlay shell** — one shared
   `BookButton` widget that appears at the right end of the top bar on every screen after its
   first appearance, opening a modal `BookOverlay` with code-drawn Halloween
   parchment, three ribbon tabs (Tonight / Artifacts / Recipes; see `book-journal-artifacts`) and the first page text.
   Covers Requirements 7, 9.

3. **Globe translator + translating `Text`** — a `LanguageState` inherited scope
   (mirroring the existing `AudioState` pattern), a shared `GlobeButton` opening
   a `Language_Picker` of ten languages, a singleton `TranslationService` that
   fetches translations over HTTP into an **in-memory-only** cache and bumps a
   `ValueNotifier<int>` revision, and a drop-in translating `Text` widget
   (`tr_text.dart`) that rebuilds on revision. Covers Requirements 10, 11, 12,
   13, 14.

Every animation uses only frame swaps, opacity fades, and uniform transforms
(no video, no shaders, ≤20 simultaneous trail items) so the feature stays smooth
in Chrome on a 2014 Intel laptop at 1280×800 and scales to phone portrait
(steering: `tech.md`, `scene-layout.md`). All user-visible text comes from
`assets/data` (never hard-coded), colors/fonts live in `theme.dart`, and the
translation cache is never written to disk (steering: `tech.md` safety rules,
Requirement 11.6/11.14).

### Player-facing text rule

All player-facing text (scroll text, book pages, dialogue, button labels,
certificate text, and so on) MUST be copied **word for word** from the author's
request or the game script, with identical punctuation. Never write, invent,
shorten, or paraphrase player-facing text.

If a required text has not yet been provided by the author, put the literal
placeholder `TODO: text from author` in the data file and ask the author for it
— never fill it in, not even as a sample or example.

This mirrors the rule now in steering (`product.md`). It is why
`academy_texts.json` contains the author's exact text and why no example or
sample copy appears anywhere in the data files.

---

## Architecture

### Component and navigation overview

```mermaid
graph TD
  subgraph Root["main() — app bootstrap"]
    AS["AudioState<br/>(existing ChangeNotifier)"]
    LS["LanguageState<br/>(new ChangeNotifier)"]
    AS --> ASC["AudioStateScope<br/>(InheritedNotifier)"]
    LS --> LSC["LanguageScope<br/>(InheritedNotifier)"]
    ASC --> LSC
    LSC --> APP["HexAndHerbApp (MaterialApp)"]
  end

  APP -->|"Routes.title '/'"| TITLE["TitleScreen"]
  APP -->|"Routes.academy '/academy' (NEW)"| ACAD["AcademyScreen"]
  APP -->|"Routes.intro '/intro'"| INTRO["IntroScreen (unchanged)"]
  APP -->|"Routes.crossroads /wizard /yaga"| REST["existing screens"]

  TITLE -->|"Play → pushNamed(academy)"| ACAD
  ACAD -->|"Continue → pushReplacementNamed(intro)"| INTRO
```

### Per-screen overlay (shared corner controls + persistent book)

```mermaid
graph TD
  SCREEN["Any screen's Stack"] --> CORNER["CornerControls widget<br/>(SoundToggle + GlobeButton, &le;16px apart)"]
  SCREEN --> BOOK["BookButton widget<br/>(right end of the top bar, 44x44+)"]
  GLOBE["GlobeButton tap"] --> PICKER["Language_Picker (modal)"]
  PICKER -->|"select"| LS2["LanguageState.setLanguage()"]
  BOOK -->|"tap"| OVL["BookOverlay (modal, code-drawn parchment)"]
```

### Translation data flow

```mermaid
sequenceDiagram
  participant W as translating Text widget (tr_text.dart)
  participant TS as TranslationService (singleton)
  participant C as In-memory cache (Map)
  participant H as http (clients5.google.com)
  participant R as revision (ValueNotifier<int>)

  W->>TS: t(source)  // build time, sync
  alt lang == en OR skip-rule OR cached
    TS-->>W: cached/English (no request)
  else cache miss, not pending
    TS-->>W: English source (immediate)
    TS->>H: GET translate_a/t?...&tl=<lang>&q=<source>
    H-->>TS: ["t"] or [["t","en"]]  (or error)
    alt success + parses
      TS->>C: store (lang, source) → translated
      TS->>R: value++  (bump revision)
    else failure/timeout/offline/malformed
      TS->>TS: keep English, store nothing
    end
  end
  R-->>W: ValueListenableBuilder rebuilds → TS.t(source) now cached
```

The `LanguageScope` also notifies: when the player changes language, every
translating `Text` (tr_text.dart) depends on `LanguageScope` and rebuilds,
re-querying `TranslationService.t` for the new language.

---

## Components and Interfaces

All signatures are Dart 3.1 compatible (no records-as-public-API churn, no
Dart 3.2+ features). New files follow `structure.md`:
`lib/services/` (new) for the translation service, `lib/widgets/` for reusable
pieces, `lib/screens/` for the one new screen, `lib/data/` for loaders,
`lib/game/` for the language state logic, `assets/data/` for text.

### 1. `lib/main.dart` — route + scope wiring (edit existing)

Add the academy route and wrap the app with `LanguageScope` **outside**
`AudioStateScope` (both are independent inherited notifiers):

```dart
abstract class Routes {
  static const String title      = '/';
  static const String academy    = '/academy';   // NEW
  static const String intro      = '/intro';
  static const String crossroads = '/crossroads';
  static const String wizard     = '/wizard';
  static const String yaga       = '/yaga';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final audioState = AudioState();
  await audioState.init();
  final languageState = LanguageState();
  await languageState.init();                     // restore persisted language
  runApp(
    AudioStateScope(
      notifier: audioState,
      child: LanguageScope(
        notifier: languageState,
        child: const HexAndHerbApp(),
      ),
    ),
  );
}
```

In `HexAndHerbApp.build`, add to the `routes:` map:

```dart
Routes.academy: (_) => const AcademyScreen(),
```

`TranslationService.instance.revision` and the `LanguageScope` are read where
the translating `Text` (tr_text.dart) is built; no global rebuild wiring is
needed in `main`.

### 2. `lib/game/language_state.dart` — `LanguageState` + `LanguageScope` (new)

Mirrors `audio_state.dart` exactly (same `ChangeNotifier` +
`InheritedNotifier` + `.of(context)` pattern). Owns the current
`Display_Language` and persists it (Requirement 10.4–10.7).

```dart
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/languages.dart';

class LanguageState extends ChangeNotifier {
  static const _prefKey = 'display_language'; // stores Language.code

  Language _language = kLanguages.first;      // English default
  Language get language => _language;
  String get code => _language.code;

  /// True after a failed save so the UI can show a "not saved" hint
  /// (Requirement 10.7). Reset on the next successful save.
  bool _lastSaveFailed = false;
  bool get lastSaveFailed => _lastSaveFailed;

  /// Restore the persisted language, defaulting to English (10.5, 10.6).
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      _language = _byCodeOrEnglish(saved);
    } catch (_) {
      _language = kLanguages.first;           // unreadable → English
    }
    notifyListeners();
  }

  /// Set + persist the language; keep it in memory even if the write fails.
  Future<void> setLanguage(Language lang) async {
    _language = lang;
    _lastSaveFailed = false;
    notifyListeners();                         // picker closes, translating Text rebuilds
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, lang.code);
    } catch (_) {
      _lastSaveFailed = true;                  // kept in memory for session
      notifyListeners();
    }
  }

  static Language _byCodeOrEnglish(String? code) =>
      kLanguages.firstWhere((l) => l.code == code,
          orElse: () => kLanguages.first);
}

class LanguageScope extends InheritedNotifier<LanguageState> {
  const LanguageScope({
    super.key,
    required LanguageState notifier,
    required super.child,
  }) : super(notifier: notifier);

  static LanguageState of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<LanguageScope>()!
      .notifier!;
}
```

### 3. `lib/data/languages.dart` — `Language` model + list (new)

```dart
import 'package:flutter/foundation.dart';

@immutable
class Language {
  const Language({
    required this.code,        // Google `tl` code
    required this.englishName,
    required this.nativeName,  // shown in the picker
    required this.flag,        // emoji flag
  });

  final String code;
  final String englishName;
  final String nativeName;
  final String flag;
}

/// Exactly ten languages, in the fixed order required by 10.3.
const List<Language> kLanguages = [
  Language(code: 'en', englishName: 'English',    nativeName: 'English',     flag: '🇬🇧'),
  Language(code: 'uk', englishName: 'Ukrainian',  nativeName: '<native name>',  flag: '🇺🇦'),
  Language(code: 'pl', englishName: 'Polish',     nativeName: 'Polski',      flag: '🇵🇱'),
  Language(code: 'de', englishName: 'German',     nativeName: 'Deutsch',     flag: '🇩🇪'),
  Language(code: 'es', englishName: 'Spanish',    nativeName: 'Español',     flag: '🇪🇸'),
  Language(code: 'fr', englishName: 'French',     nativeName: 'Français',    flag: '🇫🇷'),
  Language(code: 'it', englishName: 'Italian',    nativeName: 'Italiano',    flag: '🇮🇹'),
  Language(code: 'pt', englishName: 'Portuguese', nativeName: 'Português',   flag: '🇵🇹'),
  Language(code: 'bg', englishName: 'Bulgarian',  nativeName: '<native name>', flag: '🇧🇬'),
  Language(code: 'sr', englishName: 'Serbian',    nativeName: 'Srpski',      flag: '🇷🇸'),
];
```

The native names of Ukrainian and Bulgarian contain Cyrillic — explicitly
permitted by Requirement 14.5 (picker language names and runtime translations).
No other Cyrillic appears in code/comments/asset names.

### 4. `lib/services/translation_service.dart` — `TranslationService` (new singleton)

Mirrors the `DialogueService` / `AudioService` singleton style
(`TranslationService._()` + `static final instance`). Pure logic + HTTP; no
widgets. Uses the `http` package (pinned — see Dependencies).

```dart
class TranslationService {
  TranslationService._();
  static final TranslationService instance = TranslationService._();

  /// Cache: language code → (English source → translated text).
  /// In memory only; never serialized or written to disk (11.6, 11.14).
  final Map<String, Map<String, String>> _cache = {};

  /// Source+lang pairs with a request in flight (de-dupe, 11.2).
  final Set<String> _inFlight = {};

  /// Bumped by 1 whenever a new translation is stored (11.7).
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// Injectable HTTP client so tests can mock responses. Defaults to a
  /// real client created lazily.
  http.Client Function() clientFactory = () => http.Client();

  static const String _endpoint = 'https://clients5.google.com/translate_a/t';

  /// Synchronous lookup used by the translating Text (tr_text.dart) at build time.
  /// Returns the cached translation when present, otherwise returns the
  /// English [source] immediately and schedules a one-shot background fetch.
  String t(String source, String langCode) {
    if (langCode == 'en') return source;                 // 11.13
    if (_shouldSkip(source, langCode)) return source;    // 11.9
    final cached = _cache[langCode]?[source];
    if (cached != null) return cached;                   // 11.1
    _scheduleFetch(source, langCode);                    // 11.2 (de-duped)
    return source;                                       // English fallback
  }

  /// Future form (11.3): always resolves, never throws; English on failure.
  Future<String> translate(String source, String langCode) async {
    if (langCode == 'en') return source;                 // 11.13
    if (_shouldSkip(source, langCode)) return source;    // 11.9
    final cached = _cache[langCode]?[source];
    if (cached != null) return cached;                   // 11.1
    final result = await _fetchAndStore(source, langCode);
    return result ?? source;                             // 11.12
  }

  // ── internal ──────────────────────────────────────────────────────────

  void _scheduleFetch(String source, String langCode) {
    final key = '$langCode\u0000$source';
    if (_inFlight.contains(key)) return;                 // de-dupe (11.2)
    _inFlight.add(key);
    _fetchAndStore(source, langCode).whenComplete(() => _inFlight.remove(key));
  }

  /// Translates [source], fetching every paragraph **in parallel** so a
  /// multi-paragraph Scroll_Text can resolve within the ~2 s wait window
  /// (11.8, 13.2). Returns the final string on success (already cached +
  /// revision bumped) or null on any failure.
  Future<String?> _fetchAndStore(String source, String langCode) async {
    final allCaps = _isAllCaps(source);                  // 11.10
    final paragraphs = _splitParagraphs(source);         // 11.8
    try {
      // One concurrent request per paragraph (all-caps soft-case per
      // paragraph), awaited together with Future.wait.
      final results = await Future.wait(
        paragraphs.pieces.map(
          (para) => _requestOne(allCaps ? _softCase(para) : para, langCode),
        ),
      );
      if (results.any((r) => r == null)) {
        return null;                                     // any paragraph failed
      }
      final translatedParas = results.cast<String>();
      var joined = paragraphs.rejoin(translatedParas);   // 11.8 preserve breaks
      if (allCaps) {
        joined = joined.toUpperCase();                   // 11.10 re-upper
      } else {
        joined = _matchFirstLetterCase(joined, source);  // 11.11
      }
      (_cache[langCode] ??= {})[source] = joined;        // 11.6 in-memory
      revision.value += 1;                               // 11.7
      return joined;
    } catch (_) {
      return null;                                       // 11.12 never throws
    }
  }

  /// Single-paragraph request. Returns the parsed translation or null when
  /// the response does not match ["t"] or [["t","en"]] (11.4, 11.5).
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
      return _parseResponse(resp.body);                  // 11.4 / 11.5
    } finally {
      client.close();
    }
  }
}
```

Helper outlines (pure functions — the heart of the unit tests):

```dart
/// Parses ["translation"] or [["translation","en"]]; returns the first
/// string element, or null when the shape does not match (11.4, 11.5).
String? _parseResponse(String body) {
  final decoded = jsonDecode(body);
  if (decoded is List && decoded.isNotEmpty) {
    final first = decoded.first;
    if (first is String) return first;                   // ["t"]
    if (first is List && first.isNotEmpty && first.first is String) {
      return first.first as String;                      // [["t","en"]]
    }
  }
  return null;
}

/// Skip set (11.9): digits-only, emoji-only, a flag symbol, an already-stored
/// translation, or exactly "Hex & Herb".
bool _shouldSkip(String s, String langCode) {
  if (s == 'Hex & Herb') return true;
  final trimmed = s.trim();
  if (trimmed.isEmpty) return true;
  if (_isDigitsOnly(trimmed)) return true;
  if (_isEmojiOnly(trimmed)) return true;                // covers flag symbols
  if (_isAlreadyTranslation(s, langCode)) return true;   // value already cached
  return false;
}

bool _isDigitsOnly(String s) => RegExp(r'^[0-9\s.,:%+\-/]+$').hasMatch(s);

/// True when every "cased" letter is uppercase (11.10). Strings with no
/// cased letters are not treated as all-caps.
bool _isAllCaps(String s) {
  final hasCased = s.runes.any((r) {
    final c = String.fromCharCode(r);
    return c.toLowerCase() != c.toUpperCase();
  });
  return hasCased && s == s.toUpperCase();
}

/// Lower-cases an all-caps label so the engine returns a natural phrase,
/// which is re-uppercased afterward (11.10).
String _softCase(String s) => s.toLowerCase();

/// Forces the first cased letter of [result] to match the case of the first
/// cased letter of [source] (11.11).
String _matchFirstLetterCase(String result, String source) { /* … */ }

/// Splits on blank-line / newline paragraph breaks, remembering the exact
/// separators so [rejoin] restores them byte-for-byte (11.8, 5.2, 7.5).
_Paragraphs _splitParagraphs(String s) { /* … */ }
```

`_Paragraphs` is a small value holder (`pieces` + original separators) with a
`rejoin(List<String>)` method so the recombined text preserves the exact break
sequence. Paragraphs are fetched **in parallel** via `Future.wait` (one
`_requestOne` future per paragraph) rather than in a sequential loop, so a
multi-paragraph Scroll_Text resolves within the ~2 s wait window (13.2); if any
paragraph result is null, the whole translation is treated as failed (return
null, cache nothing, no revision bump). A `@visibleForTesting void
resetForTesting()` clears `_cache`, `_inFlight`, and `revision.value`, matching
`DialogueService`'s test helpers.

### 5. `lib/widgets/tr_text.dart` — translating `Text` (new, drop-in replacement)

The translating widget class is **named `Text`** (not `TrText`) and lives in
`lib/widgets/tr_text.dart`. Screens import material with `hide Text` and then
import this file, so every existing `Text(...)` call site resolves to our
translating `Text` with **no call-site edits**. Internally our `Text` delegates
to the real Flutter text widget, imported with a prefix
(`import 'package:flutter/widgets.dart' as w;` → render `w.Text(...)`).

The constructor mirrors the `Text` parameters actually used in the codebase:
positional `data`, plus `key`, `style`, `textAlign`, `maxLines`, `overflow`
(these match the existing call sites in `title_screen.dart` and
`crossroads_screen.dart`).

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter/widgets.dart' as w;

import '../game/language_state.dart';
import '../services/translation_service.dart';

/// Drop-in replacement for Flutter's Text that translates on the fly.
/// Screens do `import 'package:flutter/material.dart' hide Text;` then
/// `import '../widgets/tr_text.dart';`, so every `Text(...)` call site
/// resolves to this widget with no call-site changes.
class Text extends StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  final String data;                 // English source, ≤ 2000 chars (12.1)
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context).language;   // rebuild on lang change
    if (lang.code == 'en') {                            // 12.5 no request
      return _text(data);
    }
    return ValueListenableBuilder<int>(                 // 12.3 rebuild on revision
      valueListenable: TranslationService.instance.revision,
      builder: (_, __, ___) {
        final shown = TranslationService.instance.t(data, lang.code); // 12.2/12.4
        return _text(shown);
      },
    );
  }

  // Delegates to the real Flutter text widget (prefixed `w`).
  w.Text _text(String s) => w.Text(
        s,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      );
}
```

Fallback behavior (12.4, 12.6): when no translation is available `t()` returns
the English source, so the translating `Text` always renders readable text and
never throws. Requirement 12.7 (used for every visible string) is satisfied by
migrating the existing screens — each screen that shows text adds
`import 'package:flutter/material.dart' hide Text;` and
`import '../widgets/tr_text.dart';`. Existing `Text(...)` usages then
automatically translate; **no call site needs renaming** (Requirement 12.7).
Dialogue keys still come from `DialogueService`, and the translating `Text`
wraps the resulting string.

Where the requirements say "TrText", it is implemented as this drop-in widget
class named `Text` in `tr_text.dart`.

### 6. `lib/widgets/globe_button.dart` + `CornerControls` (new)

- **`GlobeButton`** — a shared 44×44 `IconButton` (`Icons.language`) matching
  `SoundToggleWidget`'s structure. On tap it opens the Language_Picker via
  `showModalBottomSheet` (phone-friendly) or `showDialog`, listing
  `kLanguages` in order with `flag + nativeName`. Selecting calls
  `LanguageScope.of(context).setLanguage(lang)` then closes (10.2–10.4). If
  `languageState.lastSaveFailed`, show a brief `SnackBar`/inline hint (10.7).
- **`CornerControls`** — a tiny `Row` placing `SoundToggleWidget` and
  `GlobeButton` ≤16px apart, dropped into each screen's corner in place of the
  current bare `SoundToggleWidget` (10.1). This keeps a single shared source for
  the corner UI across screens.

```dart
class GlobeButton extends StatelessWidget {
  const GlobeButton({super.key, this.iconSize, this.iconColor});
  final double? iconSize;
  final Color? iconColor;
  // build(): IconButton(Icons.language) → _openPicker(context)
}

class CornerControls extends StatelessWidget {
  const CornerControls({super.key, this.iconSize, this.iconColor});
  // Row(mainAxisSize: min, children: [GlobeButton(...), SizedBox(width: 12),
  //   SoundToggleWidget(...)])
}
```

Wiring into existing screens:

- `title_screen.dart`, `intro_screen.dart`, `crossroads_screen.dart` place
  `SoundToggleWidget` in a `Positioned` corner — replace each with
  `Positioned(... child: CornerControls(...))`, preserving the existing
  `iconSize`/`iconColor` overrides where present.
- `wizard_placeholder_screen.dart` and `yaga_placeholder_screen.dart` embed a
  bare `SoundToggleWidget` inline in a centered `Column`; add `CornerControls`
  as a `Positioned` corner element by wrapping each screen body in a `Stack`
  (they currently have no `Stack`), keeping the inline toggle or swapping it for
  the shared corner controls. Keep the change minimal and consistent.

The persistent `BookButton` (Req 9) is likewise placed at the right end of the
shared top bar on each post-academy screen. Since routes are separate widgets, each screen
includes its own `CornerControls` and `BookButton`; the shared widget classes
guarantee one implementation (9.1, 10.1).

### 7. `lib/widgets/book_button.dart` — `BookButton` (new shared widget)

A single button at the right end of the shared top bar, min 44×44 (9.2–9.4). Pulses (scale
1.0↔≤1.15, period 800–1500 ms) via an `AnimationController` until first tapped,
then holds at 1.0 (6.5, 6.6). Tapping opens `BookOverlay` (7.1, 9.5); if an
overlay is already open it is a no-op (9.6, tracked by a static
`BookOverlay.isOpen` guard). Uses `book_closed.webp` with a
`PlaceholderWidget`-style brown "Book" fallback on load error (6.7).

```dart
class BookButton extends StatefulWidget {
  const BookButton({super.key});
}
```

Every screen renders one `BookButton` after it first appears. The Academy screen
is the only place it is *created by the fly animation*; on all later screens it
is placed directly in the `Stack`. (Because screens are separate routes, each
screen includes its own `BookButton` in its `Stack`; the shared widget
guarantees identical implementation per 9.1.)

### 8. `lib/widgets/book_overlay.dart` — `BookOverlay` (new)

Modal opened with `showGeneralDialog` (barrier blocks the screen beneath, 7.1)
with a short fade (≤300 ms). Content is a parchment page drawn entirely in code
(a `CustomPainter` / shapes: rounded parchment rect, simple pumpkin ovals,
candle rectangles with flame triangles — original shapes, no external art, 7.2).
Three ribbon tabs "Tonight" / "Artifacts" / "Recipes" (7.3, updated by `book-journal-artifacts`); Tonight active on open with the
`Book_First_Page` text from `AcademyTexts` (7.4, 7.5, rendered with the
translating `Text`).
Recipes tab is empty, no error (7.7). A 44×44 close ✕ dismisses within 300 ms
(7.9, 7.10). On the first close it writes the Academy_Completed_Flag (see §12).
If the first-page text fails to load, the overlay stays open and shows an
in-page "page unavailable" message built from `AcademyTexts` (7.6), never a
hard-coded welcome string (7.8).

```dart
class BookOverlay {
  static bool isOpen = false;        // 9.6 guard
  static Future<void> open(BuildContext context) { /* showGeneralDialog */ }
}
```

### 9. `lib/data/academy_texts.dart` — `AcademyTexts` loader (new)

Same loader style as `DialogueService` (singleton, `rootBundle.loadString`,
try/catch → empty on failure, `@visibleForTesting` resets). Loads
`assets/data/academy_texts.json`.

```dart
class AcademyTexts {
  AcademyTexts._();
  static final AcademyTexts instance = AcademyTexts._();

  List<String>? _scrollParagraphs;      // null until load; [] on failure
  List<String>? _bookFirstPageParagraphs;

  Future<void> load() async { /* read + decode, [] on any error */ }

  /// Paragraphs joined with "\n\n"; empty string when unavailable (5.5).
  String get scrollText => (_scrollParagraphs ?? const []).join('\n\n');
  String get bookFirstPage =>
      (_bookFirstPageParagraphs ?? const []).join('\n\n');

  bool get scrollLoaded => _scrollParagraphs != null && _scrollParagraphs!.isNotEmpty;
  bool get bookFirstPageLoaded =>
      _bookFirstPageParagraphs != null && _bookFirstPageParagraphs!.isNotEmpty;
}
```

The getters still join paragraphs with `"\n\n"`; there are simply no
intra-paragraph `"\n"` to preserve (each paragraph is a single line). The
per-paragraph parallel translation (`Future.wait`, one request per paragraph)
behavior is unchanged (Req 11.8).

### 10. `lib/data/academy_prefs.dart` — Academy_Completed_Flag accessor (new)

A tiny accessor so the flag logic lives in one place (§12 / Req 8, 3).

```dart
class AcademyPrefs {
  AcademyPrefs._();
  static const String _flagKey = 'academy_completed';

  /// Returns true only if the flag is readable AND true. Any read failure
  /// returns false → treated as a first visit (3.4).
  static Future<bool> isCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_flagKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Writes the flag true. Called exactly once, on the first Book_Overlay
  /// close (8.1). Best-effort; swallows write errors.
  static Future<void> markCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_flagKey, true);
    } catch (_) {/* best effort */}
  }
}
```

### 11. `lib/screens/academy_screen.dart` — `AcademyScreen` (new)

`StatefulWidget` (like `IntroScreen` / `TitleScreen`). Drives the first-visit
state machine and the returning-visit shortcut.

**Lifecycle:**
1. `initState` → post-frame `_initialize()`:
   - `await AcademyTexts.instance.load()`.
   - Precache `scroll_open_bg.webp`, all 30 unroll frames, and `book_closed.webp`
     (`precacheImage`), showing a `CircularProgressIndicator` loading state
     meanwhile (14.7, 14.8) — same pattern as `TitleScreen._ready`.
   - `final completed = await AcademyPrefs.isCompleted();`
2. If `completed` → enter **returning-visit** state (Req 3): show
   `scroll_open_bg` + full `Scroll_Text` immediately (within 100 ms), Book_Button
   already in the corner (no fly), no rustle sound, Continue visible (3.1–3.6, 6.8,
   8.4).
3. Else → **first-visit** state machine:

```
precache/ready
  → unroll:   FrameAnimationWidget(frames: 30, fps: 7.75, loop:false)
              + AudioService.loop(scroll_unroll.mp3) when sound on & nothing else playing (2.1, 2.2)
  → onComplete: stop rustle (2.3) → show scroll_open_bg + begin typewriter
  → typing:   Typewriter of Scroll_Text (10–60 cps) + academy_chimes loop (2.4, 2.5)
              (Req 13 translated-text rules applied here, see below)
  → typed:    stop chimes within 100 ms (2.6) → book rise (400–800 ms, glow)
  → fly:      BookFlyAnimation up to the top-bar book slot (400–800 ms, ≤20 glow dots) (6.1–6.4)
  → idle:     Book_Button pulsing in corner; Continue still hidden (8.3)
```

`Skip_Button` (top edge, ≥44×44, 4.1) jumps directly to the open-scroll end
state with full text (4.2); a tap on the parchment completes the typewriter
(4.3). Either transition first stops the chimes loop and the rustle so no two
sounds overlap (4.4); once fully shown, further taps are ignored (4.5).

**Scene layout (scroll fit, Req 5 + `scene-layout.md`):** `scroll_open_bg` is a
square backdrop rendered `BoxFit.cover` to fill the screen. The parchment text
area is a safe rectangle (fractions of the displayed backdrop) chosen per the
four aspect-ratio layouts (phonePortrait <0.65, tabletPortrait 0.65–<1.0,
landscape 1.0–<1.9, phoneLandscape ≥1.9) derived from `MediaQuery` width/height,
reusing the same cover transform as the backdrop. The text widget is wrapped in
a `ClipRect` + `SingleChildScrollView` so overflow scrolls within the parchment
and no pixel draws on the surrounding scene (5.3, 5.4).

**Req 13 integration in the typewriter:** when `lang != en`, the screen asks
`TranslationService.instance.translate(scrollText, code)` and waits up to 2 s
before typing (13.2). If the translation arrives in the window, type it (13.1,
13.3). If not, type the English text and, when the translation later arrives
(observed via the `revision` notifier), swap the whole displayed text to the
translation (13.4). When `lang == en`, type English immediately (13.5).

`Continue_Button` appears only after the first overlay close (8.1, 8.3) on a
first visit, or immediately on a returning visit (8.4); tapping it does
`Navigator.pushReplacementNamed(context, Routes.intro)` and removes the Academy
screen (8.2, 1.2). The screen also renders `CornerControls` and its own
`BookButton` once the book exists.

The Title screen change: `TitleScreen._onPlay()` keeps
`AudioService.instance.allowPlayback()` then navigates to **`Routes.academy`**
instead of `Routes.intro` (1.1).

### 12. `lib/widgets/typewriter_text.dart` — typewriter controller/widget (new)

Letter-by-letter reveal at a fixed cps in range (constant ~35 cps, within both
10–60 and the tighter 20–60 for translated text). Supports tap-to-complete and
whole-text swap.

```dart
class TypewriterText extends StatefulWidget {
  const TypewriterText({
    super.key,
    required this.text,          // target full string (English or translated)
    required this.charsPerSecond,
    this.style,
    this.onFinished,
  });
  final String text;
  final double charsPerSecond;   // 10..60
  final TextStyle? style;
  final VoidCallback? onFinished;
}

abstract class TypewriterController {
  void completeNow();            // reveal full text at once (4.3)
  void swapTo(String newText);   // replace whole text (translation, 13.4)
}
```

Implementation uses a `Ticker` (like `FrameAnimationWidget`) computing the
visible length from elapsed time. `completeNow()` sets visible length to
`text.length` and fires `onFinished`. `swapTo(newText)` replaces the target and
shows it in full (the translation arrives after the English text is already
fully typed). The terminal displayed string always equals the full current
target.

### 13. `lib/widgets/book_fly_animation.dart` — `BookFlyAnimation` (new)

Code-only rise + fly: an `AnimationController` tweening `Offset` (scroll center →
the top-bar book slot), uniform `scale`, and `opacity`; a short golden trail of **≤20**
`_GlowDot`s each fading to 0 within 600 ms, drawn with a `CustomPainter`
(no particle engine, 6.2, 6.3). On completion it reports to `AcademyScreen`,
which then shows the `BookButton` in the corner (6.4).

### 14. `lib/game/audio_service.dart` — minimal looping extension (edit existing)

The current `play()` keeps a single `AudioPlayer` and disposes it on each call
— already enforcing "one sound at a time". For the chimes loop plus the one-shot
rustle, extend minimally without a second concurrent player (dialogue rule:
voice/music sounds never overlap):

```dart
/// Like [play] but loops the asset seamlessly. Still uses the single
/// [_player] slot, so starting any other sound stops this loop first.
Future<void> loop(String assetPath, AudioState audioState) async {
  // same guards + prefix strip as play(); then:
  // await _player?.dispose(); _player = AudioPlayer();
  // await _player!.setReleaseMode(ReleaseMode.loop);
  // await _player!.setSourceAsset(stripped); await _player!.resume();
}
```

`stop()` already disposes the single player, so stopping the chimes/rustle
before the next sound is a single `stop()` call. This keeps the existing
single-player design and guarantees no two sounds overlap (2.2, 2.3, 2.6, 4.4).
Missing audio is caught and logged, flow continues silently (2.10, 2.2 gated by
sound toggle).

### Pubspec / asset manifest

`pubspec.yaml` currently lists `assets/images/intro/`, `assets/audio/`,
`assets/data/`. The academy images folder is **not** yet declared, so add:

```yaml
    - assets/images/academy/
```

and add the pinned dependency (see Dependencies). No other asset folders are
needed (the audio files and `academy_texts.json` fall under the existing
`assets/audio/` and `assets/data/` entries).

---

## Data Models

### Language

Immutable value object (see §3): `code` (Google `tl`), `englishName`,
`nativeName`, `flag` (emoji). The canonical `kLanguages` list holds exactly ten
entries in fixed order.

### academy_texts.json

Stored as **arrays of paragraph strings** (not a single `\n\n` blob). Rationale:
the per-paragraph structure maps directly to Requirement 11.8 (translate one
paragraph at a time and recombine) and 5.2/7.5 (paragraph count and order
preserved exactly). Joining with `"\n\n"` for display is trivial and
unambiguous, whereas embedding `\n` inside one string risks losing the exact
break sequence after a round-trip through the translator.

Each paragraph of the `scroll_text` is one array item. Each paragraph is a
single line of text with **no internal line breaks**: the translator translates
each paragraph as one whole piece, so it never splits a sentence mid-line
(tested: line-by-line splitting made Polish mistranslate "does the veil" into
the question word "czy"). Inside a paragraph the text wraps naturally to the
parchment width at render time. This is the **exact, final text** and **MUST NOT
be altered, shortened, or paraphrased** during implementation.

```json
{
  "scroll_text": [
    "Hex & Herb Academy of Magic",
    "Greetings, young master!",
    "Before becoming a true master, every apprentice of our Academy must face one task: to create a book of their very own. With it, they will help animals, people, magical beings and every other living creature. No two books are ever alike.",
    "Tonight is Hallowe'en. Only on this one night, from sunset until the first light of dawn, does the veil between the worlds grow thin. When the sun rises, the veil closes again — so every page must be gathered before dawn.",
    "Set off into the enchanted forest on Hallowe'en night. Find the magic crossroads and speak the spell — and helpers from the other world will appear.",
    "Every word you hear and every choice you make tonight will be written in your book. But when dawn comes, only the recipes will stay.",
    "Your book is waiting for you, young master. May your candle never go out!"
  ],
  "book_first_page": [
    "Greetings, young master! This is your book. Tonight it will keep your journey — every word, every choice. At dawn the ink of the night will fade, and only the recipes you gathered will remain. Take them home with you."
  ],
  "page_unavailable": "This page is not available right now."
}
```

The `scroll_text` has **7 paragraphs** and the `book_first_page` has **1
paragraph**; paragraph count, order, and the exact punctuation (the em dash "—"
and the apostrophes in "Hallowe'en") must be preserved exactly. The
per-paragraph array shape maps to per-paragraph translation (Req 11.8) and
preserves paragraph breaks (Req 5.2, 7.5).

For the typewriter and scroll display, the array items (paragraphs) are joined
with a double newline `"\n\n"` (paragraph break); there are **no** single `"\n"`
breaks inside a paragraph. `page_unavailable` supplies the in-page failure
message for 7.6 from data, not a hard-coded string.

### Translation cache

`Map<String /*langCode*/, Map<String /*English source*/, String /*translated*/>>`,
held only in `TranslationService` memory. Never serialized. Cleared on
`resetForTesting()`.

### Revision notifier

`ValueNotifier<int>` on `TranslationService`, starts at 0, `+= 1` on each
successful new translation; drives translating `Text` (tr_text.dart) rebuilds.

### Academy_Completed_Flag

Single `bool` in `SharedPreferences` under key `academy_completed`, written
`true` exactly once on the first `BookOverlay` close.

### Display_Language

Persisted as the selected `Language.code` string under `display_language`;
restored on launch, default `en`.

---

## Error Handling

- **Missing scroll/unroll frames** → `FrameAnimationWidget` already shows a
  `PlaceholderWidget` ("Scroll", parchment color) per frame and continues; the
  missing path is logged via `debugPrint` (2.9).
- **Missing `book_closed.webp`** → brown rounded "Book" placeholder at the same
  anchor/size; the rise/fly flow continues using the placeholder (6.7).
- **Missing `scroll_open_bg.webp`** → parchment-colored placeholder backdrop;
  flow continues.
- **Missing / failing audio** (rustle or chimes) → `AudioService` catches the
  exception, logs the path, and the flow continues silently; because the single
  player is always stopped before the next sound starts, two sounds never
  overlap (2.10, 2.2, 2.3, 2.6, 4.4).
- **Translation errors / timeouts / offline / malformed** → `translate`/`t`
  return the English source, cache nothing on malformed/failure, never throw to
  the widget (11.5, 11.12, 12.6). Paragraphs are fetched in parallel
  (`Future.wait`); if any one paragraph fails, the whole translation is treated
  as failed. The translating `Text` keeps showing English.
- **Prefs read failure** → `AcademyPrefs.isCompleted()` returns `false`
  (treated as first visit, 3.4); `LanguageState.init` falls back to English on
  read failure.
- **Prefs write failure** → `LanguageState.setLanguage` keeps the chosen
  language in memory for the session and sets `lastSaveFailed` so the picker can
  show a "not saved" hint (10.7); `AcademyPrefs.markCompleted` is best-effort.
- **Malformed / missing `academy_texts.json`** → `AcademyTexts` falls back to
  empty lists; the Academy renders the parchment with no text and **no**
  hard-coded fallback welcome (5.5, 5.6); the Book_Overlay stays open and shows
  the data-driven `page_unavailable` message (7.6, 7.8).
- **Book_Overlay re-open** → guarded by `BookOverlay.isOpen`; a second tap is a
  no-op preserving the current overlay (9.6).

---

## Testing Strategy

Testing is intentionally light and uses **only the existing `flutter_test` dev
dependency** — no new dev packages, no property-based tests, no golden/snapshot
tests. Tests target Flutter 3.13.9 / Dart 3.1; `flutter analyze` must report
zero errors and zero warnings (14.6).

Tests use `flutter_test` with `SharedPreferences.setMockInitialValues` and an
injected mock `http.Client` via `TranslationService.clientFactory`.

### Unit tests

1. **Response parsing** — a body of the form `["translation"]` and a body of
   the form `[["translation","en"]]` both parse to `"translation"`; a malformed
   body returns `null` (the service returns English and caches nothing).
2. **English and offline/error fallback** — with language `'en'`, `t()` /
   `translate()` return the source unchanged and make no request; on a simulated
   HTTP error/timeout/offline, `translate()` resolves to the English source and
   never throws.
3. **Paragraph breaks preserved** — translating a multi-paragraph text splits
   into the same number of paragraphs and recombines with the same paragraph
   breaks, same count and order (using a fake client that echoes/translates per
   paragraph).
4. **Academy_completed flag** — `AcademyPrefs.isCompleted()` is `false` when
   unset (and when unreadable); `markCompleted()` sets it `true`; and after
   `markCompleted` a fresh read returns `true`.

No widget tests are required for sign-off beyond what the author chooses to add
later. There are no golden/snapshot tests, no property-based tests, and no new
dev dependencies (only `flutter_test`).

### Constraints honored

- Only approved packages, plus the pinned runtime `http: 1.1.0` (see below).
- `flutter analyze` clean (zero errors/warnings).
- Translation cache in memory only; no secrets; no built-in translation files.
- No Cyrillic in code/comments/asset names/commit messages (runtime
  translations and picker native names excepted, 14.5).

---

## Dependencies

Add to `pubspec.yaml` `dependencies:` (Requirement 14.1–14.4):

```yaml
  http: 1.1.0
```

**Version rationale:** on pub.dev, `http` 1.1.1 and later require a minimum Dart
SDK of 3.2; `http` **1.1.0** requires minimum Dart SDK **3.0**, which satisfies
the project's unchanged constraint `>=3.1.5 <4.0.0`. It is declared as an exact
pinned version (no caret) per 14.1. The SDK constraint is left exactly as
`>=3.1.5 <4.0.0` (14.2), and no Dart 3.2+ language features are used (14.3).
`http` is used only by `TranslationService`.

---

## Requirements Coverage Summary

| Requirement | Covered by |
|---|---|
| 1 Flow position | `main.dart` route, `TitleScreen._onPlay`, `AcademyScreen` Continue |
| 2 First-visit animation | `AcademyScreen` state machine, `FrameAnimationWidget`, `AudioService.loop` |
| 3 Returning visit | `AcademyPrefs.isCompleted`, returning-visit branch |
| 4 Skip / fast-forward | `Skip_Button`, parchment tap, `TypewriterController.completeNow` |
| 5 Text content & fit | `AcademyTexts`, scene-layout parchment clip/scroll |
| 6 Book fly | `BookFlyAnimation`, `BookButton` pulse |
| 7 Book overlay | `BookOverlay`, `AcademyTexts` |
| 8 Continue | overlay-close flag write, Continue button |
| 9 Persistent book button | shared `BookButton`, per-screen `Stack` |
| 10 Globe picker | `GlobeButton`, `LanguageState`, `kLanguages` |
| 11 Translation service | `TranslationService` |
| 12 TrText | translating `Text` in `tr_text.dart` |
| 13 Typewriter translated | `AcademyScreen` + `TypewriterText` + `translate` |
| 14 Dependencies | pinned `http 1.1.0`, pubspec asset entry, analyze-clean |
