# Implementation Plan: play-clear

## Overview

Language: Dart 3.1 / Flutter 3.13.9 (the design uses real Dart signatures, so no language question is needed). No new packages.

The plan goes bottom-up so every task is a finished unit that compiles and ends with one commit:

1. Shared pure logic and its property tests (`lib/game/`, no widget imports).
2. Hut, mortar, zone and lab pure logic and their property tests.
3. Data files and their loaders.
4. Shared widgets, the Herbarium page, `CatEyes`.
5. Hut screen rewrite and old-code removal, mortar panel, hut done.
6. Laboratory table panel, telescope, cleanup.
7. Crossroads goal line, ticks, Keeper lines, brew tap fallback.
8. Screenshots, build log, final full run.

## Rules for every task

- Tests: run ONLY the test files named in the task (`flutter test <files>`), plus `flutter analyze` on the touched files. The full suite runs once, in the last task.
- Commit: after the task is finished, make one commit with the short English message given in the task. Never push. Stage files by name, never `git add .`.
- Property tests are required (not optional). Use `propTest` and `Gen` from `test/helpers/prop_test.dart` (at least 100 iterations, 200 where the design says so). Tag each test with `// Feature: play-clear, Property N: <title>` and `// **Validates: Requirements ...**`.
- Texts: every player-facing text is copied word for word from `requirements.md` into `assets/data/*.json`. Texts the author has not supplied hold exactly `TODO: text from author`. Never invent, shorten or paraphrase a text. No Cyrillic anywhere (code, comments, data, asset names, commit messages).
- Art: no new author art. Code-drawn objects follow `.kiro/steering/drawing.md` (gradients, one top-left light, rim, contact shadow) and get a `SlotArt` slot. Missing pictures show a labelled placeholder; list each one in the task notes.
- Pure logic files in `lib/game/` import no widget library (`material.dart`, `widgets.dart`, `painting.dart`).
- Every new tappable control is at least 44 x 44 px. Nothing of the game UI sits in the bottom 10% of the screen.

## Tasks

- [ ] 1. Shared pure logic
  - [x] 1.1 Create `IdleHint` in `lib/game/idle_hint.dart`
    - `IdleHint({idleMs = 6000})` with `input(nowMs)`, `setActive(on, nowMs)`, `at(nowMs)` returning `{showPointer, speakNow}`; time is injected, no timers
    - `speakNow` is true once per idle period; a helper-bubble-open flag from the caller suppresses the spoken line without consuming it twice
    - Commit message: `Add IdleHint logic`
    - _Requirements: 3.1, 3.3, 3.4, 3.5, 3.6, 3.7_

  - [x] 1.2 Write property test for IdleHint in `test/game/idle_hint_prop_test.dart`
    - **Property 8: The idle hint follows the last input**
    - Include the exact 5999 ms / 6000 ms boundary as an example case
    - **Validates: Requirements 3.1, 3.3, 3.6, 3.7, 26.7**
    - Commit message: `Test idle hint property`

  - [x] 1.3 Create `TapCarry` in `lib/game/tap_carry.dart`
    - `TapCarry<I, T>(resolve)` with `tapItem`, `tapTarget`, `tapElsewhere`, `picked`, `validTargets`, result enum `CarryResult`
    - The drag path and the tap path call the same `resolve(item, target)`; one picked item at a time; a rejected target keeps the item picked; tapping the picked item puts it back
    - Commit message: `Add TapCarry logic`
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8_

  - [x] 1.4 Write property test for TapCarry in `test/game/tap_carry_prop_test.dart`
    - **Property 7: A tap sequence gives the same result as a drag**
    - **Validates: Requirements 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8, 24.10**
    - Commit message: `Test tap carry property`

  - [x] 1.5 Create `GoalLineResolver` in `lib/game/goal_line.dart`
    - `resolve(String? stepText)` keeps the previous text when the new one is missing or empty; shows `TODO: text from author` when there is no previous text; a text equal to the marker is returned unchanged
    - Commit message: `Add goal line resolver`
    - _Requirements: 1.4, 1.5, 20.4_

  - [x] 1.6 Write property test for the goal line in `test/data/play_texts_prop_test.dart`
    - **Property 11: The goal line never loses its text**
    - Create the file with this property only (Property 12 is added in task 3.4)
    - **Validates: Requirements 1.5, 20.4**
    - Commit message: `Test goal line property`

  - [x] 1.7 Create `missing_part.dart` and `crossroads_ticks.dart` in `lib/game/finale/`, extend `QuestPlan`
    - `MissingPart {none, herbsOnly, starOnly, neither}`, `missingPartFor`, `signsToPulse` (herbsOnly pulses `sign_wizard`, starOnly pulses `sign_yaga`, neither pulses both, none pulses nothing)
    - `crossroadsTicks(ArtifactsState)` reads `isCollected('herbal_base')` and `isCollected('magician_part')`, so a consumed part keeps its tick
    - `QuestPlan.next()` gets the extra action `hintNeedBoth`; update the existing quest plan tests that this changes
    - Commit message: `Add missing part plan and crossroads ticks`
    - _Requirements: 22.2, 22.3, 22.4, 22.5, 23.1, 23.2, 23.3, 23.5, 23.6, 23.7, 23.8_

  - [x] 1.8 Write property test for ticks and missing part in `test/game/crossroads_ticks_prop_test.dart`
    - **Property 10: Crossroads ticks match the parts that were collected**
    - Add example cases: the four combinations of the two parts, and `signsToPulse` for each `MissingPart`
    - **Validates: Requirements 22.2, 22.3, 22.4, 22.5, 23.5, 23.6, 23.7, 26.5**
    - Commit message: `Test crossroads ticks property`

- [ ] 2. Hut, mortar, zone and lab pure logic
  - [x] 2.1 Create `HutSteps` and `HuntConfig` in `lib/game/hut_steps.dart`
    - `HutStep {herbHunt, mortar, done}`, `BundleTap` results, `tapBundle`, `grind`, `payDoneRewards` (idempotent), `toJson`, `restore(raw, baseTaskDone)` that never throws
    - Reuse `KitchenLedger` (once per id, score never below 0); right bundle pays 5 once; first decoy tap costs 1; foreign events are ignored; the step moves forward by one only
    - Old save format (has `gathered`, no `v`) migrates: `baseTaskDone` gives `done`, else `herbHunt`; garbage gives `herbHunt`; the Journal is never touched by `restore`
    - `HuntConfig` is a plain class with a `forTesting()` constructor (zones, points, grind steps); loading it from data comes in task 3.1
    - No widget imports; `KitchenGame` stays untouched for now
    - Commit message: `Add HutSteps state machine`
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 6.8, 6.9, 6.10, 12.3, 12.4, 12.5, 13.6, 13.7, 13.8, 13.10, 16.5, 16.6, 16.7_

  - [x] 2.2 Write property test for forward-only hut steps in `test/game/hut_steps_prop_test.dart`
    - **Property 1: Hut steps only move forward, one at a time**
    - Events: taps on the 7 zone ids and on unknown ids, `grind`, `restore` of random JSON; 200 iterations, sequences of 1 to 50 events; use `MemoryKitchenLedger`
    - **Validates: Requirements 6.1, 6.7, 6.8, 26.1**
    - Commit message: `Test hut steps order property`

  - [x] 2.3 Write property test for the mortar opening rule in `test/game/hut_steps_prop_test.dart`
    - **Property 2: The mortar opens exactly when three different right bundles are found**
    - 200 iterations; repeats of a found bundle never raise the count
    - **Validates: Requirements 6.5, 12.7, 14.12, 26.2**
    - Commit message: `Test mortar opening property`

  - [x] 2.4 Write property test for save and restore in `test/game/hut_steps_prop_test.dart`
    - **Property 3: Saved hut state is always normalised and round-trips**
    - Generate valid new format, old format, random JSON, wrong types, unknown step names, both `baseTaskDone` values
    - **Validates: Requirements 6.2, 6.3, 6.4, 6.9, 16.5, 16.6, 16.7**
    - Commit message: `Test hut save property`

  - [x] 2.5 Write property test for decoy cost and herb pay in `test/game/hut_steps_prop_test.dart`
    - **Property 4: A decoy bundle costs at most one point and herbs pay once**
    - Any starting score; at most 1 point per decoy, at most 4 in total, score never below 0, each right bundle pays exactly 5 once, repeated decoy tap gives `decoyAgain`
    - **Validates: Requirements 12.3, 12.5, 13.6, 13.7, 13.8, 13.10, 26.3**
    - Commit message: `Test decoy cost property`

  - [x] 2.6 Create `MortarGame` in `lib/game/mortar_game.dart`
    - `pointerDown`, `addAngle(deltaDeg)` (true when a circle of at least 330 degrees completes, either direction), `pointerUp(wasTap)` (partial circle dropped; a tap is under 300 ms and under 10 px), `circles`, `frozen`
    - `MortarGame` only emits grind-step events; `HutSteps.grind()` owns the 0 to 10 progress and the cap; wire both in the test
    - Commit message: `Add MortarGame logic`
    - _Requirements: 14.4, 14.5, 14.9, 14.10, 14.11_

  - [x] 2.7 Write property test for mortar progress in `test/game/mortar_game_prop_test.dart`
    - **Property 6: Mortar progress is monotonic, capped and frozen at 100 percent**
    - 200 iterations; angle steps of either sign, lifts with partial circles, taps; a stroke under 330 degrees adds nothing; after 10 steps nothing changes
    - **Validates: Requirements 14.4, 14.5, 14.9, 14.10, 14.11**
    - Commit message: `Test mortar progress property`

  - [x] 2.8 Create `HuntZones` in `lib/game/hunt_zones.dart`
    - `HuntZone {id, right, rect}`, `pick(screenPoint, PictureMap)` (a core-rect hit wins; otherwise the nearest enlarged zone; at most one result), `enlarged(zone, map)` (at least 44 x 44 px on screen, grown around the bundle centre)
    - Uses the existing `PictureMap` cover transform
    - Commit message: `Add HuntZones picking`
    - _Requirements: 9.2, 9.3, 9.6, 9.7, 9.9_

  - [x] 2.9 Write property test for zone picking in `test/game/hunt_zones_prop_test.dart`
    - **Property 9: A tap reaches exactly one hunt zone and never loses a bundle's core**
    - Random screen sizes from 390x844 to 1280x800 and wider, random pan, random points; use the 7 zone rects from the design as the fixed input here
    - **Validates: Requirements 9.2, 9.3, 9.6, 9.7, 9.9**
    - Commit message: `Test hunt zone property`

  - [x] 2.10 Create `LabSteps` in `lib/game/finale/lab_steps.dart`
    - `LabStepId {table, telescope, done}`, `tapItem` delegates to `LabGame.take`, `starlightCaught()` accepted only in `telescope` and only once, `exitResult` (`leftWithEssence` only at `done`), `toJson` adds `step` into the existing lab map, `restore` never throws
    - `table` moves to `telescope` exactly when `game.allFound` is true
    - Commit message: `Add LabSteps state machine`
    - _Requirements: 17.1, 17.2, 17.6, 18.6, 18.7, 18.8, 18.9, 18.11, 19.9, 19.11, 19.12_

  - [x] 2.11 Write property test for lab steps in `test/game/lab_steps_prop_test.dart`
    - **Property 5: Laboratory steps and decoy items**
    - Use `LabGame` with the in-memory ledger and `RecipeStore.forTesting()`; taps on the six items with repeats; `starlightCaught` before `telescope` is ignored; at most 1 point per decoy, at most 3 in all, score never below 0
    - **Validates: Requirements 17.2, 18.6, 18.7, 18.8, 18.9, 18.11, 26.3, 26.4**
    - Commit message: `Test lab steps property`

- [ ] 3. Data files and loaders
  - [ ] 3.1 Add the `hunt` block and texts to `assets/data/yaga_kitchen.json` and load them
    - Add `hunt` exactly as in the design (7 zones with trimmed non-overlapping rects, `swayHerbIds`, `catEyes`, timings, points) and the new `texts` keys with the author's words copied from the requirements (`hut_intro`, `goal_herbHunt`, `goal_mortar`, `herb_found_*`, `decoy_*`, `mortar_start`, `done_bubble`, `base_ready`, `herbs_counter`, `find_them`, `herbarium_name_*`, `herbarium_hint_*`, `herbarium_bottom`, `herbarium_tab_label`)
    - `TODO: text from author` for `idle_herbHunt`, `idle_mortar`, `idle_done`, `slot_label_thyme`, `slot_label_marjoram`, `slot_label_rosemary`
    - Keep all old keys for now (removed in task 7.4); extend the `YagaKitchenConfig` loader with `HuntConfig.fromJson`
    - Write `test/data/hunt_zones_data_test.dart`: exactly 7 zones, exactly 3 right and 4 decoys, no two zones overlap by any area, the text values equal the requirement strings word for word
    - Commit message: `Add hut hunt data`
    - _Requirements: 7.1, 7.5, 8.4, 8.5, 8.6, 8.7, 9.1, 9.2, 11.9, 12.3, 13.1, 13.2, 13.3, 13.4, 14.8, 15.2, 15.4, 20.1, 20.2, 20.3, 25.5, 26.10_

  - [ ] 3.2 Add `table` block and texts to `assets/data/finale_lab.json` and load them
    - `table` (order, glide times, min item px) and `texts`: `table_ask`, `goal_table`, `goal_telescope`, new `starlight` line, all copied from the requirements; `TODO: text from author` for `idle_table`, `idle_telescope`, `idle_done`
    - Keep the existing decoy lines for olive oil, lime and maple syrup (they are author-supplied); do not mark them TODO
    - Extend the lab config loader; add a data test that reads the six items in the required order and the exact texts
    - Commit message: `Add laboratory table data`
    - _Requirements: 17.3, 17.5, 18.1, 18.8, 19.2, 19.7, 20.2, 20.3, 25.5_

  - [ ] 3.3 Update `finale_quest.json` and add goal lines to `finale_brew.json`
    - `finale_quest.json`: new `need_magician` and `need_herbs` wording, new `need_both`, `goal_ticks` ("Bring ☐ Baba Yaga's herbs and ☐ the Wizard's starlight."), `idle_brew` as `TODO: text from author`
    - `finale_brew.json` `texts`: the five brew goal lines (warm, herbs, stir, starlight, give) word for word from Requirement 24
    - Update loaders and the existing tests that read the old `need_magician` text; add a data test for the exact strings
    - Commit message: `Add crossroads and brew goal texts`
    - _Requirements: 22.1, 23.1, 23.2, 23.3, 24.2, 24.3, 24.4, 24.5, 24.6, 20.2_

  - [ ] 3.4 Create `assets/data/play_clear.json` and its loader, add the text round-trip property
    - Shape from the design: `idleMs`, `pulse`, `hand`, `goalLine`, `signPulseMaxMs`, `texts.goal_done` ("Done! Go back to the crossroads."); add `PlayClearConfig` with `load()` and `fromJson`
    - Add Property 12 to `test/data/play_texts_prop_test.dart`
    - **Property 12: Texts round-trip through the data file**
    - **Validates: Requirements 20.1, 20.4, 20.5, 1.4, 4.1**
    - Commit message: `Add play clear data and text property`
    - _Requirements: 1.4, 3.1, 4.1, 20.1, 20.4, 20.5, 25.5_

  - [ ] 3.5 Add picture slots and the journal award text
    - `assets/data/finale_slots.json`: slots `mortar` (`assets/images/finale/mortar.webp`), `pestle`, `pouch`, `flaxseed_oil_bottle`, `maple_syrup_jar`, `hand_pointer` (paths `assets/images/finale/<slot>.webp`); no picture files are added, the code drawing shows until the author supplies them
    - `journal.json`: `yaga_base` gets `"award_text": "Herbal base ready"`; `JournalEntryDef.awardText` optional; `JournalState.complete` passes `awardText ?? text` to the `PointsAward`
    - Check `assets/images/finale/` is listed in `pubspec.yaml`
    - Tests: slot loader test for the six slots; journal test that `yaga_base` shows `Herbal base ready` and the other entries are unchanged
    - Commit message: `Add finale slots and journal award text`
    - _Requirements: 14.13, 14.14, 15.4, 18.3, 25.10_

  - [ ] 3.6 Reference `purr.mp3` and `grind.mp3` and keep them silent while missing
    - Add the two sound ids to the audio service and the sound data, pointing at `assets/audio/purr.mp3` and `assets/audio/grind.mp3`; do not create or generate the files
    - A missing file or sound off plays nothing and throws nothing; the chime reuses `academy_chimes`
    - Test: playing each sound with the file missing and with sound off does not throw and plays nothing
    - Commit message: `Reference purr and grind sounds`
    - _Requirements: 11.8, 11.10, 12.1, 25.8_

  - [ ] 3.7 Add data guard tests in `test/data/play_clear_guards_test.dart`
    - Exactly the keys that must be `TODO: text from author` (Requirement 20.3) hold the marker, no other text does
    - No Cyrillic (U+0400 to U+04FF) in `lib`, `assets/data`, `test` and `.kiro`
    - `lib/game/hut_steps.dart`, `mortar_game.dart`, `idle_hint.dart`, `tap_carry.dart`, `goal_line.dart` and `lab_steps.dart` import no `material.dart`, `widgets.dart` or `painting.dart`
    - `pubspec.yaml` lists `assets/images/finale/`
    - Commit message: `Add play clear data guards`
    - _Requirements: 6.10, 14.14, 17.1, 20.2, 20.3, 20.6_

- [ ] 4. Checkpoint - logic and data
  - Run `flutter analyze` only. Ask the user if questions arise.

- [ ] 5. Shared widgets in `lib/widgets/play/`
  - [ ] 5.1 Create `GoalLineBar` and `PlayHud` (`goal_line_bar.dart`, `play_hud.dart`)
    - `GoalLineBar` sits at `safeTop + TopBar.barHeight` (0 to 8 px gap), translated `Text`, one sentence, at most 2 lines on aspect ratio below 0.65, drawn above `BubbleStage` and below `TopBar`; `AnimatedSwitcher` of 250 ms on text change; uses `GoalLineResolver`
    - Split the text on the `☐` glyph and paint a box for each (crossroads ticks) while the sentence stays whole for the translator
    - `PlayHud` stacks the goal line, a gap of at least 4 px, then an optional strip child, with 0 overlap
    - Widget test: text at 1280x800 and 390x844, no overlap with a strip, fully visible above an open bubble, 2-line wrap, 0 to 8 px gap under the top bar
    - Commit message: `Add goal line bar and play hud`
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8, 22.1_

  - [ ] 5.2 Create `PulseGlow` and `HandPointer` (`pulse_glow.dart`, `hand_pointer.dart`)
    - `PulseGlow`: additive soft radial glow built on `softGlow`, takes one shared `Animation<double>` per screen, fades in and out within 300 ms, ignores pointers
    - `HandPointer`: code-drawn hand wrapped in `SlotArt` slot `hand_pointer`, moves to a target rect, hides within 300 ms on input, hit area never blocks the target
    - Widget tests: pulse starts within 300 ms, stops within 300 ms, an unusable thing has no pulse widget, hand follows the target and hides on input
    - Commit message: `Add pulse glow and hand pointer`
    - _Requirements: 2.1, 2.2, 2.4, 2.5, 2.6, 3.1, 3.3, 25.2_

  - [ ] 5.3 Create `ItemStrip` (`lib/widgets/play/item_strip.dart`)
    - Three slots plus a counter ("Herbs N/3" from `herbs_counter`, "N/3" for the lab); slot grey (desaturation matrix) until found, colour after, change within 500 ms; whole strip is one tap target of at least 44 px with an `onTap` callback; each slot has a `GlobalKey` for the fly animation target; a `TODO` screen reader label is shown unchanged
    - Slot art comes from a builder so the hut can use `HerbCutout` and the lab `IngredientImage`
    - Widget test: grey and colour states, counter text, tap callback, state unchanged after a tap
    - Commit message: `Add item strip`
    - _Requirements: 10.1, 10.2, 10.3, 10.4, 10.5, 10.6, 10.7, 18.5, 25.3_

  - [ ] 5.4 Create the idle hint driver `IdleHintLayer` (`lib/widgets/play/idle_hint_layer.dart`)
    - Wraps a screen in a `Listener` for every input (tap, click, key, drag), feeds `IdleHint` with an injected clock, shows the `HandPointer` at the current target rect and calls `onSpeak` when `speakNow` is true and no bubble of the same helper is open; paused while the room is done only for the step target (the target becomes the exit door)
    - Widget test (Requirement 26.7): no hint at 5 s 999 ms, hint at 6 s 0 ms, input resets the count, spoken repeat once per idle period
    - Commit message: `Add idle hint layer`
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 26.7_

- [ ] 6. Herbarium page and herb cutouts
  - [ ] 6.1 Create `HerbCutout` (`lib/widgets/play/herb_cutout.dart`)
    - Loads the hut backdrop once through an `ImageStream`, paints `drawImageRect` with the source rect of the bundle from `hunt.zones`, uniform scale only, a soft ink outline behind it
    - On a decode error shows a placeholder of the same size labelled with the herb name
    - Widget test: aspect ratio equals the source rect ratio; placeholder with the name when the image fails
    - Commit message: `Add herb cutout`
    - _Requirements: 8.3, 8.9, 10.1, 25.10_

  - [ ] 6.2 Add `BookTab.herbarium` and `HerbariumPage`
    - New tab in `book_overlay.dart` with the label from `herbarium_tab_label`; `HerbariumPage` (`lib/widgets/play/herbarium_page.dart`) shows three cutouts in the order thyme, marjoram, rosemary, each at least 25% of the paper width at 1280x800 and 40% at 390x844, names and hints and the bottom line from data, vertical scroll when text grows by 30%
    - Optional argument shows the "Find them" button (at least 44x44) that closes the overlay; reachable from every screen with the book button at any time, including during the timed search, without touching the timer
    - Widget tests: three names, three hints and the bottom line word for word; button only when opened by the hut; closing; 390x844 with 30% longer text has no clipped text and no horizontal scroll; decode failure still shows all text and stays closable
    - Commit message: `Add Herbarium book page`
    - _Requirements: 8.1, 8.2, 8.4, 8.5, 8.6, 8.7, 8.8, 8.9, 8.10, 10.6, 10.7_

- [ ] 7. Cat eyes
  - [ ] 7.1 Create `CatEyes` (`lib/widgets/play/cat_eyes.dart`)
    - States `normal`, `pleased` (green, brighter), `wary` (narrowed, looking away); change fully visible within 300 ms; uses `EyePair.openness` and the eye colours from `dark_life.dart`; positions from `hunt.catEyes` (left eye 1079,160, gap 10, radius about 3, picture 1536x719) through the same `PictureMap` cover transform; ignores pointers
    - Widget test: each state paints, positions follow the cover transform at two screen sizes, `normal` returns within 300 ms
    - Commit message: `Add CatEyes widget`
    - _Requirements: 11.1, 11.2, 11.3, 11.4, 11.9_

- [ ] 8. Hut screen rewrite and old-code removal
  - [ ] 8.1 Move `GuideLayout` and `chooseGuideSide` into `lib/game/hut_guide_layout.dart`
    - Pure move of the two items that have no `KitchenGame` dependency; update the imports of `yaga_hut_screen.dart` and the tests that use them; behaviour unchanged
    - Commit message: `Move hut guide layout`
    - _Requirements: 16.2_

  - [ ] 8.2 Rewrite `YagaHutScreen` for the herb hunt and switch `KitchenStore` to `HutSteps`
    - `KitchenStore` keeps the key `yaga_kitchen_progress`, stores `HutSteps` (`{v:2, step, found, penalised, grind, rewards, introSeen}`), migrates the old format once, treats unreadable data as no save, never touches the Journal
    - Screen: remove the 18-bundle gathering, jars, aloe, chopping board, vessels, `KitchenGuide` and `ProgressChip` from the build tree; add `HutSteps`, `PlayHud` with `ItemStrip` (three `HerbCutout` slots), `HuntZones.pick`, seven swaying bundles (3 degrees at most, 2 to 4 s period) from `hunt.swayHerbIds`, `CatEyes` driven by hover (`MouseRegion`) and by the touch two-tap rule (`_armedZoneId`, reset on another tap, on a step change and on dispose), purr once per entry, tap on an unused painted bundle does nothing
    - Right bundle: chime once within 100 ms, fly of 400 to 800 ms to its strip slot, "+5 · Herb found: <Name>" for 2 s; found or flying again does nothing; decoy: Baba Yaga bubble without close button that closes after 2 s, replaced by a newer decoy bubble, first tap costs 1 point
    - At `mortar` and `done` the screen shows the goal line only (the mortar panel comes in task 9.1 and the done flow in task 9.3); `HutExit` is unchanged
    - Idle hint through `IdleHintLayer` pointing at the right bundle that is not yet found; Baba Yaga repeat line comes from data (marker shown unchanged)
    - Update `test/helpers/kitchen_rig.dart` and the tests that build the hut screen so the project compiles; old-gathering-only tests are removed in task 8.4
    - Commit message: `Rewrite hut screen for herb hunt`
    - _Requirements: 1.1, 1.2, 2.1, 2.2, 2.3, 3.1, 3.2, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 10.1, 10.2, 10.3, 10.4, 10.5, 11.1, 11.2, 11.3, 11.4, 11.5, 11.6, 11.7, 11.8, 12.1, 12.2, 12.3, 12.4, 12.5, 12.6, 13.1, 13.2, 13.3, 13.4, 13.5, 13.6, 13.7, 13.9, 16.1, 16.5, 16.6, 16.7_

  - [ ] 8.3 Add the hut intro, the Herbarium trigger and the first-entry flag
    - First entry at `herbHunt` (`introSeen` false): Baba Yaga bubble `hut_intro` split into pages of at most 2 sentences, book and hunt not yet started; when the bubble closes (✕, last page dismissed) open the book on the Herbarium page within 500 ms; closing the book or "Find them" starts the hunt within 500 ms, exactly once, and only then sets `introSeen`
    - Leaving or closing the app before the hunt starts keeps `introSeen` false, so the next entry repeats the intro
    - Re-entry with `introSeen` true starts the hunt within 500 ms with no bubble and no automatic book; if the book is already open its guard still lets the hunt start on the next close (flag, not the open result)
    - Strip tap opens the Herbarium page without changing the hunt state
    - Commit message: `Add hut intro and Herbarium trigger`
    - _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 10.6, 10.7_

  - [ ] 8.4 Remove the old gathering code and its tests
    - Run an import scan first; remove only what nothing remaining imports: `yaga_cupboard.dart`, `kitchen_table.dart`, `jar_zoom.dart`, `hut_spots.dart`, `herb_motion.dart`, `jar_placement.dart`, `kitchen_guide.dart`, `skeleton_pop.dart` (if unused), the `KitchenGame` class and its enums, `HitArea`/`activeAreas` in `hut_hit.dart`, and the old keys of `yaga_kitchen.json` that only they read (`jars`, `jarSpots`, `bucket`, `vessels`, `chop`, `rubbish`, `aloe`, `shelves`, `beam`, `pop`, `step1..step5`, `*_again`, `borscht`, `base`, `chip_label`)
    - Keep `yaga_kitchen.dart` (`KitchenLedger`, `GatherResult`), `kitchen_vessels.dart` while any import remains, `ingredient_image.dart`, `fly_to_book.dart`, `hut_inside_effects.dart`, `hut_life.dart`, `PictureMap`
    - Remove or rewrite the tests that cover only removed code: `yaga_kitchen_hut_test.dart`, `kitchen_guide_prop_test.dart`, `yaga_hut_placement_test.dart` and the old-gathering parts of `yaga_kitchen_prop_test.dart`, `yaga_kitchen_test.dart`, `herbal_base_item_test.dart`
    - Run `flutter analyze` (0 errors) and only the tests of the files that were touched
    - Commit message: `Remove old hut gathering`
    - _Requirements: 16.1, 16.2, 16.3, 16.4_

  - [ ] 8.5 Write hut widget tests in `test/screens/yaga_hut_play_test.dart`
    - Goal line text at each hut step equals the data text word for word at 1280x800 and 390x844
    - First entry: bubble, then Herbarium, then hunt starts once; re-entry skips both; leaving before the hunt repeats the intro
    - Cat eyes states for right, decoy, found and off-bundle; touch two-tap rule and its reset; purr silent while sound is off
    - Decoy bubble: four texts word for word, closes at 2 s (±0.2 s) with no close button, replaced by a newer one, does not block other taps
    - Right bundle: chime once, fly, `+5 · Herb found: ...`, repeat tap does nothing; third bundle moves to `mortar`
    - Taps on painted bundles outside the 7 zones change nothing
    - Commit message: `Test hut herb hunt flow`
    - _Requirements: 1.1, 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 9.5, 9.7, 11.1, 11.2, 11.5, 11.6, 11.7, 11.8, 12.1, 12.2, 12.5, 12.6, 13.5, 13.9, 26.6_

- [ ] 9. Mortar and hut done
  - [ ] 9.1 Create `MortarPanel` (`lib/widgets/play/mortar_panel.dart`)
    - Code-drawn stone mortar, pestle and cloth pouch following `.kiro/steering/drawing.md`, each wrapped in `SlotArt` (`mortar`, `pestle`, `pouch`); mortar at least 30% of the shorter screen side; circular arrow; progress ring; pestle follows the pointer inside the mortar bounds with at most 100 ms lag
    - Pointer path turns into `atan2` angle steps for `MortarGame`; a tap (press and release under 300 ms, under 10 px) is the Tap_Fallback; callback `onGrindStep`; green leaf bits and a little green smoke, at most 30 items at a time, each gone within 2 s
    - Check the drawing at 1280 px width against drawing rules 1 to 6
    - Widget tests: a full circle in either direction gives one step, a partial circle gives none, a tap gives one step, ten steps stop input, particle count never above 30
    - Commit message: `Add MortarPanel`
    - _Requirements: 14.1, 14.3, 14.4, 14.5, 14.6, 14.7, 14.9, 14.10, 14.11, 14.13, 25.2, 26.8_

  - [ ] 9.2 Wire the mortar step into the hut
    - At `mortar`: camera glides to `hunt.tableViewX` within 1 s, `MortarPanel` opens, goal line `goal_mortar`, Baba Yaga bubble `mortar_start` once, grind sound through the sound service, `HutSteps.grind()` per step; the panel opens only at `mortar`
    - Pulse on the mortar while it waits; idle hint targets the mortar; a drag and a tap give the same result
    - Widget test: opens exactly at the third herb, goal line text, bubble text, a tap and a drag both reach `done` after ten steps
    - Commit message: `Wire mortar into the hut`
    - _Requirements: 14.1, 14.2, 14.8, 14.10, 14.12, 2.1, 3.1, 26.8_

  - [ ] 9.3 Add the hut done flow
    - At 100%: pouch animation of at most 2 s (herbs pour into the pouch, pouch flies to the satchel), Baba Yaga bubble `done_bubble` in pages of at most 2 sentences, and when it starts ginger, turmeric and aloe fly to the book button and turn from grey to colour, 15 points in total through `payDoneRewards()`; first time only: complete `yaga_base` and show "+20 · Herbal base ready" for at least 2 s
    - Goal line `goal_done` within 1 s and a repeating exit door pulse (gap at most 2 s, door stays tappable); entering a done hut shows both on the first frame; leaving stops the pulse; the idle hint points at the exit door
    - `_leave()` calls `payDoneRewards()` first (also mid-animation), then pops `HutExit.leftWithBase` at `done`, else `HutExit.left`
    - Reload at `done` gives no second reward, no second `yaga_base`, no second "+20" and the three pictures stay in colour
    - Widget tests: done goal line and pulse, rewards once across a reload, `leftWithBase` also when leaving mid-animation, `left` before `done`
    - Commit message: `Add hut done flow`
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 15.1, 15.2, 15.3, 15.4, 15.5, 15.6, 15.7, 15.8, 3.5_

- [ ] 10. Laboratory
  - [ ] 10.1 Create `TablePanel` (`lib/widgets/play/table_panel.dart`)
    - Close-up row of six items in order lemon, honey, olive oil, lime, flaxseed oil, maple syrup; four from `IngredientImage`, flaxseed oil bottle and maple syrup jar code-drawn with `draw_kit` and wrapped in `SlotArt` (`flaxseed_oil_bottle`, `maple_syrup_jar`), all at the same displayed size; each at least 44x44 and all six in one row without overlap from 390x844 to 1280x800
    - Taps use `TapCarry`-free direct taps (one tap takes the item); callbacks `onItemTap`; found items show as taken; Pulse on the three needed items that are not found, none on the decoys
    - Check the two drawings at 1280 px width against drawing rules 1 to 6
    - Widget test: six items in order and size at both screen sizes, tap callback, pulse only on needed items
    - Commit message: `Add TablePanel`
    - _Requirements: 18.1, 18.2, 18.3, 18.4, 18.10, 2.1, 2.2, 25.3_

  - [ ] 10.2 Wire the table step into `WizardLabScreen`
    - Replace `LabItemsLayer` and `ProgressChip` by `LabSteps`, `PlayHud` with `ItemStrip` (lemon, flaxseed oil, honey) and `TablePanel`; replace the 20 s hint timer by `IdleHintLayer`; move `labRectOnScreen` and `kMinHit` to `lab_geometry.dart` and delete `lab_items_layer.dart` with the tests that cover only it
    - After the greeting ends (typed out or skipped) show the Wizard bubble `table_ask` within 500 ms; when it starts typing glide the camera to the table in 1 to 2 s; an interrupted glide stops and the step and goal line stay; a saved `table` step skips the greeting and the bubble
    - Goal line `goal_table` in the same place on every layout; needed item: fly to its strip slot within 1 s, counter update, existing scoring; found item tapped again does nothing; decoy: existing Wizard line as a bubble with no close button, 1 point only the first time
    - Third item moves `table` to `telescope` within 1 s; step saved inside the `lab` map of `FinaleProgress.saveLab`
    - Tap fallback for items is the direct tap (one tap equals the result of the old drag path)
    - Commit message: `Wire laboratory table step`
    - _Requirements: 17.1, 17.3, 17.4, 17.5, 17.6, 17.7, 18.5, 18.6, 18.7, 18.8, 18.9, 18.10, 18.11, 3.1, 3.2_

  - [ ] 10.3 Add the telescope step, arrows, tap fallback and lab done
    - At `telescope`: close the table panel and glide to the telescope within 1.5 s, goal line `goal_telescope`, Pulse on the telescope (reuse `_TelescopeGlow` inside `PulseGlow`), tap opens `TelescopeView` within 0.5 s; each ring shows a hint arrow for the drag direction; tap fallback turns each ring one step with the same result as a drag (`TapCarry` where an item is carried)
    - Starlight caught: fill the vial, fly it to the satchel within 2 s, complete `magician_essence` once, Wizard bubble `starlight`, close the view after the vial arrives, set `done`, goal line `goal_done`, exit door pulse; closing the view early keeps `telescope`, keeps the pulse, task stays incomplete
    - `_leave()` returns `LabExit.leftWithEssence` only at `done`; repeat of `done` gives one essence vial and one award
    - Commit message: `Add telescope step and lab done`
    - _Requirements: 19.1, 19.2, 19.3, 19.4, 19.5, 19.6, 19.7, 19.8, 19.9, 19.10, 19.11, 19.12, 4.1, 4.2, 4.3, 4.4, 4.5, 5.1_

  - [ ] 10.4 Remove the air sparkles from the laboratory
    - Remove `LabLifePlan.airSparkles`, its painting in `LabLife`, its scene data entries and its test cases; keep jack-o'-lanterns, `beamSparkles`, ghosts, bats, candles and the cauldron glow in the same position, size, layer order and animation; `lab_plans.dart` and its test stay
    - Test: no air sparkles on phonePortrait, tabletPortrait, landscape and phoneLandscape; the other plan elements are unchanged
    - Commit message: `Remove laboratory air sparkles`
    - _Requirements: 21.1, 21.2, 21.3, 21.4, 21.5_

  - [ ] 10.5 Update and add laboratory tests
    - Update `lab_screen_test.dart`, `telescope_lab_test.dart` and `wizard_lab_test.dart` to the new table flow; remove tests that cover only removed code
    - New widget tests: goal line text at `table`, `telescope` and `done` against the data word for word at both sizes; saved `table` skips the greeting; ring tap fallback equals drag result; `LabExit` by step; decoy line shown with no close button; no non-interactive item that looks tappable
    - Commit message: `Test laboratory play flow`
    - _Requirements: 17.3, 17.5, 17.6, 18.4, 19.2, 19.5, 19.11, 19.12, 21.2, 26.6, 26.8_

- [ ] 11. Crossroads
  - [ ] 11.1 Add the goal line and ticks to `CrossroadsScreen`
    - Show `GoalLineBar` with `goal_ticks` and two painted boxes when `!_storyActive && !_brewStarted && !_dawn && !_hideOverlays`; ticks from `crossroadsTicks(satchel)` fill within 300 ms and stay filled after a part is consumed; no goal line and no ticks while the opening story plays; when the story ends the ticks match the satchel; at brew start the ticks keep their state
    - Commit message: `Add crossroads goal line and ticks`
    - _Requirements: 22.1, 22.2, 22.3, 22.4, 22.6, 22.7, 22.8, 1.1_

  - [ ] 11.2 Add the Keeper missing-part lines and sign pulse
    - `_finaleStep` handles `hintNeedBoth`; the Keeper says the line for the held parts on every arrival from the hut, the laboratory or a road (not directly after the opening story in the same visit); both parts held starts the brew with no line and no pulse
    - Start the sign pulse (`PulseGlow` stack item at the `sign_wizard` / `sign_yaga` anchors, under the signpost so the signs stay tappable) with the line; stop on bubble close (finish, tap or ✕), on a sign tap, or after `signPulseMaxMs` (10 s); the `Timer` is cancelled in `dispose`
    - Commit message: `Add Keeper missing part lines`
    - _Requirements: 23.1, 23.2, 23.3, 23.4, 23.5, 23.6, 23.7, 23.8, 23.9, 2.1_

  - [ ] 11.3 Add brew goal lines, tap fallback and brew idle hint
    - Show the five brew goal lines word for word during the warm, herbs, stir, starlight and give steps and remove each within 500 ms after its step ends; the order and success and failure conditions of finale-vodyanoy stay unchanged
    - Add a `TapCarry` to `BrewLayer` and `GiveLayer` (herbs, starlight, spoon, elixir); a tap on the cauldron during stirring counts as one stir step; a step finished by taps gives the same result and next step as by drag
    - Pulse and idle hint on the current step target (satchel card, cauldron, spoon or glass) with the Keeper or the Dragon as helper; `idle_brew` shows the marker unchanged
    - Commit message: `Add brew goal lines and tap fallback`
    - _Requirements: 24.1, 24.2, 24.3, 24.4, 24.5, 24.6, 24.7, 24.8, 24.9, 24.10, 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8_

  - [ ] 11.4 Write crossroads widget tests in `test/screens/crossroads_play_test.dart`
    - Goal line text for ticks and for each brew step against the data word for word at both sizes
    - The three Keeper lines for the matching missing part word for word, shown on every arrival, none when both parts are held
    - Sign pulse: starts with the line, only the right sign(s), stops on bubble close, on sign tap and at 10 s
    - Tap fallback for each brew step (herbs, starlight, spoon, elixir, stir) reaches the same result as the drag
    - Commit message: `Test crossroads play flow`
    - _Requirements: 22.1, 22.2, 22.3, 22.6, 23.1, 23.2, 23.3, 23.4, 23.5, 23.6, 23.7, 23.8, 23.9, 24.2, 24.3, 24.4, 24.5, 24.6, 24.7, 24.8, 24.10, 26.6, 26.8, 26.9_

- [ ] 12. Screenshots, build log and final checks
  - [ ] 12.1 Write the screenshot script and produce 22 screenshots
    - A test-driven script (existing `test/helpers/paint_probe.dart` pattern) writes PNGs to `build/play_clear_shots/` for these 11 views at 1280x800 and 390x844: Hut on entry, herb hunt with green Cat_Eyes, mortar, Hut done, Herbarium page, Table panel, telescope, Laboratory done, Crossroads with no part, Crossroads with one part, Crossroads at the brew start (22 files)
    - Check each shot: goal line fully inside the screen, next tappable thing fully visible and not covered; `build/` stays git-ignored, so the PNGs are not committed
    - If a view or size cannot be produced, list it in the task notes and keep the others; also list every picture slot that still shows a code drawing or placeholder so the author can supply art
    - Commit the script only. Commit message: `Add play clear screenshot script`
    - _Requirements: 25.1, 25.4, 26.11, 26.12, 26.15_

  - [ ] 12.2 Update `devpost/build-log.md`
    - Add an English entry for play-clear: what changed in the hut, laboratory and crossroads, the tests added (properties 1 to 12, widget and data tests) and the screenshots produced, with the missing-art and `TODO: text from author` lists; no Russian text
    - Commit message: `Update build log for play-clear`
    - _Requirements: 26.13, 20.6_

- [ ] 13. Final checks
  - [ ] 13.1 Run the full test suite once and `flutter analyze`
    - `flutter test` (all tests, 0 failures) and `flutter analyze` (0 errors); fix any failure in the file that caused it and re-run only that file until it passes, then run the full suite one last time
    - Confirm no `build/` folder, secrets or Cyrillic characters are staged; do not push
    - Commit only if fixes were needed. Commit message: `Fix play clear final checks`
    - _Requirements: 16.4, 25.6, 26.14_

## Notes

- Property tests (Properties 1 to 12) are required tasks and carry no `*`.
- `TODO: text from author` markers (author must supply): Baba Yaga repeat lines (`idle_herbHunt`, `idle_mortar`, `idle_done`), Wizard repeat lines (`idle_table`, `idle_telescope`, `idle_done`), the brew repeat line (`idle_brew`) and the three Herb_Strip screen reader labels. Herb names and hints under the Herbarium drawings need the author's confirmation.
- Picture slots whose pictures the author supplies later: `mortar`, `pestle`, `pouch`, `flaxseed_oil_bottle`, `maple_syrup_jar`, `hand_pointer`. Sounds `purr.mp3` and `grind.mp3` are referenced and silent until the author adds them.
- Between tasks 8.2 and 9.3 the hut shows only the goal line at the `mortar` and `done` steps; this is intended so every commit compiles.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "1.3", "1.5", "1.7", "2.1", "2.6", "2.8", "2.10"] },
    { "id": 1, "tasks": ["1.2", "1.4", "1.6", "1.8", "2.2", "2.7", "2.9", "2.11", "3.1", "3.2", "3.3", "3.5", "3.6", "5.1", "5.2"] },
    { "id": 2, "tasks": ["2.3", "3.4", "5.3", "5.4", "6.1", "7.1", "9.1", "10.1"] },
    { "id": 3, "tasks": ["2.4", "3.7", "6.2", "8.1", "10.2", "11.1"] },
    { "id": 4, "tasks": ["2.5", "8.2", "10.3", "11.2"] },
    { "id": 5, "tasks": ["8.3", "8.4", "10.4", "11.3"] },
    { "id": 6, "tasks": ["9.2", "10.5", "11.4"] },
    { "id": 7, "tasks": ["9.3"] },
    { "id": 8, "tasks": ["8.5"] },
    { "id": 9, "tasks": ["12.1"] },
    { "id": 10, "tasks": ["12.2"] },
    { "id": 11, "tasks": ["13.1"] }
  ]
}
```
