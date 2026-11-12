# Implementation Plan: yaga-road

## Change of 12 November: real fog, and steam over the cauldron

- [x] F.1 Config: remove `kMaxFogOpacity`; new ranges; `billows` and `size` per layer; four layers in `yaga_road.json`; `foggedOpacity` clamps
- [x] F.2 `FogPainter`: body, billows, parting, clearing, soft lower edge (checked by rendering the fog over the real picture at every step)
- [x] F.3 `paintCauldronSteam` for the hut cauldron
- [x] F.4 Tests: config ranges, fully covered at the start, thinner with every step (property), steam


## Overview

Build the road to Baba Yaga in small steps: data file and config parser first, then the UI-free game logic (each with its property test next to it), then the widgets, then the two screens and the wiring into the router and the crossroads, then the widget tests, the build-log entry and the final analyze/test run.

Rules for every task (from the workspace steering and the author's request):

- Dart 3.1 only, SDK constraint `>=3.1.5 <4.0.0` unchanged, no new package.
- Player-facing texts are copied word for word into `assets/data/scenes/yaga_road.json` (key `texts` and `wrong.lines`), with the same punctuation and the `…` character. Widgets never hold these texts. A missing text shows `TODO: text from author`.
- Positions, timings, counts, clips and fps live only in the JSON, never in widgets.
- All text, comments, asset names and the build log are English. No Cyrillic anywhere.
- Property tests use the project's `propTest` and `Gen` from `test/helpers/prop_test.dart`. Each carries the comment `// Feature: yaga-road, Property N: <text>`.
- Do NOT commit and do NOT push. The author checks the work first. There are no commit tasks.
- Accepted design decisions (from "Open decisions for the author"): `wrong_path_laugh` plays right after `spell_wrong`; the hut picture uses `cover` with a slow pan on portrait; the Wizard's bubble uses voice_wizard.mp3 through VoiceService (speaker 'wizard'); all three signs ignore taps while a helper talks; the image cache is raised to 256 MiB while the glade is open; `_drawBoot` is moved into `glow_prints.dart`.
- If an image is missing, use the labeled `PlaceholderWidget` and list it in the task notes. Do not draw art.

## Tasks

- [x] 1. Data file and configuration
  - [x] 1.1 Create the asset folder entry and `assets/data/scenes/yaga_road.json`
    - Add `assets/images/yaga_road/` to `pubspec.yaml` (no package, no SDK change)
    - Write `yaga_road.json` with the structure and starting values from the design (`road`, `dark`, `ropes`, `glade`, `wrong`, `wizardRoad`, `hut`, `sounds`, `texts`)
    - Copy every text word for word: the three `wrong.lines`, and `texts` (`apprentice_dark`, `creature_pull`, `apprentice_hut`, `spell`, `apprentice_inside`, `apprentice_wizard`, `btn_go_on`, `btn_crossroads`, `btn_back_yaga`, `wizard_angry`, `dragon_anger`, `keeper_anger`)
    - Check that the files named in the JSON exist in `assets/images/yaga_road/` and `assets/audio/`; list any missing picture in the task notes
    - _Requirements: 1.2, 1.3, 1.4, 1.6, 11.8_

  - [x] 1.2 Implement `YagaRoadConfig` and `YagaRoadTexts`
    - `lib/data/yaga_road_config.dart`: immutable classes, `fromJson`, `toJson`, `==`, `hashCode`, `YagaRoadConfigError(field, kind)` with `missing` / `invalid`, and `load()` that keeps a static last-good config and never overwrites it when parsing fails
    - Parser rules from the design (fractions 0..1, fps 1..60, rope lengths pairwise different, `length - pullDistance >= minY`, `climbStartSpeed < climbSpeed`, `reducePerStep` 0.05..0.10, hand prints 4..6, lightning 2..3, particles sum <= 30, `shakePx <= 12`, ghost seconds 2..4, fade ranges)
    - `lib/data/yaga_road_texts.dart`: `resolve(key)` returns the exact text or `TODO: text from author`
    - _Requirements: 1.2, 1.6, 1.7, 11.9, 12.7, 12.8_

  - [x] 1.3 Write property tests for the config and the texts
    - File: `test/data/yaga_road_config_prop_test.dart`
    - **Property 10: Config round trip** (generate random in-range configs, `fromJson(jsonDecode(jsonEncode(toJson()))) == config`)
    - **Property 11: Invalid config names the field and the kind** (remove or break one field; check `field`, `kind`, and that `lastGood` is unchanged)
    - **Property 12: Text fidelity** (random subsets of removed keys)
    - Also one example test that loads the real `assets/data/scenes/yaga_road.json` and parses without error
    - **Validates: Requirements 1.2, 1.6, 1.7, 11.8, 11.9, 12.7, 12.8**

- [x] 2. Game logic without UI
  - [x] 2.1 Add `JournalState.deduct` and the negative points animation
    - `lib/game/journal_state.dart`: `int deduct(int amount)` (clamped, never below 0, returns points taken, publishes `PointsAward` with negative points only when > 0, saves locally like `complete()`); `implements PointsLedger`
    - `lib/widgets/points_float.dart`: `PointsRise` shows `-N` when `points < 0`, same style
    - Existing behaviour and existing tests stay unchanged
    - _Requirements: 7.2, 7.3, 10.5_

  - [x] 2.2 Implement `RopeRound`
    - `lib/game/rope_round.dart`: `Creature`, `RoundPhase`, `PullResult`, `WrongOutcome`, `WizardChoice`, `PointsLedger`, `RopeRound` with the rules from the design (`startRound`, `grab`, `drag`, `release`, `timeout`, `chooseWrongOutcome`, `wizardChoose`, `wizardAngerDone`)
    - Injectable `Random`; `gladeSignals` is 0 or 1 ever; a second pull in the same round is `ignored`; wrong pull deducts 1 once; the anger deduction happens only in `wizardAngerDone`
    - Add a `MemoryLedger` in `test/helpers/` for tests
    - _Requirements: 4.2, 4.7, 4.8, 4.9, 4.10, 4.12, 5.12, 5.13, 7.2, 7.5, 9.5, 9.6, 9.7, 9.8, 12.1, 12.2_

  - [x] 2.3 Write property tests for `RopeRound`
    - File: `test/game/rope_round_prop_test.dart`
    - **Property 1: Exactly one right creature per running round** (Validates: 4.2, 12.1)
    - **Property 2: Every creature gets chosen** (300 rounds fixed seed, and 3,000 rounds within 28% to 39%) (Validates: 4.2, 12.2, 12.6, 13.6)
    - **Property 3: Points never negative and deductions exact** (sequences up to 1,000 events) (Validates: 7.2, 7.3, 9.5, 9.6, 10.5, 12.3)
    - **Property 4: The glade opens at most once and only after a right pull** (Validates: 5.12, 5.13, 12.4, 12.5)
    - **Property 5: A pull completes iff the drag reaches the pull distance** (Validates: 4.6, 4.7, 4.8, 4.9)
    - **Property 6: One wrong pull causes one deduction and one outcome** (400 seeded draws, both outcomes 40% to 60%) (Validates: 7.1, 7.4, 7.5)
    - **Property 7: Timeout restarts the round and never costs points** (Validates: 4.10, 4.12)
    - Also the R13.5 test: at least 100 random sequences of 1 to 50 events (pull, release, timeout, wrong outcome); after every event assert exactly one right creature, points >= 0, glade opened exactly once after a right pull and zero times otherwise (Validates: 13.5)
    - Failures must print the seed (via `propTest`) (Validates: 13.8)

  - [x] 2.4 Implement `RopeBody` and `climbSpeed`
    - `lib/game/rope_body.dart` as in the design: `restY`, `update`, `grab`, `dragTo`, `release`; position always within `[minY, length]`; held body not moved by `update`; ramp restarts on release
    - _Requirements: 4.5, 4.6_

  - [x] 2.5 Write property tests for the rope body and the rope assignment
    - File: `test/game/rope_body_prop_test.dart`
    - **Property 8: Rope bodies stay on their rope and climb with a smooth ramp** (Validates: 4.5, 4.6)
    - **Property 9: Rope assignment uses three different lengths and three different creatures** (Validates: 4.1)

  - [x] 2.6 Implement the pure plans
    - `lib/game/road_plans.dart`: `WalkPlan`, `foggedOpacity`, `HandPrintPlan.make`, `LightningPlan.make`, `pickOne`, plus the rope-to-creature shuffle helper used at the start of each round
    - All take an injectable `Random` and the config types from 1.2
    - _Requirements: 2.5, 2.6, 2.7, 2.9, 3.4, 4.1, 8.2, 8.3, 10.2, 10.3_

  - [x] 2.7 Write property tests for the plans
    - File: `test/game/road_plans_prop_test.dart`
    - **Property 13: The walk always has three steps and footprints follow the available points** (Validates: 2.5, 2.6, 2.9)
    - **Property 14: Fog thins but stays visible** (Validates: 2.7)
    - **Property 15: Hand print plan** (Validates: 3.4)
    - **Property 16: Lightning plan** (Validates: 10.2, 10.3)
    - **Property 18: Helper and line are drawn from the allowed sets** (600 seeded draws) (Validates: 8.2, 8.3)

  - [x] 2.8 Implement `RoadSfx`
    - `lib/game/road_sfx.dart`: `play`, `playAndWait`, `stopAll`, `dispose`; injectable backend and stop; listens to `AudioState` and calls `stopAll()` (and `VoiceService.instance.stop`) when sound goes off
    - No change to `AudioService` or `VoiceService`
    - _Requirements: 2.11, 3.8, 11.3, 11.4_

  - [x] 2.9 Write the property test for sound gating
    - File: `test/game/road_sfx_prop_test.dart`
    - **Property 17: Sound gating** (fake backend; no play while off, one stop per on-to-off toggle, path `assets/audio/<name>.mp3`)
    - **Validates: Requirements 2.11, 11.3, 11.4**

  - [x] 2.10 Extend `PathChoice` for the shortcut
    - `lib/game/path_choice.dart`: phase `helping`, result `openedShortcut`, methods `holdForHelpers()` and `openShortcut({bool yagaOnly})`; during `helping` all taps are `ignored`; with `yagaOnly` the Wizard sign and the centre pumpkin are `ignored`
    - Existing methods, results and tests are untouched
    - _Requirements: 8.4, 8.5, 8.6, 10.8, 10.9_

  - [x] 2.11 Write the property test for the shortcut
    - File: `test/game/path_choice_shortcut_prop_test.dart` (the existing `path_choice_prop_test.dart` stays)
    - **Property 19: Shortcut gating at the crossroads**
    - **Validates: Requirements 8.4, 8.5, 8.6, 10.8, 10.9**

- [x] 3. Checkpoint - logic layer
  - Run `flutter analyze` and `flutter test`. Ensure all tests pass, ask the user if questions arise.

- [x] 4. Widgets
  - [x] 4.1 Glow prints, ripple centre
    - `lib/widgets/glow_prints.dart`: public `paintGlowBoot` (moved from the intro `_drawBoot`, same code and output), `paintGlowHand`, `GlowPrintsPainter`
    - `lib/screens/intro_screen.dart`: `_FootprintsPainter` calls `paintGlowBoot`; nothing else changes
    - `lib/widgets/intro_effects.dart`: `DropRipples` gets an optional `Offset centre` (default `kVanishPoint`); the intro call site is unchanged
    - Existing intro tests must still pass
    - _Requirements: 2.6, 3.4, 5.1_

  - [x] 4.2 Fog and flash widgets
    - `lib/widgets/road_fog.dart`: `RoadFog` with at least 2 (design: 3) code-drawn swaying layers, one `AnimationController`, wrapped in `IgnorePointer`, opacity set by the caller
    - `lib/widgets/road_flash.dart`: full-screen black/white flash and darkness fade, `IgnorePointer`
    - _Requirements: 2.2, 2.3, 2.4, 2.7, 2.8, 3.1, 7.1_

  - [x] 4.3 Spider, ghost crossing, spell prompt
    - `lib/widgets/code_spider.dart`: `CodeSpider`, body plus eight legs animated with `sin`, legs always moving
    - `lib/widgets/ghost_cross.dart`: `GhostCross`, edge to edge using `kGhostFrames`, removes itself when it has left the screen
    - `lib/widgets/spell_prompt.dart`: `SpellPrompt`, frosted tappable bubble with a gentle pulse, no auto-close; a first-tap guard object that fires once
    - _Requirements: 3.5, 4.3, 5.5, 5.6, 5.7_

  - [x] 4.4 Rope stage
    - `lib/widgets/rope_stage.dart`: three ropes, creatures (spider, `creature_bat.webp`, `creature_ghost.webp` with `errorBuilder` to `PlaceholderWidget`), one `Ticker` for all bodies, `Listener` hit boxes at least 44 px wide, tap versus drag by `tapTolerance`, `rope_climb` on a failed pull
    - Creatures appear one after another with `creature_squeak` and a "Pull me!" bubble entry (text from `YagaRoadTexts`, no voice); rope-to-creature shuffle per round from the injected `Random`
    - Candle timer widget wiring (`CandleTimer` unchanged), timeout calls `RopeRound.timeout()`
    - _Requirements: 4.1, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 4.10, 4.11, 4.12, 1.9_

  - [x] 4.5 Hut glade
    - `lib/widgets/hut_glade.dart`: `hut_wait` loop, 300 ms crossfade into `hut_turn`, stays on the last frame, pulsing door glow with a tap target of at least 44 px mapped with `CoverMapper`, spell tap guard (starts once, waits for the `hut_turn` preload, then starts `hut_stomp` with the first frame)
    - Uses `decodableFrames`; placeholder when no frame can be decoded
    - _Requirements: 5.2, 5.6, 5.7, 5.8, 5.9, 5.10, 5.11, 1.9_

  - [x] 4.6 Wizard view and lightning
    - `lib/widgets/lightning_painter.dart`: seeded branching bolt, `Canvas.drawPath` only
    - `lib/widgets/wizard_view.dart`: `wizard_road_bg.webp` (placeholder on error), balcony life, the three buttons (each at least 44x44, `Wrap` in the upper third, `Column` on narrow screens, texts from `YagaRoadTexts`), a busy flag that ignores further taps, lightning with darkening, shake of at most 12 px that returns to zero, whirl and flash
    - _Requirements: 9.1, 9.2, 9.4, 9.8, 10.2, 10.3, 10.4, 1.9_

  - [x] 4.7 Hut interior and `YagaHutScreen`
    - `lib/widgets/hut_inside_effects.dart`: fire, steam, lantern glow, at most 30 particles in total, one `AnimationController`
    - `lib/screens/yaga_hut_screen.dart`: `yaga_hut_inside.webp` with `BoxFit.cover` and the alignment from `hut.focusX`, slow pan between `windowX` and `fireX` on portrait layouts (`pan.enabled`), dark `ColoredBox` on image error (never a yellow square), apprentice bubble `road_apprentice_inside` with `apprentice_oh`, `TopBar(bookButton: BookButton())`, no further dialogue, no auto navigation, no placeholder boxes
    - Delete `lib/screens/yaga_placeholder_screen.dart` only in task 6.4, after the router no longer uses it
    - _Requirements: 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 6.8, 11.6_

  - [x] 4.8 Write property tests for the spell tap and the Wizard buttons
    - File: `test/widgets/spell_prompt_prop_test.dart`
    - **Property 20: The spell tap starts the turn once** (any number of taps, any interleaving with the preload completing) (Validates: 5.6, 5.7, 5.8)
    - **Property 21: Wizard buttons act once** (Validates: 9.5, 9.6, 9.7, 9.8)

- [x] 5. Checkpoint - widgets
  - Run `flutter analyze` and `flutter test`. Ensure all tests pass, ask the user if questions arise.

- [x] 6. Screens and wiring
  - [x] 6.1 `YagaRoadScreen`: loading, walk and dark stages
    - `lib/screens/yaga_road_screen.dart`: `YagaRoadScreen`, `YagaRoadArgs { startAtRopes }`, `RoadExit` enum, `RoadStage`, layer stack from the design (background, code layers, ropes/glade, `BubbleStage`, flash, `TopBar` last)
    - Config load; on failure show a short loading state and `Navigator.pop` within 2 s without touching saved progress
    - Walk: 1000 ms fade-in, framing by `road.focus[layout]`, fog at `startOpacity`, three steps at the configured times with `footsteps` (cut at `footstepsStopMs`), footprints, camera motion, fog thinning
    - Dark: `candle_out` with the 0.8 s fade, `creak` then `wind_howl`, apprentice bubble (`road_apprentice_dark`, `speaker: 'player'`), hand prints one by one, ghost crossing with `ghost_whoosh` then `laugh_ghost_echo`, background preload of `hut_wait`, loading state until loaded
    - Timers run with the same order and pacing when sound is off; every async step checks `mounted`; `dispose` cancels timers, stops sounds
    - _Requirements: 1.1, 1.3, 1.7, 1.9, 2.1, 2.2, 2.4, 2.5, 2.6, 2.7, 2.9, 2.10, 2.11, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 11.1, 11.2, 11.5, 11.7_

  - [x] 6.2 `YagaRoadScreen`: ropes, glade and wrong-pull stages
    - Ropes stage with `RopeRound`, `RopeStage`, candle timer, `avoid:` rectangles for bubbles, timeout restart with `rope_climb` and `wind_howl`, start directly here when `startAtRopes`
    - Right pull: `drop_ripple`, `DropRipples` with `centre`, fog removed, glade, `laugh_witch_cackle` then `apprentice_hm` line (`road_apprentice_hut`) then `SpellPrompt`, `hut_turn` preload, image cache raised to `glade.imageCacheMiB` and restored on dispose, door tap with `creak`, fade, `pushReplacementNamed(Routes.yagaHut)`
    - Wrong pull: candle stops, `spell_wrong` then `wrong_path_laugh`, flash to black in `flashMs`, deduction, further pulls ignored, `chooseWrongOutcome()`; `crossroads` pops with `RoadExit.wrongBack`
    - `dispose` evicts `hut_wait` and `hut_turn` frames and stops all sounds
    - _Requirements: 4.1, 4.10, 4.12, 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.9, 5.10, 5.11, 5.13, 5.14, 6.1, 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 8.1, 11.2_

  - [x] 6.3 `YagaRoadScreen`: Wizard's road and anger
    - `wizardRoad` outcome shows `WizardView` with `apprentice_hm` line (`road_apprentice_wizard`), then the three buttons
    - "Back to Baba Yaga": new round, points unchanged. "Back to the crossroads": pop with `RoadExit.wrongBack`, points unchanged. "Go on to the Wizard": Wizard bubble with speaker 'wizard' at the balcony anchor (`wizard_angry`, blue rim); its voice (`voice_wizard.mp3` via `VoiceService`) plays once at typing start and obeys the sound toggle; the lightning plan with `thunder` per strike starts only after the bubble is done (no thunder when sound is off), then shake, whirl, `wizardAngerDone()` (one deduction) at the whirl start, fade, pop with `RoadExit.wizardAnger`
    - _Requirements: 9.1, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 10.1, 10.2, 10.3, 10.4, 10.5, 10.10, 11.1, 11.2_

  - [x] 6.4 Router, hut route and cleanup
    - `lib/main.dart`: add `Routes.yagaHut`; build `Routes.yaga` and `Routes.yagaHut` in `onGenerateRoute` with a 500 ms `FadeRoute`; pass `YagaRoadArgs`; remove the placeholder import and map entry
    - Delete `lib/screens/yaga_placeholder_screen.dart`; remove `yaga.coming_soon` from `assets/data/dialogue.json` and `lib/data/dialogue_fallbacks.dart` (keep `placeholder.back_button`)
    - Add the four `lineSounds` entries (`road_apprentice_dark`, `road_apprentice_hut`, `road_apprentice_inside`, `road_apprentice_wizard`) to `assets/data/dialogue.json`
    - Add the `voices.wizard` entry `{ "start": "voice_wizard" }` to `assets/data/dialogue.json` (same shape as `yaga`)
    - Confirm no file under `lib/` or `test/` still mentions `YagaPlaceholderScreen`
    - _Requirements: 1.1, 1.5, 6.1, 6.7, 11.1, 11.2_

  - [x] 6.5 Crossroads return
    - `lib/screens/crossroads_screen.dart`: `_openRoute` receives the `RoadExit`; `_runReturn(exit)` as in the design (`holdForHelpers`, helper and line by `pickOne` from `YagaRoadConfig.lastGood`, skip the bubble when no lines, `openShortcut(yagaOnly: exit == wizardAnger)`, glow stays until tap or leaving); `_sayText(speaker, text, lineKey)` for texts that are not in `StoryData`
    - After `wizardAnger`: Dragon line `dragon_anger`, then Forest Keeper line `keeper_anger`, then only the Baba Yaga sign glows
    - Tap on the glowing sign opens `Routes.yaga` with `YagaRoadArgs(startAtRopes: true)`, skipping the clip
    - Existing crossroads behaviour and tests stay unchanged
    - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 9.6, 10.6, 10.7, 10.8, 10.9_

  - [x] 6.6 Debug jump on the title screen
    - `lib/screens/title_screen.dart`: second icon `debug_jump_yaga_road` inside the same `if (kDebugMode)`, opens `Routes.yaga` with `YagaRoadArgs(startAtRopes: true)`
    - _Requirements: 1.8_

- [x] 7. Tests for requirements 13 and 14
  - [x] 7.1 Widget test: ropes, right pull, short tap and wrong pull
    - File: `test/widgets/yaga_road_ropes_test.dart` (own `MaterialApp` with `onGenerateRoute`, silent voice backend, fake `RoadSfx`, injected `Random` and `YagaRoadConfig`)
    - Drag the right creature by exactly `pullDistance * height` -> glade opens; by that minus 1 logical pixel -> stays closed
    - Tap each creature once (under 200 ms, movement under 1 px) -> points, round and visible screen unchanged
    - Wrong pull of at least the pull distance -> points down by exactly 1, never below 0 (also start at 0), no glade, next screen is the crossroads or the Wizard view
    - _Requirements: 13.1, 13.2, 13.7, 13.8_

  - [x] 7.2 Widget test: Wizard buttons
    - File: `test/widgets/yaga_road_wizard_test.dart`, starts in the Wizard view
    - "Go on to the Wizard" -> points down by exactly 1 more, ends at the crossroads with both helper lines shown; "Back to the crossroads" -> crossroads, points unchanged; "Back to Baba Yaga" -> ropes, points unchanged
    - Each button is at least 44x44 at 1280x800 and 360x640 (`setSurfaceSize`)
    - Wizard voice: with a fake voice backend, `voice_wizard.mp3` plays exactly once when the Wizard bubble starts typing; with sound off nothing plays; thunder starts only after the bubble is done
    - Small data check: `voices.wizard.start` in `assets/data/dialogue.json` is `voice_wizard` and `assets/audio/voice_wizard.mp3` exists
    - _Requirements: 13.3, 9.4, 11.1, 11.2, 11.7_

  - [x] 7.3 Widget test: hut door and hut screen
    - File: `test/widgets/yaga_hut_test.dart`
    - Tap the door -> `YagaHutScreen`, an `Image` with asset `yaga_hut_inside.webp`, zero `PlaceholderWidget`, no "coming soon" text, no automatic navigation after the bubble
    - _Requirements: 13.4, 6.2, 6.7, 6.8_

  - [x] 7.4 Widget test: the walk
    - File: `test/widgets/yaga_road_walk_test.dart`
    - 3 steps, 3 footprints, fog still present after step 3, fog passes taps through, Top bar above the fog, no controls at the bottom, sound off still shows steps and footprints
    - _Requirements: 2.2, 2.5, 2.6, 2.7, 2.8, 2.11, 11.5_

  - [x] 7.5 Widget test: crossroads return
    - File: `test/widgets/yaga_road_return_test.dart`
    - After `RoadExit.wrongBack`: one helper bubble with one allowed line, the Baba Yaga sign glows only after the bubble, a tap opens `Routes.yaga` with `startAtRopes`; with no config lines the sign glows at once; after `wizardAnger` the Wizard sign does nothing
    - _Requirements: 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 10.8, 10.9_

  - [x] 7.6 Repository checks test
    - File: `test/widgets/yaga_no_placeholder_test.dart` (reads files with `dart:io`)
    - No source file under `lib/` or `test/` contains `YagaPlaceholderScreen`; `pubspec.yaml` lists `assets/images/yaga_road/`, keeps the SDK constraint `>=3.1.5 <4.0.0` and has no new package; no Cyrillic in `lib/`, `test/`, `assets/data/`, `devpost/`
    - _Requirements: 1.4, 1.5, 14.4, 14.5_

  - [x] 7.7 Widget test: debug jump
    - File: `test/widgets/yaga_debug_jump_test.dart`
    - `debug_jump_yaga_road` exists in debug mode and opens the Yaga road at the ropes stage
    - _Requirements: 1.8_

- [x] 8. Build log
  - [x] 8.1 Add the build-log entry
    - `devpost/build-log.md`: one new English entry dated 10 November, plain facts, at most 200 words, mentioning all eight topics: (a) the road to Baba Yaga with fog and darkness drawn in code, (b) glowing hand prints, (c) three creatures on ropes pulled with a drag gesture and a candle timer, (d) the random right creature, (e) the hut walking and turning, made from the author's images animated in Canva with frames matched in brightness, (f) sounds made in code (wind, creaks, squeaks, chicken-leg steps, thunder), (g) wrong turns back to the crossroads, (h) wrong turns onto the Wizard's road
    - Earlier entries stay unchanged; no Cyrillic
    - _Requirements: 14.1, 14.2, 14.5_

- [x] 9. Final checkpoint
  - Run `flutter analyze` (zero errors) and `flutter test` (zero failing). Ensure all tests pass, ask the user if questions arise.
  - Do not commit and do not push; leave all changes in the working tree for the author. List any missing pictures or sounds in the final notes.
  - _Requirements: 13.7, 14.3, 14.6_

- [x] 10. Polish after the author's second playthrough (11 Nov)
  - [x] 10.1 Help on the ropes after wrong pulls in a row: `lib/game/rope_hint.dart` (`ropeHintLevel`, `hintedRope`, `RopeHintTracker`), `AssistCfg` (`ropes.assist` in `yaga_road.json`: `softAfter` 2, `strongAfter` 4, `softGlow`, `strongGlow`, `pulseSec`, `wiggleMs`, `wiggleDeg`), and in `RopeStage` the warm glow behind the right creature, one extra wiggle when it appears and a sparkle on its "Pull me!" bubble (pulsing glow from the strong threshold). The random choice is unchanged. The counter is reset by a right pull and by `TitleScreen`.
    - _Requirements: 4.13, 4.14, 4.15_
  - [x] 10.2 Tests: Property 22 in `test/game/rope_hint_prop_test.dart` (no hint before 2 wrong pulls in a row, the hint always marks the right creature, the counter resets after a right pull); widget test `test/widgets/yaga_rope_assist_test.dart`; the config round trip test covers `ropes.assist` and `wizardRoad.bats`.
    - _Requirements: 4.13, 4.14, 4.15, 12.7_
  - [x] 10.3 Balcony bats on the Wizard's road view: `BalconyBats` (`bat_fly_side.webp`, mirrored by direction, gentle flap) replaces the code-drawn `BalconyLifePainter`; numbers in `wizardRoad.bats` (`BalconyBatsCfg`). The lantern glow stays removed.
    - _Requirements: 9.1_
  - [x] 10.4 Specs updated; `flutter analyze` 0 issues, full `flutter test` run once at the end.
## Notes

- Test sub-tasks are NOT marked optional in this plan, because the author asked for the tests of requirements 12 to 14 and `flutter test` must pass at the end.
- Each property test references its property number from the design and the requirement clauses it checks.
- Tasks that edit the same file are in different waves (`yaga_road_screen.dart`: 6.1, 6.2, 6.3).
- No task commits or pushes.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2", "2.2", "2.4", "2.8", "2.10", "4.1"] },
    { "id": 2, "tasks": ["1.3", "2.1", "2.3", "2.5", "2.6", "2.9", "2.11", "4.2", "4.3"] },
    { "id": 3, "tasks": ["2.7", "4.4", "4.5", "4.6", "4.7"] },
    { "id": 4, "tasks": ["4.8", "6.1"] },
    { "id": 5, "tasks": ["6.2", "6.4", "6.5", "6.6"] },
    { "id": 6, "tasks": ["6.3"] },
    { "id": 7, "tasks": ["7.1", "7.2", "7.3", "7.4", "7.5", "7.6", "7.7", "8.1"] },
    { "id": 8, "tasks": ["10.1", "10.3"] },
    { "id": 9, "tasks": ["10.2", "10.4"] }
  ]
}
```
