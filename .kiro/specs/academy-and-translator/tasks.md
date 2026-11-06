# Implementation Plan: academy-and-translator

## Overview

This plan builds the Academy screen, the persistent book button/overlay, and the
on-the-fly globe translator for the Flutter web game *Hex & Herb*, on top of the
already-implemented game-start feature. The design uses concrete Dart (Flutter
3.13.9 / Dart 3.1), so no implementation-language choice is needed.

Tasks are ordered so foundations land first (pubspec deps + asset entry,
`Language` model, `LanguageState`/`LanguageScope`, `TranslationService` and its
unit tests, the drop-in translating `Text`, `academy_texts.json` + loader + its
unit test, `AcademyPrefs` + its unit test), then the reusable UI widgets (corner
controls/globe, book button/overlay, typewriter, book-fly), then the Academy
screen, and finally the wiring and migration of existing screens plus `main.dart`
routing. Each step builds on the previous and ends integrated — no orphaned code.

Only the four plain `flutter_test` unit tests named in the design are written
(response parsing, English/offline fallback, paragraph-break preservation, and
the academy-completed flag). No new dev packages, no widget/golden/property
tests. All player-facing text is copied **verbatim** from `design.md`; nothing is
invented, shortened, or paraphrased.

## Tasks

- [x] 1. Add dependency, asset entry, and theme colors
  - [x] 1.1 Pin the `http` dependency and declare the academy asset folder
    - In `pubspec.yaml`, add `http: 1.1.0` (exact pin, no caret) under
      `dependencies:`, leaving the SDK constraint exactly `>=3.1.5 <4.0.0`
      unchanged and adding no other package
    - Add `- assets/images/academy/` under the existing `assets:` list (next to
      `assets/images/intro/`, `assets/audio/`, `assets/data/`)
    - Run `flutter pub get`
    - _Requirements: 14.1, 14.2, 14.4_

  - [x] 1.2 Add parchment/gold colors to the theme
    - In `lib/theme.dart`, add the parchment and golden-glow colors used by the
      Book_Overlay, scroll text, and book-fly trail (only if not already
      present); keep all colors/fonts centralized in the theme file
    - _Requirements: 7.2, 6.2_

- [x] 2. Create the Language model and list
  - [x] 2.1 Implement `lib/data/languages.dart`
    - Define the immutable `Language` value object with `code`, `englishName`,
      `nativeName`, `flag`
    - Define `const List<Language> kLanguages` with exactly ten entries in the
      fixed order: English, Українська (uk), Polski (pl), Deutsch (de), Español
      (es), Français (fr), Italiano (it), Português (pt), Български (bg), Srpski
      (sr), each with flag + native name; English (`en`) first as the default
    - The only Cyrillic allowed in the codebase is in the native names here
    - _Requirements: 10.3, 10.6, 14.5_

- [x] 3. Create the language state and inherited scope
  - [x] 3.1 Implement `lib/game/language_state.dart`
    - Add `LanguageState extends ChangeNotifier` mirroring `audio_state.dart`:
      current `Language` (default `kLanguages.first`), `code` getter,
      `lastSaveFailed` flag, `init()` that restores the persisted
      `display_language` code (English on missing/unreadable), and
      `setLanguage()` that updates in memory, notifies, then persists — keeping
      the language in memory and setting `lastSaveFailed = true` if the write
      fails
    - Add `LanguageScope extends InheritedNotifier<LanguageState>` with a static
      `of(context)`, mirroring `AudioStateScope`
    - _Requirements: 10.4, 10.5, 10.6, 10.7_

- [x] 4. Implement the TranslationService
  - [x] 4.1 Implement `lib/services/translation_service.dart`
    - Singleton (`TranslationService._()` + `static final instance`) with an
      in-memory `Map<String, Map<String, String>>` cache (never written to
      disk), an `_inFlight` de-dupe set, a `ValueNotifier<int> revision`, and an
      injectable `http.Client Function() clientFactory`
    - Sync `t(source, langCode)`: return source for `en`, return source for skip
      rules, return cached value if present, else schedule a de-duped background
      fetch and return English source immediately
    - Async `translate(source, langCode)`: resolve to cached/English/translated;
      never throw
    - `_fetchAndStore`: split into paragraphs, fetch every paragraph **in
      parallel** via `Future.wait` (one `_requestOne` per paragraph), treat any
      null paragraph as whole-translation failure (cache nothing, no revision
      bump), recombine preserving the exact paragraph breaks, apply all-caps
      soft-case + re-upper or first-letter-case matching, store in cache, bump
      `revision`
    - `_requestOne`: GET `https://clients5.google.com/translate_a/t` with
      `client=dict-chrome-ex&sl=en&tl=<lang>&q=<text>`, no API key, 6s timeout
    - Helpers: `_parseResponse` (parse `["t"]` and `[["t","en"]]` → first
      string, else null), `_shouldSkip` (digits-only, emoji/flag-only, already a
      stored translation, or exactly `Hex & Herb`), `_isAllCaps`, `_softCase`,
      `_matchFirstLetterCase`, `_splitParagraphs`/`_Paragraphs.rejoin`
    - Add `@visibleForTesting void resetForTesting()` clearing cache, in-flight,
      and `revision.value`
    - _Requirements: 11.1, 11.2, 11.3, 11.4, 11.5, 11.6, 11.7, 11.8, 11.9, 11.10, 11.11, 11.12, 11.13, 11.14_

  - [x] 4.2 Write the response-parsing unit test
    - In `test/translation_service_test.dart`, inject a mock `http.Client` via
      `clientFactory`: assert a body `["translation"]` and a body
      `[["translation","en"]]` both yield `"translation"`, and a malformed body
      yields English with nothing cached for that source/lang pair
    - _Requirements: 11.4, 11.5_

  - [x] 4.3 Write the English + offline/error fallback unit test
    - With language `'en'`, assert `t()`/`translate()` return the source
      unchanged and issue no HTTP request; with a mock client that throws/times
      out, assert `translate()` resolves to the English source and never throws
    - _Requirements: 11.12, 11.13_

  - [x] 4.4 Write the paragraph-break-preservation unit test
    - Using a fake echoing/translating client, assert a multi-paragraph input is
      split into the same number of paragraphs and recombined with the same
      breaks in the same order
    - _Requirements: 11.8_

- [x] 5. Create the drop-in translating Text widget
  - [x] 5.1 Implement `lib/widgets/tr_text.dart`
    - Define a `StatelessWidget` **named `Text`** (drop-in via `hide Text`) with
      positional `data` plus `key`, `style`, `textAlign`, `maxLines`,
      `overflow`; import the real widget prefixed (`import
      'package:flutter/widgets.dart' as w;`) and delegate to `w.Text`
    - Depend on `LanguageScope.of(context)` so it rebuilds on language change;
      for `en` render the source directly (no request); otherwise wrap in a
      `ValueListenableBuilder` on `TranslationService.instance.revision` and
      render `TranslationService.instance.t(data, code)` (English until the
      translation arrives, never throws)
    - _Requirements: 12.1, 12.2, 12.3, 12.4, 12.5, 12.6_

- [x] 6. Create the academy text data and loader
  - [x] 6.1 Create `assets/data/academy_texts.json` with the author's verbatim text
    - Copy the exact text from `design.md` word for word, same punctuation
      (em dash "—", apostrophes in "Hallowe'en"): the `scroll_text` array of
      **7** paragraphs, the `book_first_page` array of **1** paragraph, and the
      `page_unavailable` string
    - Each paragraph is a single line with **no internal line breaks**; preserve
      paragraph count and order exactly
    - Do NOT invent, shorten, or paraphrase any text; if any piece were missing
      use the literal `TODO: text from author` and ask the author — but the text
      is fully provided in `design.md`, so use it exactly
    - _Requirements: 5.2, 7.5_

  - [x] 6.2 Implement `lib/data/academy_texts.dart`
    - Singleton loader like `DialogueService`: `load()` reads
      `assets/data/academy_texts.json` via `rootBundle.loadString`, decodes, and
      falls back to empty lists on any error; expose `scrollText` and
      `bookFirstPage` (paragraphs joined with `"\n\n"`, empty string when
      unavailable), `pageUnavailable`, plus `scrollLoaded`/`bookFirstPageLoaded`
      flags and a `@visibleForTesting` reset
    - _Requirements: 5.1, 5.5, 5.6, 7.5, 7.6, 7.8_

- [x] 7. Create the academy-completed flag accessor
  - [x] 7.1 Implement `lib/data/academy_prefs.dart`
    - Add `AcademyPrefs` with `isCompleted()` (reads `academy_completed`;
      returns `false` on unset or any read failure) and `markCompleted()`
      (best-effort write of `true`)
    - _Requirements: 3.4, 8.1_

  - [x] 7.2 Write the academy-completed flag unit test
    - In `test/academy_prefs_test.dart`, use `SharedPreferences.setMockInitialValues`:
      assert `isCompleted()` is `false` when unset, `markCompleted()` sets it
      `true`, and a fresh read returns `true`
    - _Requirements: 3.4, 8.1_

- [x] 8. Checkpoint - foundations
  - Run `flutter analyze` and the unit tests so far; ensure all pass, ask the
    user if questions arise.

- [x] 9. Create the globe button and corner controls
  - [x] 9.1 Implement `lib/widgets/globe_button.dart` (GlobeButton + CornerControls)
    - `GlobeButton`: a 44×44 `IconButton` (`Icons.language`) matching
      `SoundToggleWidget`, opening a `Language_Picker` (modal) that lists
      `kLanguages` in order as `flag + nativeName`; selecting calls
      `LanguageScope.of(context).setLanguage(lang)` then closes; show a brief
      "not saved" hint when `lastSaveFailed`; no Russian text anywhere
    - `CornerControls`: a small `Row` placing `GlobeButton` within 16px of
      `SoundToggleWidget`, forwarding optional `iconSize`/`iconColor`
    - _Requirements: 10.1, 10.2, 10.3, 10.4, 10.7, 10.8_

- [x] 10. Create the book button
  - [x] 10.1 Implement `lib/widgets/book_button.dart`
    - Round button, bottom-right, min 44×44, positioned outside the central
      40%×40% safe square on all four layouts; pulse (scale 1.0↔≤1.15, period
      800–1500 ms) until first tapped, then hold at 1.0; tap opens `BookOverlay`
      (no-op if one is already open); use `book_closed.webp` with a brown "Book"
      placeholder fallback on load error
    - _Requirements: 6.4, 6.5, 6.6, 6.7, 9.1, 9.2, 9.3, 9.4, 9.5, 9.6_

- [x] 11. Create the book overlay
  - [x] 11.1 Implement `lib/widgets/book_overlay.dart`
    - Modal via `showGeneralDialog` (barrier blocks the screen beneath, ≤300 ms
      fade); parchment page drawn entirely in code (original pumpkin/candle
      shapes, no new art); ribbon tabs "Tonight" / "Artifacts" / "Recipes" (originally two; updated by `book-journal-artifacts`) with Tonight
      active on open showing `AcademyTexts.bookFirstPage` via the translating
      `Text`; empty Recipes tab raises no error; on load failure stay open and
      show the data-driven `page_unavailable` message (never a hard-coded
      string); 44×44 close ✕ dismissing within 300 ms
    - Expose `static bool isOpen` guard and `static Future<void> open(context)`;
      on the first close call `AcademyPrefs.markCompleted()` and notify the
      Academy screen so it can reveal Continue
    - _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.9, 7.10, 8.1, 9.6_

- [x] 12. Create the typewriter widget
  - [x] 12.1 Implement `lib/widgets/typewriter_text.dart`
    - `TypewriterText` revealing letter-by-letter at a fixed cps in range
      (~35 cps, within 10–60 and 20–60) using a `Ticker` like
      `FrameAnimationWidget`, with `onFinished`; expose a controller with
      `completeNow()` (reveal all at once) and `swapTo(newText)` (replace the
      whole displayed text when a translation arrives later)
    - _Requirements: 2.4, 4.3, 13.1, 13.4_

- [x] 13. Create the book-fly animation
  - [x] 13.1 Implement `lib/widgets/book_fly_animation.dart`
    - Code-only rise + fly via an `AnimationController` tweening `Offset` (scroll
      center → bottom-right), uniform scale, and opacity, with a golden trail of
      **≤20** glow dots each fading to zero within 600 ms drawn by a
      `CustomPainter` (no particle engine); report completion so the Academy
      screen shows the `BookButton` in the corner
    - _Requirements: 6.1, 6.2, 6.3, 6.4_

- [x] 14. Add the looping audio helper
  - [x] 14.1 Extend `lib/game/audio_service.dart` with `loop()`
    - Add a minimal `loop(assetPath, audioState)` that reuses the single
      `_player` slot (same guards and asset-prefix strip as `play()`) with
      `ReleaseMode.loop`, so starting any other sound stops this loop first;
      missing/failed audio is caught, logged, and the flow continues silently.
      Keep the existing single-player design so no two sounds ever overlap
    - _Requirements: 2.2, 2.3, 2.5, 2.6, 2.10, 4.4_

- [x] 15. Build the Academy screen
  - [x] 15.1 Implement `lib/screens/academy_screen.dart`
    - `StatefulWidget`: in `initState` post-frame, `AcademyTexts.load()`,
      `precacheImage` the backdrop + all 30 unroll frames + `book_closed.webp`
      behind a loading indicator, then read `AcademyPrefs.isCompleted()`
    - Returning visit (flag true): show `scroll_open_bg` + full `Scroll_Text`
      within 100 ms, `BookButton` already in the corner (no fly), no rustle,
      `Continue_Button` visible immediately
    - First visit: unroll `FrameAnimationWidget` (30 frames, fps ≈ 7.75,
      loop:false) with `scroll_unroll.mp3` (sound on and nothing else playing),
      stop rustle on complete, typewriter of `Scroll_Text` (10–60 cps) with
      `academy_chimes` loop, stop chimes within 100 ms on finish, then book rise
      (400–800 ms, glow) → `BookFlyAnimation` → idle `BookButton` pulsing;
      `Skip_Button` (top edge, ≥44×44) jumps to the full-text end state and a
      parchment tap completes typing, both stopping chimes/rustle first; further
      taps ignored once fully shown
    - Scene layout: `scroll_open_bg` square backdrop `BoxFit.cover`; parchment
      text rect per the four aspect-ratio layouts; wrap text in `ClipRect` +
      `SingleChildScrollView` so it scrolls within the parchment and no pixel
      draws on the surrounding scene; render the parchment with no text (no
      hard-coded fallback) when data is unavailable
    - Req 13: for `lang != en`, call `translate(scrollText, code)` and wait ≤2 s;
      type the translation if it arrives, else type English and swap the whole
      text when it later arrives (via `revision`); for `en` type immediately
    - `Continue_Button` appears only after the first overlay close on a first
      visit (or immediately on a returning visit); tapping it does
      `pushReplacementNamed(Routes.intro)`; also render `CornerControls` and the
      screen's own `BookButton`
    - _Requirements: 1.2, 1.4, 2.1, 2.4, 2.6, 2.7, 2.8, 2.9, 3.1, 3.2, 3.3, 3.5, 3.6, 4.1, 4.2, 4.3, 4.4, 4.5, 5.3, 5.4, 6.1, 6.8, 8.2, 8.3, 8.4, 13.1, 13.2, 13.3, 13.4, 13.5, 14.7, 14.8_

- [x] 16. Checkpoint - UI and screen
  - Run `flutter analyze`; ensure it is clean, ask the user if questions arise.

- [x] 17. Wire routing and app-level scopes in main.dart
  - [x] 17.1 Add the academy route and `LanguageScope`
    - In `lib/main.dart`, add `Routes.academy = '/academy'`, construct and
      `init()` a `LanguageState`, wrap the app in `LanguageScope` alongside the
      existing `AudioStateScope`, and register
      `Routes.academy: (_) => const AcademyScreen()` in the routes map
    - _Requirements: 1.1, 1.3, 10.5, 10.6_

  - [x] 17.2 Route Play to the Academy
    - In `lib/screens/title_screen.dart`, change the Play handler to navigate to
      `Routes.academy` instead of `Routes.intro` (keeping the existing
      `allowPlayback()` call)
    - _Requirements: 1.1, 1.3_

- [x] 18. Migrate existing screens to the translating Text + corner controls
  - [x] 18.1 Migrate the title and intro screens
    - In `lib/screens/title_screen.dart` and `lib/screens/intro_screen.dart`,
      add `import 'package:flutter/material.dart' hide Text;` and
      `import '../widgets/tr_text.dart';`; replace the bare `SoundToggleWidget`
      in the corner with `CornerControls` (preserving icon size/color overrides)
    - _Requirements: 10.1, 12.7_

  - [x] 18.2 Migrate the crossroads screen and add the persistent book button
    - In `lib/screens/crossroads_screen.dart`, add the `hide Text` + `tr_text`
      imports, swap the corner toggle for `CornerControls`, and add the shared
      `BookButton` bottom-right in the screen's `Stack`
    - _Requirements: 9.1, 9.2, 10.1, 12.7_

  - [x] 18.3 Migrate the wizard and yaga placeholder screens
    - In `lib/screens/wizard_placeholder_screen.dart` and
      `lib/screens/yaga_placeholder_screen.dart`, add the `hide Text` + `tr_text`
      imports, wrap each body in a `Stack`, add `CornerControls` and a
      `BookButton` as positioned corner elements
    - _Requirements: 9.1, 9.2, 10.1, 12.7_

- [x] 19. Final checkpoint - analyze and test
  - [x] 19.1 Run `flutter analyze` and the unit tests and fix any issues
    - Ensure `flutter analyze` reports zero errors and zero warnings and the
      four unit tests pass; confirm no Cyrillic leaked into code/comments/asset
      names (picker native names and runtime translations excepted) and no new
      packages were added beyond `http`
    - _Requirements: 14.3, 14.5, 14.6_

## Notes

- Tasks marked with `*` are optional unit tests and can be skipped for a faster
  MVP; all four are the only tests defined by the design (no widget/golden/
  property tests, no new dev packages).
- Each task references the specific requirement clauses it implements for
  traceability.
- Checkpoints ensure incremental validation after the foundations, after the UI
  and screen, and at the end.
- All player-facing text is copied verbatim from `design.md`; none is invented,
  shortened, or paraphrased.
- The translation cache is in memory only; no API keys/secrets and no built-in
  translation files are added.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "1.2", "2.1", "7.1"] },
    { "id": 1, "tasks": ["3.1", "4.1", "6.1", "6.2", "7.2", "14.1"] },
    { "id": 2, "tasks": ["4.2", "4.3", "4.4", "5.1", "9.1", "12.1", "13.1"] },
    { "id": 3, "tasks": ["10.1", "11.1"] },
    { "id": 4, "tasks": ["15.1"] },
    { "id": 5, "tasks": ["17.1", "17.2"] },
    { "id": 6, "tasks": ["18.1", "18.2", "18.3"] },
    { "id": 7, "tasks": ["19.1"] }
  ]
}
```
