# Implementation Plan: Recipe and Path Choice

## Overview

Dart 3.1 / Flutter web, no new packages. Order: Scene 6 (recipe and book), path choice with the author's clips, text-key fix, tests, ambient life, build-log entry, final check.

Rules for EVERY task below:
- Do NOT commit and do NOT push. The author reviews and commits herself.
- Do not touch `.kiro/specs/recipe-and-path-choice/.config.kiro`.
- Player-facing text is copied word for word from `requirements.md` into data files, never written into widgets. No Russian text anywhere. No new assets or packages; a missing image gets a labelled placeholder.
- Positions, sizes, fps, routes and light points live only in `assets/data/scenes/crossroads.json`.

## Tasks

- [x] 1. Scene 6: the recipe is written into the player's book
  - [x] 1.1 Add the data files for Scene 6
    - `assets/data/crossroads_story.json`: add dialogue keys `keeper_elixir_intro`, `keeper_book_remembers`, `dragon_magician_part`, `vodyanoy_hurry`, `player_where_first` (speakers `keeper_road`, `keeper_road`, `dragon_road`, `vodyanoy`, `player`), text word for word from requirements 1.1, 1.8, 1.9, 1.13, 1.14; add `pauses_ms` entries `after_focus` (400) and `after_fly` (500)
    - `assets/data/dialogue.json`: add `"player_where_first": "apprentice_hm"` under `lineSounds` (keep the existing keys)
    - Create `assets/data/recipes.json` with `vodyanoy_elixir` exactly as in the design (title, separator, two groups, nine ingredients, empty `card`)
    - `assets/data/journal.json`: add `yaga_base` ("Find the herbal base at Baba Yaga's") and `magician_essence` ("Find the essence at the Magician's"), both with `points: []`
    - Do NOT commit or push.
    - _Requirements: 1.1, 1.8, 1.9, 1.13, 1.14, 1.16, 2.1, 2.2, 2.3, 3.1_

  - [x] 1.2 Create `lib/data/recipe_data.dart`
    - `RecipeIngredient`, `RecipeGroup`, `RecipeDef` (with `fromJson`, `toJson`, `allIngredients`, value equality), `RecipeLine`, pure `recipeLines(def)`
    - `RecipeData` singleton loader: `load()` reads `recipes.json` once, never throws (logs and stays empty), `recipe(id)`
    - Do NOT commit or push.
    - _Requirements: 1.6, 1.7, 2.2, 2.3, 2.4_

  - [x] 1.3 Create `lib/game/recipe_store.dart` and update progress reset
    - `RecipeStore` (ChangeNotifier): `isKnown`, `isTicked`, `tickedOf`, `markKnown` (idempotent, keeps ticks), `setTicked`, `load`, `forTesting`, `prefsKey = 'recipe_progress'`; best-effort save and restore through `shared_preferences`
    - `lib/game/progress_reset.dart`: also remove `RecipeStore.prefsKey`
    - Do NOT commit or push.
    - _Requirements: 2.5, 2.8, 2.9, 4.2, 4.3_

  - [x] 1.4 Extract the book painter into `lib/widgets/book_painter.dart`
    - Move `_OpenBookPainter` and `_BookGeometry` out of `book_overlay.dart`, make them public (`OpenBookPainter`, `BookGeometry`), add optional `spine` parameter to `BookGeometry.of` (default = current value)
    - `book_overlay.dart` imports the new file; the overlay must look exactly the same
    - Do NOT commit or push.
    - _Requirements: 1.4_

  - [x] 1.5 Create `RecipeCheckbox` and `RecipePage`
    - `lib/widgets/recipe_checkbox.dart`: small empty/ticked box drawn like the journal ring and check mark
    - `lib/widgets/recipe_page.dart`: opens from the closed book (`book_closed.webp`, labelled placeholder if missing) into the painted spread (`OpenBookPainter`, spine 0.5), writes `recipeLines` one after another with `TypewriterText`, group items as `[checkbox][name]` with the separator, checkboxes read saved state from the store, calls `onWritten` once. No string literals in the widget.
    - Do NOT commit or push.
    - _Requirements: 1.3, 1.4, 1.6, 1.7, 2.4, 4.3_

  - [x] 1.6 Show the recipe on the Tonight page and open it from anywhere
    - `lib/widgets/recipe_section.dart`: title, group headings and ingredient list with checkboxes (tapping toggles via `RecipeStore.setTicked`)
    - `JournalPage`: show `RecipeSection` below the entries only while `vodyanoy_elixir` is known; listen to `JournalState` and `RecipeStore`
    - `BookOverlay.open`: also load `RecipeStore` and `RecipeData`; add `isOpenNotifier` (`ValueNotifier<bool>`) updated on open and close
    - Do NOT commit or push.
    - _Requirements: 2.5, 2.6, 2.7, 2.8, 2.10, 3.5, 8.9_

  - [x] 1.7 Camera focus and the Scene 6 story flow in `CrossroadsScreen`
    - Add `_focus` controller (1800 ms, easeInOut, scale `1 + 0.9 * t`, alignment `(0, 0.15)`); wrap backdrop, Code_Overlays and `GuestStage` in one camera transform; add `_viewPoint` and `_waitAnchor`; run `_faceAnchor` through `_viewPoint`
    - Append Scene 6 to `_runStory()`: keeper intro, glide in, `after_focus`, `RecipePage` plus `BookOpenSparkles`, `RecipeStore.markKnown` after writing, keeper and dragon bubbles beside the page (recipe rect passed through `avoid`), smoke ring from `snouts.dragon` when the dragon bubble starts (small `SmokeRing` painter, ignores pointers), close page, `BookFlyAnimation` to the Book button (GlobalKey, fallback to top-right), `after_fly`, glide back
    - Scene 6 plays in full on every replay; complete pending completers in `dispose`
    - `_storyActive = false` moves to the end of Scene 6; taps on signs and centre sign stay ignored until then
    - Do NOT commit or push.
    - _Requirements: 1.1, 1.2, 1.3, 1.5, 1.8, 1.9, 1.10, 1.11, 1.12, 1.15, 1.16, 1.17, 2.5, 4.1, 4.2, 6.6_

  - [x] 1.8 Journal tasks, Vodyanoy hurry and the Apprentice line
    - After the camera returns: `JournalState.instance.open('yaga_base', announce: true)` then `open('magician_essence', announce: true)`
    - Then `vodyanoy_hurry` (Vodyanoy bubble at his waiting place), then `player_where_first` (voice `apprentice_hm` through `lineSounds`), then unlock the choice and show no further hint
    - Do NOT commit or push.
    - _Requirements: 1.13, 1.14, 3.2, 3.3, 3.4, 5.1_

- [x] 2. Checkpoint - Scene 6 works
  - Ensure all tests pass, ask the user if questions arise. Do NOT commit or push.

- [x] 3. Path choice with the author's clips
  - [x] 3.1 Scene data: paths, light points, pumpkins, snouts
    - `lib/data/scene_data.dart`: add `PathDef`, `PumpkinDef`, `expandFramePattern`; `SceneDef` gets `paths`, `pumpkins`, `snouts`; `SceneItem` gets `labelEn`
    - `assets/data/scenes/crossroads.json`: `paths.path_yaga` / `path_wizard` use `assets/images/crossroads/path_*_{01..30}.webp`, fps 6, routes `/yaga` and `/wizard`, `light` points (estimates the author can tune); `label_en` on both signs ("To the Wizard", "To Baba Yaga"); `pumpkins` for all four layouts (stump pumpkins and big bottom ones); `snouts.dragon` about `[0.47, 0.43]`; `path_wrong` unchanged
    - Do NOT commit or push.
    - _Requirements: 5.16, 6.1, 6.2, 6.3, 6.4, 7.4, 8.2_

  - [x] 3.2 Create `lib/game/path_choice.dart`
    - Pure Dart `PathPhase`, `PathTapResult`, `PathChoice` with `unlock`, `tap`, `lightReachedForest`, `clipFinished`, `routeOpened`, counters; rules exactly as in the design (locked ignores everything, centre sign ends in `done`, repeated completions are no-ops)
    - Do NOT commit or push.
    - _Requirements: 1.17, 5.12, 5.13, 6.5, 6.6_

  - [x] 3.3 Clip and light widgets
    - `decodableFrames(context, frames, {probe})` in a new `lib/widgets/path_clip_player.dart`; `PathClipPlayer` (300 ms crossfade in and out, ticker at `fps`, `BoxFit.cover`, skips undecodable frames)
    - `lib/widgets/light_path_painter.dart`: glowing head and fading tail along fractional points mapped with `CoverMapper`, about 1.2 s, no particles
    - Do NOT commit or push.
    - _Requirements: 5.4, 5.5, 5.7, 5.8, 5.10, 5.15_

  - [x] 3.4 Create `lib/widgets/swaying_signpost.dart`
    - Wrapper around the existing code-drawn `Signpost`: sway of about ±1.2 degrees around the post foot, soft glow pulse, lift of about 8 px on tap; no arrows, no added text
    - Do NOT commit or push.
    - _Requirements: 5.2, 5.4, 5.7, 5.16_

  - [x] 3.5 Wire path choice into `CrossroadsScreen`
    - Replace `_openPath` for the two signs with `PathChoice`; on unlock start swaying and run `preloadFrames` for both clips once, in the background
    - Tap: lift sign, Light_Path, then clip (hide all Code_Overlays and ambient while it plays), fade to the route from the scene file with `Navigator.pushNamed`, `evictFrames` for both clips; no frames decode or no `paths` entry: open the route right away (still exactly one)
    - Centre sign keeps today's `pushNamedAndRemoveUntil(Routes.title, ...)` through `PathChoice`
    - Add a `@visibleForTesting` flag so tests can start with the choice unlocked
    - Do NOT commit or push.
    - _Requirements: 5.3, 5.4, 5.5, 5.6, 5.7, 5.8, 5.9, 5.10, 5.11, 5.12, 5.13, 5.14, 5.15, 6.3, 6.5_

- [x] 4. Checkpoint - path choice works
  - Ensure all tests pass, ask the user if questions arise. Do NOT commit or push.

- [x] 5. Text-key fix
  - [x] 5.1 Make the text loaders key-safe
    - `DialogueService`: add `ready` notifier (set true at the end of `load`, also after a failure), `get(key, {fallback})` never returns the key (cache hit, else `fallback ?? ''`, miss still logged)
    - `StoryData.line` returns `''` on a miss (logged)
    - `main()` awaits `DialogueService.instance.load()` before `runApp`
    - Do NOT commit or push.
    - _Requirements: 7.1, 7.2, 7.3_

  - [x] 5.2 Add `DialogueLabel` and use it on every screen
    - `lib/widgets/dialogue_label.dart`: rebuilds on `ready`, shows `get(key, fallback: ...)`
    - Use it (or a `ValueListenableBuilder`) for the signposts (fallback `SceneItem.labelEn`) and for all other `DialogueService.get` users: title, academy, intro, crossroads, placeholders, sound and globe tooltips and snackbar. No label may show a key.
    - Do NOT commit or push.
    - _Requirements: 5.16, 7.1, 7.2, 7.3, 7.4, 7.5, 7.6_

- [x] 6. Tests
  - [x] 6.1 Property tests for `PathChoice`
    - `test/game/path_choice_prop_test.dart`, using `propTest`/`Gen`
    - **Property 1: Exactly one light path, one clip and one route**
    - **Property 2: Taps are ignored until the story unlocks the choice**
    - **Property 3: The chosen sign decides the clip and the route**
    - Tag each `Feature: recipe-and-path-choice, Property N`. Do NOT commit or push.
    - **Validates: Requirements 1.17, 5.4, 5.5, 5.7, 5.8, 5.12, 5.13, 6.1, 6.6, 9.4**

  - [x] 6.2 Property test for journal tasks
    - `test/game/journal_tasks_prop_test.dart`; mock prefs
    - **Property 4: Journal tasks are added once**
    - Do NOT commit or push.
    - **Validates: Requirements 3.2, 3.3, 3.5**

  - [x] 6.3 Property tests for `RecipeStore`
    - `test/game/recipe_store_prop_test.dart`; mock prefs
    - **Property 5: Recipe progress survives a restart**
    - **Property 6: Replay never loses what the player ticked**
    - Do NOT commit or push.
    - **Validates: Requirements 2.5, 2.8, 2.9, 4.2, 4.3**

  - [x] 6.4 Property and example tests for recipe data
    - `test/data/recipe_data_prop_test.dart`; also check the real `recipes.json` (nine ingredients, group order, headings, empty `card`)
    - **Property 7: The recipe page lines come from the data**
    - Do NOT commit or push.
    - **Validates: Requirements 1.6, 1.7, 2.2, 2.3, 2.4**

  - [x] 6.5 Property test for the dialogue fallback
    - `test/data/dialogue_fallback_prop_test.dart`
    - **Property 8: A label never shows a key**
    - Do NOT commit or push.
    - **Validates: Requirements 7.1, 7.2, 7.3, 7.4, 7.6, 9.5**

  - [x] 6.6 Property and example tests for scene paths
    - `test/data/scene_paths_prop_test.dart`; also check the real `crossroads.json` (patterns, fps 6, routes, light points in 0..1, all 60 frame files exist)
    - **Property 9: Frame patterns expand to the numbered files**
    - **Property 10: A missing frame never stops the clip**
    - Do NOT commit or push.
    - **Validates: Requirements 5.13, 5.15, 6.1, 6.3, 6.4**

  - [x] 6.7 Widget test: Scene 6 and the book
    - `test/widgets/recipe_scene_test.dart`, pattern of `first_guest_test.dart` (silent voice backend, `SharedPreferences.setMockInitialValues({})`, `SceneDef` passed in, no network)
    - Play Scene 6, open `BookOverlay` on Tonight, find "Vodyanoy's Morning Elixir" and nine unticked checkboxes; replay Scene 6 and check `yaga_base` and `magician_essence` each appear once
    - Do NOT commit or push.
    - _Requirements: 9.1, 9.2, 9.6_

  - [x] 6.8 Widget test: path choice
    - `test/widgets/path_choice_test.dart`; start unlocked via the test hook; tap each sign, check `path_yaga_*` / `path_wizard_*` frames are shown and a `NavigatorObserver` records `Routes.yaga` / `Routes.wizard`; double taps give one route
    - Do NOT commit or push.
    - _Requirements: 9.3, 9.6_

  - [x] 6.9 Widget test: signpost label
    - `test/widgets/signpost_label_test.dart`; build a signpost through `DialogueLabel` before texts load and expect the English label, then load and expect the loaded text; no shown string contains `crossroads.`
    - Do NOT commit or push.
    - _Requirements: 7.4, 7.5, 9.5, 9.6_

  - [x] 6.10 Extend the bubble layout property test
    - `test/game/bubble_layout_prop_test.dart`
    - **Property 12: Bubbles keep off the recipe page**
    - Do NOT commit or push.
    - **Validates: Requirements 1.15**

- [x] 7. Ambient life (last feature)
  - [x] 7.1 Create `lib/game/ambient_rules.dart`
    - `nextWinkDelay(Random)` returns 6 to 10 s; `ambientRunning({clipPlaying, bookOpen})`; `ambientKeepOut(...)` returns face rects and bubble rects; path re-roll helper that avoids them
    - Do NOT commit or push.
    - _Requirements: 8.4, 8.8, 8.9, 8.10, 8.12_

  - [x] 7.2 Public pumpkin painter and ivory candle
    - Make `_PumpkinPainter` public as `PumpkinPainter` with `face` (`normal`, `winkLeft`, `grin`); candle wax colour in `stump_props.dart` becomes `0xFFF3E7C9`
    - Do NOT commit or push.
    - _Requirements: 8.1, 8.4, 8.7_

  - [x] 7.3 Create `lib/widgets/ambient_life.dart`
    - Wrapped in `IgnorePointer`; flickering `AmbientPumpkin` at each `pumpkins` anchor, random winks, 2 to 3 code-drawn bats in the upper third, one fading ghost, all avoiding the keep-out rects; timers and controllers stop when not running; at most 3 bats and 1 ghost, no images, no particle system
    - Do NOT commit or push.
    - _Requirements: 8.1, 8.3, 8.4, 8.5, 8.6, 8.11, 8.12, 8.13_

  - [x] 7.4 Wire ambient life into `CrossroadsScreen`
    - Show `AmbientLife` among the Code_Overlays; running only when `ambientRunning(clipPlaying: PathChoice phase is clip, bookOpen: BookOverlay.isOpenNotifier)`; remove the layer while stopped and restart on resume
    - Do NOT commit or push.
    - _Requirements: 8.8, 8.9, 8.10, 8.11, 8.12_

  - [x] 7.5 Property test for ambient rules
    - `test/game/ambient_rules_prop_test.dart`; also check every `pumpkins` anchor and size in the real scene file is in 0..1
    - **Property 11: Ambient life timing and pausing**
    - Do NOT commit or push.
    - **Validates: Requirements 8.2, 8.4, 8.8, 8.9, 8.10**

- [x] 8. Build log
  - [x] 8.1 Add the 9 November section to `devpost/build-log.md`
    - English, same table format as the existing sections, facts only: voice sounds made in code with a start sound and a quiet loop, Apprentice uses the human sounds "hm", "oh" and "sigh"; Vodyanoy made in 3D from the author's video, 40 frames, background removed; guest card, candle and pumpkins drawn in code in front of the guest; the recipe is written into the book; the path choice uses the author's Canva clips; the signposts are drawn in code so that they translate
    - Do NOT commit or push.
    - _Requirements: 10.1, 10.2, 10.3, 10.4, 10.5, 10.6, 10.7_

- [x] 9. Final check
  - [x] 9.1 Run `flutter analyze` and `flutter test`
    - `flutter analyze` must show no errors, warnings or infos; `flutter test` must pass all tests, existing and new. Fix anything that fails.
    - Confirm no new package in `pubspec.yaml`, no Russian text, no secrets.
    - Do NOT commit and do NOT push.
    - _Requirements: 9.7, 9.8, 11.1, 11.2, 11.3, 11.5_

## Notes

- Test sub-tasks are not marked optional because Requirement 9 makes them mandatory.
- Every task ends with "Do NOT commit or push"; `.config.kiro` is never edited.
- Initial light-path points, pumpkin anchors and the dragon snout point are estimates; the author tunes them in `crossroads.json`.
- Missing art uses a labelled placeholder; the only new art-like item is `book_closed.webp`, which the author may supply.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "1.2", "1.3", "1.4", "3.1", "3.2", "5.1", "7.1"] },
    { "id": 1, "tasks": ["1.5", "1.6", "3.3", "3.4", "7.2", "6.1", "6.2", "6.3", "6.4", "6.5", "7.5"] },
    { "id": 2, "tasks": ["1.7", "7.3", "6.6"] },
    { "id": 3, "tasks": ["1.8", "6.10"] },
    { "id": 4, "tasks": ["3.5"] },
    { "id": 5, "tasks": ["5.2"] },
    { "id": 6, "tasks": ["7.4"] },
    { "id": 7, "tasks": ["6.7", "6.8", "6.9", "8.1"] },
    { "id": 8, "tasks": ["9.1"] }
  ]
}
```
