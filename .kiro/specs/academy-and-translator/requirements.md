# Requirements Document

## Introduction

The **academy-and-translator** feature adds two new screens between the existing Title_Screen and the existing Intro_Sequence of *Hex & Herb — The Spellbound Kitchen*, plus a global on-the-fly translator available on every screen.

The new flow is: Title_Screen → Play → **Academy_Screen** → Continue → existing Intro_Sequence.

On the Academy_Screen a magic scroll unrolls (first visit only) and types out a welcome message, then the player's book rises from the scroll and flies into the bottom-right corner to become a persistent Book_Button that is present on every screen from then on. A Globe_Button in a screen corner lets the player choose a display language; all visible text is then translated on the fly over the internet and kept in memory only. English is the source text and the fallback whenever translation is unavailable.

All assets and sounds named in this document already exist in the repository. This feature SHALL NOT create new art or audio assets. All animations use frame swaps, opacity fades, and simple uniform transforms so the feature runs smoothly in Chrome on a 2014 Intel laptop (1280 × 800) and scales to a phone in portrait orientation.

## Glossary

- **App**: The Flutter web application *Hex & Herb — The Spellbound Kitchen*.
- **Title_Screen**: The existing first screen with the cover image and the Play button (part of the game-start feature).
- **Intro_Sequence**: The existing animated crossroads intro that plays after the Academy flow completes (part of the game-start feature).
- **Academy_Screen**: The new screen shown after the player taps Play and before the Intro_Sequence; it presents the unrolling scroll and the welcome text.
- **Scroll_Unroll_Animation**: A Frame_Animation of 30 frames (`assets/images/academy/scroll_unroll_01.webp` … `scroll_unroll_30.webp`) that shows a scroll unrolling and growing over 3.9 seconds at approximately 7.75 frames per second.
- **Scroll_Open_Background**: The final still image of the open blank scroll (`assets/images/academy/scroll_open_bg.webp`), a square backdrop rendered with the scene-layout cover rules, with the scroll as the heart of the scene.
- **Scroll_Text**: The fixed English welcome message displayed on the parchment, loaded from a data file.
- **Book_Image**: The player's closed book image (`assets/images/academy/book_closed.webp`), a transparent-background sprite.
- **Book_Button**: The round, persistent button in the bottom-right corner that the Book_Image becomes after its fly-to-corner animation; tapping it opens the Book_Overlay.
- **Book_Fly_Animation**: The code-driven animation in which the Book_Image rises from the scroll, glows, and flies to the bottom-right corner leaving a short golden trail of a few fading glow dots.
- **Book_Overlay**: A modal overlay showing the player's book as a parchment page in Halloween style, with three ribbon tabs (Tonight, Artifacts and Recipes; updated by `book-journal-artifacts`) and a close control.
- **Book_First_Page**: The fixed English text shown on the first page of the Tonight tab, loaded from a data file.
- **Continue_Button**: The button shown under the scroll after the Book_Overlay is first closed; tapping it navigates to the Intro_Sequence.
- **Academy_Completed_Flag**: A single boolean stored in shared_preferences, set to true only after the player closes the Book_Overlay for the first time. While it is false, the Academy_Screen plays the full first-visit flow; while it is true, the Academy_Screen shows the returning-visit state.
- **Globe_Button**: The persistent button in a screen corner (next to the Sound_Toggle) that opens the Language_Picker.
- **Language_Picker**: The list of selectable display languages shown when the Globe_Button is tapped.
- **Display_Language**: The currently selected language used to translate all visible text; defaults to English.
- **Translation_Service**: The in-memory service that translates English source text to the Display_Language on the fly over the internet (`lib/services/translation_service.dart`).
- **Translation_Cache**: The in-memory `Map` of English source text to translated text held by the Translation_Service; never written to disk.
- **Revision_Notifier**: A `ValueNotifier<int>` owned by the Translation_Service whose value increases when a new translation arrives, prompting dependent widgets to rebuild.
- **TrText**: A drop-in replacement for the Flutter `Text` widget that renders English source text, requests its translation from the Translation_Service, and rebuilds itself when the translation arrives (`lib/widgets/tr_text.dart`).
- **Sound_Toggle**: The existing button that switches audio on or off and persists the choice locally.
- **Frame_Animation**: The existing widget that cycles through a numbered list of image assets to simulate motion.
- **Skip_Button**: A button shown during the Scroll_Unroll_Animation that jumps straight to the open-scroll end state.
- **Placeholder**: A solid-color shape with a text label used in place of a missing art asset or sound file.
- **Academy_Data**: JSON content (under `assets/data/`) that supplies the Scroll_Text and the Book_First_Page text.

---

## Requirements

### Requirement 1: Academy Flow Position

**User Story:** As a player, I want the Academy to appear right after I tap Play and before the intro, so that I understand my quest before the cinematic begins.

#### Acceptance Criteria

1. WHEN the player taps the Play button on the Title_Screen, THE App SHALL navigate to the Academy_Screen.
2. WHEN the player taps the Continue_Button on the Academy_Screen, THE App SHALL navigate to the Intro_Sequence.
3. THE App SHALL place the Academy_Screen as the single screen between the Title_Screen and the Intro_Sequence in the navigation flow, such that the Academy_Screen is always reached before the Intro_Sequence and never skipped.
4. WHILE the Academy_Screen is displayed, THE App SHALL render the Continue_Button as the only control that advances to the Intro_Sequence.

---

### Requirement 2: First-Visit Scroll Animation

**User Story:** As a first-time player, I want the scroll to unroll with sound and then type out its message, so that the Academy feels alive and magical.

#### Acceptance Criteria

1. WHEN the Academy_Screen is shown and the Academy_Completed_Flag is false or absent, THE Academy_Screen SHALL play the Scroll_Unroll_Animation as a Frame_Animation of 30 frames over 3.9 seconds (±0.2 seconds) at approximately 7.75 frames per second.
2. WHILE the Scroll_Unroll_Animation is playing AND the sound setting is on AND no other voice or music sound is currently playing, THE App SHALL play the scroll-rustle sound (assets/audio/scroll_unroll.mp3) exactly once for the duration of the Scroll_Unroll_Animation.
3. WHEN the Scroll_Unroll_Animation completes, THE App SHALL stop the scroll-rustle sound before starting any subsequent sound.
4. WHEN the Scroll_Unroll_Animation completes, THE Academy_Screen SHALL display the Scroll_Open_Background and type the Scroll_Text onto the parchment one character at a time at a fixed rate between 10 and 60 characters per second.
5. WHILE the Scroll_Text is typing AND the sound setting is on AND no other voice or music sound is currently playing, THE App SHALL play the academy-chimes sound (assets/audio/academy_chimes.mp3) as a seamless gapless loop beneath the typing.
6. WHEN the Scroll_Text finishes typing, THE App SHALL stop the academy-chimes loop within 100 milliseconds.
7. WHEN the first-visit Academy flow reaches the fully typed Scroll_Text, THE App SHALL NOT yet persist the Academy_Completed_Flag; the flag is persisted only after the Book_Overlay is closed for the first time (see Requirement 8).
8. THE Academy_Screen SHALL use only Frame_Animation frame swaps, opacity fades, and uniform transforms; THE Academy_Screen SHALL NOT use video playback, fragment shaders, or particle systems with more than 20 simultaneous items.
9. IF any Scroll_Unroll_Animation frame asset fails to load, THEN THE Academy_Screen SHALL display a Placeholder (parchment-colored rectangle labeled "Scroll") in place of that frame, continue the flow to completion, and log the missing frame asset path to the Flutter debug console.
10. IF the scroll-rustle or academy-chimes audio file fails to load, THEN THE App SHALL continue the Academy flow to completion without that sound and log the missing audio asset path to the Flutter debug console.

---

### Requirement 3: Returning-Visit Scroll Display

**User Story:** As a returning player, I want the Academy to appear instantly without the animation, so that I am not forced to watch the unroll again.

#### Acceptance Criteria

1. WHEN the Academy_Screen is shown AND the Academy_Completed_Flag is true, THE Academy_Screen SHALL display the Scroll_Open_Background with the full Scroll_Text visible in its final position within 100 milliseconds, without playing the Scroll_Unroll_Animation.
2. WHEN the Academy_Screen is shown AND the Academy_Completed_Flag is true, THE Academy_Screen SHALL display the Book_Button already positioned in the bottom-right corner without playing the Book_Fly_Animation.
3. WHEN the Academy_Screen is shown AND the Academy_Completed_Flag is true, THE App SHALL NOT play the scroll-rustle sound.
4. IF the Academy_Completed_Flag cannot be read from shared_preferences, THEN THE Academy_Screen SHALL treat the visit as a first visit and play the Scroll_Unroll_Animation, Book_Fly_Animation, and scroll-rustle sound.
5. WHEN the Academy_Screen is shown AND the Academy_Completed_Flag is true, THE Academy_Screen SHALL display the Continue_Button without requiring the Book_Overlay to be opened first.
6. WHEN the Academy_Screen is shown on a returning visit AND the sound toggle is off, THE App SHALL suppress the scroll-rustle sound in accordance with the sound toggle state.

---

### Requirement 4: Skipping and Fast-Forwarding the Scroll

**User Story:** As a player, I want to skip the unroll or reveal the full text with a tap, so that I can read at my own pace.

#### Acceptance Criteria

1. WHILE the Scroll_Unroll_Animation is playing, THE Academy_Screen SHALL display a Skip_Button anchored to the top edge of the viewport with a tap target of at least 44x44 logical pixels.
2. WHEN the player taps the Skip_Button, THE Academy_Screen SHALL jump to the open-scroll end state showing the full Scroll_Text at once within 100 milliseconds.
3. WHEN the player taps the parchment while the Scroll_Text is typing, THE Academy_Screen SHALL display the entire Scroll_Text at once and halt the typing animation within 100 milliseconds.
4. WHEN the Scroll_Text transitions to the fully shown state by a Skip_Button tap or a parchment tap, THE App SHALL stop the academy-chimes loop and the scroll-rustle sound before starting any subsequent sound, so that no two sounds play simultaneously.
5. IF the Scroll_Text is already shown in full, THEN THE Academy_Screen SHALL ignore further Skip_Button taps and parchment taps for text reveal and retain the fully shown Scroll_Text.

---

### Requirement 5: Scroll Text Content and Fit

**User Story:** As a player, I want the welcome message to stay neatly inside the parchment on any screen, so that I can always read it without text spilling over the scene.

#### Acceptance Criteria

1. WHEN the Academy_Screen is displayed, THE Academy_Screen SHALL load the Scroll_Text from Academy_Data in assets/data rather than from hard-coded strings in widget or screen files.
2. THE Scroll_Text content SHALL be the fixed English welcome message with all authored paragraph breaks preserved exactly, including their count and order.
3. WHEN the Academy_Screen renders the Scroll_Text on any of the four layouts (phonePortrait, tabletPortrait, landscape, phoneLandscape), THE Academy_Screen SHALL draw every rendered text pixel within the bounds of the parchment area of the Scroll_Open_Background and SHALL NOT draw any text pixel on the surrounding scene outside the parchment area.
4. IF the rendered Scroll_Text height exceeds the visible height of the parchment area, THEN THE Academy_Screen SHALL make the Scroll_Text scrollable within the parchment area, SHALL clip all text to the parchment bounds so that no text pixel overflows onto the surrounding scene, and SHALL allow the player to scroll from the first line to the last line of the Scroll_Text.
5. IF the Academy_Data source for the Scroll_Text is unavailable or cannot be parsed, THEN THE Academy_Screen SHALL display the parchment with no Scroll_Text content and SHALL NOT render any hard-coded fallback welcome message on the scene.
6. THE App SHALL NOT contain the Scroll_Text as a hard-coded user-visible string inside widget or screen files.

---

### Requirement 6: Book Fly-to-Corner Animation

**User Story:** As a first-time player, I want my book to rise from the scroll and fly into the corner, so that I see where my book lives and that it is mine.

#### Acceptance Criteria

1. WHEN the Scroll_Text finishes typing on the first visit, THE Academy_Screen SHALL display the Book_Image rising from the scroll with a glow over a duration of 400 to 800 milliseconds.
2. WHEN the rise completes, THE Academy_Screen SHALL play the Book_Fly_Animation moving the Book_Image to the bottom-right corner over a duration of 400 to 800 milliseconds while leaving a golden trail of no more than 20 glow dots that each fade to zero opacity within 600 milliseconds of appearing.
3. THE Book_Fly_Animation SHALL be produced in code using uniform scale, translation, and opacity changes only, and SHALL NOT use a particle system with more than 20 simultaneous items.
4. WHEN the Book_Fly_Animation completes, THE Academy_Screen SHALL display the Book_Button as a round button positioned in the bottom-right corner with a tap target of at least 44 by 44 logical pixels.
5. WHILE the Book_Button has not yet been tapped for the first time, THE Book_Button SHALL play a repeating pulse animation that scales uniformly between 1.0 and a maximum of 1.15 with a cycle period of 800 to 1500 milliseconds.
6. WHEN the player taps the Book_Button for the first time, THE Book_Button SHALL stop the pulse animation and remain at scale 1.0.
7. IF the Book_Image asset fails to load, THEN THE Academy_Screen SHALL display a brown rounded placeholder shape labeled "Book" at the same anchor and size as the Book_Image and continue the animation flow using the placeholder in place of the Book_Image.
8. IF the Academy_Completed_Flag is true, THEN THE Academy_Screen SHALL skip the rise and Book_Fly_Animation and display the Book_Button directly in the bottom-right corner.

---

### Requirement 7: Book Overlay Shell

**User Story:** As a player, I want to open my book and see its first page, so that I understand what the book will hold during the night.

#### Acceptance Criteria

1. WHEN the player taps the Book_Button, THE App SHALL open the Book_Overlay as a modal layer above the current screen within 300 milliseconds, blocking interaction with the screen beneath it.
2. THE Book_Overlay SHALL present the book as a parchment page in Halloween style using only shapes drawn in code (for example pumpkins and candles), without loading or requiring any new art asset.
3. THE Book_Overlay SHALL display exactly three ribbon tabs labeled "Tonight", "Artifacts" and "Recipes" (updated by `book-journal-artifacts`; originally two tabs, the third was added by `satchel-and-candle` as "Satchel").
4. WHEN the Book_Overlay is first opened, THE Book_Overlay SHALL show the Tonight tab as the active tab with the Book_First_Page text.
5. THE Book_Overlay SHALL load the Book_First_Page text from Academy_Data with its paragraph breaks preserved exactly as authored.
6. IF the Book_First_Page text cannot be loaded from Academy_Data, THEN THE Book_Overlay SHALL remain open and display an in-page message indicating the page is unavailable, without crashing or closing.
7. WHILE the Tonight tab contains no journal entries other than the Book_First_Page AND the Recipes tab contains no entries, THE Book_Overlay SHALL render those tabs as empty without raising any error.
8. THE App SHALL NOT contain the Book_First_Page text as a hard-coded user-visible string inside any widget or screen file.
9. THE Book_Overlay SHALL display a close control with a tap target of at least 44 by 44 logical pixels.
10. WHEN the player taps the close control, THE App SHALL dismiss the Book_Overlay within 300 milliseconds and return to the Academy_Screen.

---

### Requirement 8: Continue to the Intro

**User Story:** As a player, I want a Continue button to appear after I have met my book, so that I can move on to the intro when I am ready.

#### Acceptance Criteria

1. WHEN the player closes the Book_Overlay for the first time, THE App SHALL persist the Academy_Completed_Flag as true in shared_preferences AND THE Academy_Screen SHALL display the Continue_Button positioned directly below the scroll with a minimum tap target of 44x44 logical pixels.
2. WHEN the player taps the Continue_Button, THE App SHALL navigate to the Intro_Sequence and remove the Academy_Screen from the active view.
3. WHILE the Book_Overlay has not yet been opened and closed at least once on the first visit, THE Academy_Screen SHALL NOT display the Continue_Button and SHALL keep the Continue_Button non-interactive.
4. WHEN the Academy_Screen is shown AND the Academy_Completed_Flag is true, THE Academy_Screen SHALL display the Continue_Button without requiring the Book_Overlay to be opened first.

---

### Requirement 9: Persistent Book Button

**User Story:** As a player, I want my book to stay in the corner on every screen, so that I can open it at any point in the game.

#### Acceptance Criteria

1. THE App SHALL render the Book_Button from a single shared widget so that every screen uses the same Book_Button implementation.
2. WHEN any screen displayed after the Book_Button's first appearance is shown, THE App SHALL display the Book_Button anchored in the bottom-right corner within the device safe area.
3. THE App SHALL render the Book_Button at a fixed tap-target size of at least 44 by 44 logical pixels that does not scale with the scene across all four layouts (phonePortrait ratio < 0.65, tabletPortrait 0.65 to < 1.0, landscape 1.0 to < 1.9, phoneLandscape ratio >= 1.9).
4. THE App SHALL position the Book_Button outside the central safe square (approximately the central 40% by 40% region of the backdrop) so that it does not overlap the interactive heart of the scene on any of the four layouts.
5. WHEN the player taps the Book_Button on any screen, THE App SHALL open the Book_Overlay rendered above that screen's content within 200 milliseconds.
6. IF the Book_Overlay is already open when the Book_Button is tapped, THEN THE App SHALL keep the current Book_Overlay open and take no further action, preserving the overlay's current state.

---

### Requirement 10: Globe Language Picker

**User Story:** As a player, I want to pick my language from a globe button on any screen, so that I can read the game in my own language.

#### Acceptance Criteria

1. THE App SHALL render the Globe_Button from a single shared widget positioned within 16 pixels of the Sound_Toggle in a screen corner on every screen, with a minimum tap target of 44 by 44 pixels.
2. WHEN the player taps the Globe_Button, THE App SHALL open the Language_Picker within 300 milliseconds.
3. THE Language_Picker SHALL list exactly ten options in this order, each with its flag and name: English, Ukrainian, Polski, Deutsch, Español, Français, Italiano, Português, Bulgarian, and Srpski (each in its own native name).
4. WHEN the player selects a language from the Language_Picker, THE App SHALL set the Display_Language to the selected language, persist the selection in shared_preferences, and close the Language_Picker.
5. WHEN the App starts, THE App SHALL restore the previously persisted Display_Language.
6. IF no persisted Display_Language exists when the App starts, THEN THE App SHALL default the Display_Language to English.
7. IF persisting the selected Display_Language to shared_preferences fails, THEN THE App SHALL retain the selected Display_Language in memory for the current session and present an indication that the selection was not saved.
8. THE Globe_Button and Language_Picker SHALL NOT contain any text in Russian.

---

### Requirement 11: Translation Service Behaviour

**User Story:** As a player, I want text translated on the fly and never stored, so that the game works in many languages without any saved data or secrets.

#### Acceptance Criteria

1. WHEN the Translation_Service receives a lookup for English source text AND a translation for the current Display_Language is present in the Translation_Cache, THE Translation_Service SHALL return the cached translation synchronously without requesting a new translation.
2. WHEN the Translation_Service receives a lookup for English source text AND no cached translation exists for the current Display_Language, THE Translation_Service SHALL return the English source text and SHALL request the translation in the background exactly once per unique source-text-and-language pair while the request is pending.
3. WHEN the Translation_Service is asked to translate text, THE Translation_Service SHALL return a Future that resolves to the translated text for the current Display_Language, and SHALL resolve to the English source text if translation is not possible.
4. WHEN the Translation_Service requests a translation, THE Translation_Service SHALL call the endpoint https://clients5.google.com/translate_a/t?client=dict-chrome-ex&sl=en&tl=<lang>&q=<text> with no API key, SHALL parse a response of the form ["translation"] or [["translation","en"]], and SHALL extract the first string element as the translated text.
5. IF a translation request returns a response that does not match the form ["translation"] or [["translation","en"]], THEN THE Translation_Service SHALL return the English source text and SHALL NOT store any value in the Translation_Cache for that source-text-and-language pair.
6. WHEN a requested translation arrives successfully, THE Translation_Service SHALL store it in the Translation_Cache held only in an in-memory map and SHALL NOT write any translation to disk, local storage, or any persistent cache.
7. WHEN a requested translation arrives successfully, THE Translation_Service SHALL increase the value of the Revision_Notifier by 1 so that dependent widgets rebuild.
8. WHEN the Translation_Service is asked to translate a multi-paragraph text (the Scroll_Text or the Book_First_Page), THE Translation_Service SHALL split the text on paragraph breaks, request one translation per paragraph, and recombine the translated paragraphs with the original paragraph breaks preserved exactly.
9. WHERE the text to translate consists only of digits, only of emoji, is a flag symbol, is already a stored translation, or is the exact product name "Hex & Herb", THE Translation_Service SHALL return that text unchanged within the same lookup and SHALL NOT request a translation.
10. WHERE the text to translate is an all-capitals label (every cased letter is uppercase), THE Translation_Service SHALL request the translation of the soft-case form of the text and SHALL convert the resolved result to all capitals before returning it.
11. WHEN the Translation_Service returns translated text that is not all-capitals, THE Translation_Service SHALL set the capitalization of the first cased letter of the result to match the capitalization of the first cased letter of the English source text.
12. IF a translation request fails, times out, or no internet connection is available, THEN THE Translation_Service SHALL return the English source text and SHALL NOT propagate an error or exception to the calling widget.
13. WHILE the Display_Language is English, THE Translation_Service SHALL return all source text unchanged and SHALL NOT issue any translation request.
14. THE App SHALL NOT include any API key, token, or secret for the Translation_Service in source code or assets, and SHALL NOT include any built-in translation files, so that the source text is English and all other languages are produced on the fly.

---

### Requirement 12: TrText Widget

**User Story:** As a developer, I want a drop-in Text replacement that translates itself, so that every visible string follows the chosen language without extra wiring.

#### Acceptance Criteria

1. THE App SHALL provide a TrText widget that accepts an English source string of up to 2000 characters and renders it in place of the Flutter `Text` widget.
2. WHEN a TrText widget is built, THE TrText widget SHALL request the translation of its source text for the current Display_Language from the Translation_Service.
3. WHEN the Revision_Notifier value increases, THE TrText widget SHALL rebuild and display the latest available translation of its source text for the current Display_Language.
4. WHILE no translation for its source text is available for the current Display_Language, THE TrText widget SHALL display the unmodified English source text.
5. IF the current Display_Language is English, THEN THE TrText widget SHALL display the unmodified English source text without requesting a translation.
6. IF the Translation_Service request for a TrText source text fails or returns no result, THEN THE TrText widget SHALL continue to display the unmodified English source text and SHALL retain the English source text unchanged.
7. THE App SHALL use the TrText widget for every visible text string on all existing screens, for the Scroll_Text, and for the Book_First_Page.

---

### Requirement 13: Typewriter Uses Translated Text

**User Story:** As a player reading in my language, I want the scroll to type out the translated message, so that the Academy reads correctly in my chosen language.

#### Acceptance Criteria

1. WHILE the Display_Language is not English AND the translated Scroll_Text is available, THE Academy_Screen SHALL type out the translated Scroll_Text letter by letter at a fixed rate between 20 and 60 characters per second.
2. WHEN the typewriter begins AND the translated Scroll_Text is not yet available, THE Academy_Screen SHALL wait for the translation for up to 2 seconds before starting to type any text.
3. IF the translated Scroll_Text arrives within the 2-second wait window, THEN THE Academy_Screen SHALL begin typing out the translated Scroll_Text letter by letter.
4. IF the translated Scroll_Text does not arrive within 2 seconds AND typing has started in English, THEN THE Academy_Screen SHALL finish typing the English Scroll_Text and, when the translation later arrives, SHALL replace the whole displayed text with the translated Scroll_Text.
5. WHILE the Display_Language is English, THE Academy_Screen SHALL type out the English Scroll_Text immediately without waiting for any translation.

---

### Requirement 14: Dependencies and Constraints

**User Story:** As the project owner, I want the feature to respect the fixed toolchain and asset budget, so that the game keeps building and running on the target laptop.

#### Acceptance Criteria

1. THE App SHALL add the `http` package at a version compatible with Dart 3.1 and the SDK constraint `>=3.1.5 <4.0.0`, declared with an exact pinned version, for use by the Translation_Service only.
2. THE App SHALL retain the SDK constraint exactly as `>=3.1.5 <4.0.0` without modification.
3. THE App SHALL NOT use any Dart language feature introduced after Dart version 3.1.
4. THE App SHALL NOT add any package beyond the currently approved set (`google_fonts`, `shared_preferences`, `audioplayers`, `http`) without the project owner's approval.
5. THE Academy_Screen and Translation_Service source files, image assets, JSON data files, asset file names, code comments, and Git commit messages SHALL contain English-language text only in these locations and SHALL NOT contain any Cyrillic characters, except that the Language_Picker's visible language names (for example the native names of Ukrainian, Bulgarian and Serbian) and translations produced at runtime by the Translation_Service are explicitly permitted.
6. WHEN a `flutter analyze` run completes on the feature code, THE project SHALL report zero errors and zero warnings.
7. WHILE the Academy_Screen image assets are loading, THE App SHALL display a loading indicator.
8. WHEN all Academy_Screen image assets have finished preloading, THE App SHALL remove the loading indicator and render the Academy_Screen.
