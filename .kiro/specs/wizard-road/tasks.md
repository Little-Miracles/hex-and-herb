# Implementation Plan: wizard-road
## Change of 12 November (evening): fixed gates
- [x] G.1 `GateDestination`, `kDefaultGateMap`, `isValidGateMap`; `RoundLogic` without `Random`; `outcome` instead of `chooseOutcome`
- [x] G.2 `YagaTrip.misses`; `RoundLogic.starHintOn`
- [x] G.3 Config: `gates`, `starSpace.hintAfterMisses`, texts `gates_clue`, `exit_*`; the test generator repairs the mapping
- [x] G.4 `StarLayout` clue line; `GateStage` clue and hinted Star gate
- [x] G.5 Laboratory door button, `ExitQuestion`
- [x] G.6 Tests updated: the uniform-window properties are replaced by the fixed mapping; `seedFor` is gone

## Change of 12 November: the new order of the road

- [x] N.1 `lib/game/wizard_road_order.dart`: stages, `kWizardStageOrder`, `castleVisibleIn`, `doorTappable`
- [x] N.2 `CastleVeil` (opaque body, clouds, spiral stars; `pull` and `blow`)
- [x] N.3 `DoorGlow` / `BlinkingDoor` extracted from the hut glade and reused
- [x] N.4 Config: `tower.veil`, `tower.face`, `tower.door`, `tower.pullMs`, `tower.revealMs`; footprints along the road; greeting "Read the spell"
- [x] N.5 `WizardRoadScreen`: veil → footprints → pull → gates → castle opens → cards → right words → door → lab; bubble face size; `startAtCastle`; debug button `debug_jump_wizard_castle`
- [x] N.6 Tests: order pinned, castle hidden before the right gate (pixels), door only after the right words, full right-gate flow, debug jump; gates and glow tests continue through the door


## Overview

Build the Wizard's road in small, commit-sized steps: data file and config parser first, then the UI-free game logic (each with its property test right after it), then the widgets, then the two screens and the wiring into the router and the crossroads, then the widget tests and the final analyze/test run.

Rules for every task (from the workspace steering and the author's request):

- Dart 3.1 only, SDK constraint `>=3.1.5 <4.0.0` unchanged, **no new package**.
- **Commit after each finished task** with a short English message (the suggested message is the last bullet of each task). Stage only the files of that task (`git add <files>`, never `git add .`). **Never push.** When tasks of one wave run in parallel, each commits only its own files.
- Player-facing texts are copied word for word into `assets/data/scenes/wizard_road.json` (key `texts`, `helperLines`), with the same punctuation and the `—`, `…`, `‹ ›` characters. Widgets never hold these texts or any file name, position, timing or count. A missing text shows `TODO: text from author`. Never write, shorten or paraphrase a text.
- All text, comments, asset names and commit messages are English. No Cyrillic anywhere.
- Property tests use the project's `propTest` and `Gen` from `test/helpers/prop_test.dart`. Each carries the comment `// Feature: wizard-road, Property N: <text>`. Failures must print the seed (via `propTest`).
- The Yaga road, including its Wizard's road view, stays unchanged. All `yaga_*` and path choice tests must stay green without edits.
- If an image is missing, use the labeled `PlaceholderWidget` and list it in the task notes. Do not draw or redraw the author's art. The star space and both mists are code-drawn, so no picture is expected to be missing.
- Lab and tower anchors in the JSON are starting guesses; list in the final notes that the author must set the real candle, pumpkin, cauldron and moonbeam spots.

## Tasks

- [x] 1. Data file and configuration
  - [x] 1.1 Add the asset folder entry and `assets/data/scenes/wizard_road.json`
    - Add `assets/images/wizard_road/` to `pubspec.yaml` (no package, no SDK change)
    - Write `wizard_road.json` with the structure and starting values from the design (`tower`, `starSpace`, `hold`, `open`, `wrong`, `lab`, `yagaKick`, `helperLines`, `sounds`, `texts`)
    - Copy every text word for word: the 14 `texts` keys and the `helperLines` (`wrongGate` 3 lines, `yagaKick` 2 lines)
    - Check that the files named in the JSON exist (`wizard_road_bg.webp`, `wizard_greet.webp`, `yaga_angry.webp`, `wizard_lab_inside.webp`, `yaga_hut_inside.webp`, `creature_bat.webp`, the sounds); list any missing picture in the task notes
    - _Requirements: 1.3, 1.4, 1.5, 1.8_
    - Commit: `Add wizard road scene data file`

  - [x] 1.2 Implement `WizardRoadConfig` and `WizardRoadTexts`
    - `lib/data/wizard_road_config.dart`: immutable classes, collecting parser `parse(String)` / `fromJson(Map)` returning `WizardRoadParseResult { config, issues }` that never throws, `ConfigIssue(field, kind)` with `missing` / `invalid` / `notJson`, printer `toJson` / `toJsonString`, `==` and `hashCode` through `jsonEncode(toJson())`, static `lastGood` (replaced only on success), `load()`
    - One rule table `kWizardRules` (path with `[]` for list indices -> type and range) and the cross-field rules from the design (counts 2..3 / 10..20 / 5..12, `min <= max` pairs, `animatedItems <= 60`, kick segments total <= 3000 and `joltMs <= 400`, `joltPx` 1..40, hold step in whole milliseconds, `appear.gapMs * 2 + appear.fadeMs <= 1000`, `flashMs` 400..700, `open.flashMs` 600, exactly three gates with three layouts of three `xs`)
    - Texts: a missing key becomes `TODO: text from author` and is not an issue; present texts are kept character for character; a non-string text is `invalid`
    - `lib/data/wizard_road_texts.dart`: `resolve(key, {config})` returns the exact text or `TODO: text from author`
    - _Requirements: 1.3, 1.4, 1.8, 1.10, 14.1, 14.2, 14.3, 14.4, 14.6, 14.7_
    - Commit: `Add wizard road config parser and texts`

  - [x] 1.3 Write property tests for the config and the texts
    - File: `test/data/wizard_road_config_prop_test.dart`, generator and mutator in `test/helpers/wizard_config_gen.dart` (both driven by `kWizardRules`)
    - **Property 12: Configuration round trip** (at least 100 generated valid configs; `lastGood` replaced) (Validates: 1.8, 14.1, 14.4, 14.5, 14.6, 15.9)
    - **Property 13: Every offending field is named** (`missing` vs `invalid`; `lastGood` unchanged) (Validates: 1.3, 14.2)
    - **Property 14: Unreadable content is reported as such** (exactly one `notJson` issue) (Validates: 14.3)
    - **Property 15: Text fidelity and the TODO marker** (Validates: 14.6, 14.7)
    - Also one example test that loads the real `assets/data/scenes/wizard_road.json` and parses without issues
    - _Requirements: 1.3, 1.8, 14.1, 14.2, 14.3, 14.4, 14.5, 14.6, 14.7, 15.9, 15.10_
    - Commit: `Test wizard road config properties`

- [x] 2. Game logic without UI
  - [x] 2.1 Implement `RoundLogic`
    - `lib/game/round_logic.dart`: `Gate`, `GatePhase`, `HoldEvent`, `GateOutcome`, `RoundLogic` (`startRound`, `press`, `tick`, `release`, `cancelHold`, `timeout`, `chooseOutcome`, counters), plus `gateBrightness` and `holdGlowRadius`
    - Uses `PointsLedger` from `rope_round.dart`; injectable `Random` and `forcedOutcome`; no timer inside (the screen feeds elapsed milliseconds)
    - _Requirements: 4.8, 4.9, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8, 5.9, 5.10, 5.11, 6.3, 6.4, 6.6, 10.2, 10.3, 10.4, 10.5, 10.6_
    - Commit: `Add round logic for the gate windows`

  - [x] 2.2 Write property tests for `RoundLogic`
    - File: `test/game/round_logic_prop_test.dart`
    - **Property 1: The Right_Window is uniform over Rounds** (20 seeds x 3,000 Rounds, share 28% to 39%, every gate wins in every window of 100 Rounds) (Validates: 4.8, 15.5)
    - **Property 2: Each Round has exactly one Right_Window, chosen independently** (Validates: 4.8, 4.9, 6.3)
    - **Property 3: Hold progress follows time in steps** (Validates: 5.2, 5.3, 5.5, 5.6)
    - **Property 4: Release and cancel reset the hold and nothing else** (Validates: 5.7, 5.8, 5.9)
    - **Property 5: Timeout reshuffles and never costs points** (Validates: 5.11, 6.3, 6.4, 6.6)
    - **Property 6: A finished Round is closed** (Validates: 5.10, 10.6)
    - **Property 7: A wrong hold costs exactly one point and never goes below zero** (series of 1 to 50 wrong windows, at least 100 series) (Validates: 10.2, 10.3, 10.4, 15.7)
    - **Property 8: The wrong outcome is drawn once and is fair** (400 seeded draws, each 40% to 60%) (Validates: 10.5, 15.8)
    - **Property 9: Light and glow only grow with the percent** (Validates: 5.4)
    - Also the R15.6 test: at least 100 generated hold, release and cancel sequences; the percent only rises in steps of 10 while held, never exceeds 100, and is 0 after a release or cancel before 100 (Validates: 15.6)
    - Add `MemoryLedger` use from the existing `test/helpers/`
    - _Requirements: 4.8, 4.9, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8, 5.9, 5.10, 5.11, 6.3, 6.4, 6.6, 10.2, 10.3, 10.4, 10.5, 10.6, 15.5, 15.6, 15.7, 15.8, 15.10_
    - Commit: `Test round logic properties`

  - [x] 2.3 Implement `TowerSpellChoice`
    - `lib/game/tower_spell_choice.dart`: `TowerCard`, `TowerTap`, `TowerSpellChoice` (shuffled `order`, `wobbling`, `done`, `rightTaps`, `tap`, `wobbleEnded`); no ledger, so a card can never change points
    - _Requirements: 2.5, 2.6, 2.8, 2.9, 3.1_
    - Commit: `Add tower spell card choice logic`

  - [x] 2.4 Write the property test for `TowerSpellChoice`
    - File: `test/game/tower_spell_choice_prop_test.dart`
    - **Property 10: The tower spell choice** (Validates: 2.6, 2.8, 2.9, 3.1)
    - _Requirements: 2.6, 2.8, 2.9, 3.1_
    - Commit: `Test tower spell choice property`

  - [x] 2.5 Implement `StarLayout`
    - `lib/game/star_layout.dart`: `StarLayoutResult` and `StarLayout.compute` (gates, hold areas of at least 44 x 44, words, hint block, candle) with one uniform shrink so gates and words fit between the top inset and the hint; uses `StarLayoutCfg` from the config
    - _Requirements: 4.10, 4.11, 5.1, 13.3_
    - Commit: `Add star space layout`

  - [x] 2.6 Write the property test for `StarLayout`
    - File: `test/game/star_layout_prop_test.dart`
    - **Property 11: The star layout always fits** (aspect 9:19.5 to 19.5:9, height 320 to 1200, plus 360x640 and 1280x800 as fixed cases) (Validates: 4.10, 5.1)
    - _Requirements: 4.10, 5.1_
    - Commit: `Test star layout property`

  - [x] 2.7 Implement `KickTimeline` and `joltOffset`
    - `lib/game/kick_plan.dart`: `KickSegment`, `KickTimeline.make(random, cfg)` with consecutive segments tilt, thump, jolt, bonk, tumble, `starCount` 5..8, `totalMs <= 3000`; `joltOffset(ms, joltMs, amplitudePx, seed)` exactly zero outside `0..joltMs`
    - _Requirements: 12.4, 12.5, 12.6, 12.7_
    - Commit: `Add Yaga kick timeline`

  - [x] 2.8 Write property tests for the kick
    - File: `test/game/kick_plan_prop_test.dart`
    - **Property 18: The Yaga_Kick timeline** (Validates: 12.5)
    - **Property 19: The jolt stays inside its amplitude and ends at zero** (Validates: 12.7)
    - _Requirements: 12.5, 12.7_
    - Commit: `Test Yaga kick properties`

  - [x] 2.9 Implement the lab plans
    - `lib/game/lab_plans.dart`: `LabLifePlan.make(random, cfg)` (flame and pumpkin cycles, steam, beam sparkles, ghosts, bat, hoppers, air sparkles, `animatedItems`), `LabIntroTimeline` (`wizardOpacity`, `mistOpacity`, `bubbleStartMs`, `endMs`), `LabPan.positionAt`
    - _Requirements: 7.4, 7.5, 8.1, 8.2, 8.3, 8.4, 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.11_
    - Commit: `Add lab life, intro and pan plans`

  - [x] 2.10 Write property tests for the lab plans
    - File: `test/game/lab_plans_prop_test.dart`
    - **Property 20: The lab life stays inside its ranges and its budget** (Validates: 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.11)
    - **Property 21: The lab introduction timeline** (Validates: 8.1, 8.2, 8.3, 8.4)
    - **Property 22: The lab pan stays between its stops** (including drag clamping) (Validates: 7.4, 7.5)
    - _Requirements: 7.4, 7.5, 8.1, 8.2, 8.3, 8.4, 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.11_
    - Commit: `Test lab plan properties`

  - [x] 2.11 Implement `WizardReturnPlan`
    - `lib/game/wizard_return_plan.dart`: `WizardReturnPlan.make(random, exit, cfg)` picks `dragon_road` or `keeper_road` and one line of the exit with `pickOne`; no lines gives `(null, null)`
    - Declare `enum WizardExit { wrongGate, yagaKick }` here and re-export it from `wizard_road_screen.dart` later (`export ... show WizardExit`), so the game layer does not import a screen
    - _Requirements: 11.2, 11.5, 12.9_
    - Commit: `Add wizard return plan`

  - [x] 2.12 Write the property test for `WizardReturnPlan`
    - File: `test/game/wizard_return_plan_prop_test.dart`
    - **Property 16: The crossroads helper and line** (600 seeded draws; both helpers and every line occur; empty lines give no helper) (Validates: 11.2, 11.5, 12.9)
    - _Requirements: 11.2, 11.5, 12.9_
    - Commit: `Test wizard return plan property`

  - [x] 2.13 Extend `PathChoice` with a shortcut target
    - `lib/game/path_choice.dart`: `openShortcut({bool yagaOnly = false, String target = PathChoice.yaga})`; in shortcut mode the sign named by `target` returns `openedShortcut`; with the default target every old result is unchanged
    - _Requirements: 11.4, 11.6, 11.7, 12.10_
    - Commit: `Let the path shortcut target either sign`

  - [x] 2.14 Write the property test for the Wizard sign shortcut
    - File: `test/game/path_choice_wizard_shortcut_prop_test.dart` (existing path choice tests stay unchanged)
    - **Property 17: The Wizard sign shortcut** (Validates: 11.4, 11.6, 11.7, 12.10)
    - _Requirements: 11.4, 11.6, 11.7, 12.10_
    - Commit: `Test wizard sign shortcut property`

  - [x] 2.15 Write the property test for the cover mapping
    - File: `test/game/cover_mapping_prop_test.dart` (tests the existing `CoverMapper` and `coverPoint`; no production change)
    - **Property 23: Anchors stay on the picture** (one uniform scale, covers both dimensions, fraction to screen and back returns the same fraction) (Validates: 9.10, 13.1, 13.2)
    - _Requirements: 9.10, 13.1, 13.2_
    - Commit: `Test cover mapping property`

- [x] 3. Checkpoint - logic layer
  - Run `flutter analyze` and `flutter test`. Ensure all tests pass, ask the user if questions arise.

- [x] 4. Widgets
  - [x] 4.1 Make the balcony life painter public
    - `lib/widgets/wizard_view.dart`: rename `_BalconyLifePainter` to `BalconyLifePainter` (same code, `WizardView` uses the new name); nothing else changes
    - All existing Yaga tests must still pass
    - _Requirements: 1.13, 2.2_
    - Commit: `Make the balcony life painter reusable`

  - [x] 4.2 Mist and window flash
    - `lib/widgets/glow_mist.dart`: `GlowMist(progress, opacity)` (6 to 8 soft radial gradients, one looping clock, `IgnorePointer`) used for the Tower_Mist and the Lab_Mist; `WindowFlash` (bright blue-white radial burst)
    - _Requirements: 3.1, 3.2, 8.1_
    - Commit: `Add glow mist and window flash widgets`

  - [x] 4.3 Star space sky
    - `lib/widgets/star_space.dart`: one `CustomPaint` and one clock: gradient sky, twinkling stars from a seeded `Random`, constellations as dots joined by thin faint lines, slow wrapping drift; no picture file, no per-frame allocation
    - _Requirements: 4.1, 4.12, 13.9_
    - Commit: `Add code-drawn star space sky`

  - [x] 4.4 Gate window
    - `lib/widgets/gate_window.dart`: arch path, glowing frame, shimmering light that follows `sin(clock)`, brightness from `gateBrightness`, percent counter inside as plain `Text` ("40%"), word under the arch through the translating text widget, crack and dark states
    - _Requirements: 4.4, 4.5, 5.2, 5.4, 10.1_
    - Commit: `Add gate window widget`

  - [x] 4.5 Hint and candle block
    - `lib/widgets/hint_and_candle.dart`: hint text and `CandleTimer` in the same place and style as in `RopeStage` (hint style from `bubbleTextStyle()`, max 80% width, candle size from `ImageAnchors.wick('candle')`); `CandleTimer` unchanged
    - _Requirements: 4.6, 4.7, 4.11_
    - Commit: `Add hint and candle block`

  - [x] 4.6 Gate stage with hold handling
    - `lib/widgets/gate_stage.dart`: three `GateWindow`s placed by `StarLayout`, appear one after another (`gapMs`, `fadeMs`), `Listener` per hold area, one `Ticker` feeding `RoundLogic.tick`, `HoldGlow` under the pointer that grows with the percent and fades out on release, cancel when the pointer leaves the area, flicker-out and reshuffle animation, callbacks for `completedRight`, `completedWrong` and early release (hint bubble request)
    - _Requirements: 4.3, 4.4, 5.1, 5.2, 5.3, 5.4, 5.6, 5.7, 5.8, 5.9, 5.10, 5.11, 5.12, 6.1, 6.2, 6.3, 6.6_
    - Commit: `Add gate stage with hold to open`

  - [x] 4.7 Tower cards
    - `lib/widgets/tower_cards.dart`: four `SpellPrompt` cards in a `FittedBox(scaleDown)` column, order from `TowerSpellChoice.order`, wobble with a `TweenSequence` of `wobbleMs` and `wobblePx`, full text without truncation, taps closed while wobbling
    - _Requirements: 2.4, 2.5, 2.6, 2.7, 2.8, 2.9_
    - Commit: `Add tower spell cards widget`

  - [x] 4.8 Lab life
    - `lib/widgets/lab_life.dart`: candles, blue flames, green steam, moonbeam with sparkles, jack-o'-lantern glow, ghosts (`kGhostFrames`), bat (`creature_bat.webp`), hopping pumpkins, air sparkles; one `AnimationController`, all inside `IgnorePointer`, positions through `coverPoint` with the current pan alignment, items whose picture fails are skipped silently, stops with `TickerMode`
    - _Requirements: 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 9.10, 9.11, 9.12, 9.13_
    - Commit: `Add lab life widget`

  - [x] 4.9 Yaga kick view
    - `lib/widgets/yaga_kick_view.dart`: hut picture fade-in, Baba Yaga walk-in with bounce, tilt-and-lunge, `joltOffset`, "BONK!" burst with 5 to 8 spinning flat `Path` stars, tumble to the right; one controller, `KickTimeline`, no sparkles, lightning or glow; placeholders at the same spot and size for failed pictures; no tap handler
    - _Requirements: 12.1, 12.2, 12.4, 12.5, 12.6, 12.7, 12.11, 12.12, 12.14_
    - Commit: `Add Yaga kick view`

- [x] 5. Checkpoint - widgets
  - Run `flutter analyze` and `flutter test`. Ensure all tests pass, ask the user if questions arise.

- [x] 6. Screens and wiring
  - [x] 6.1 `WizardRoadScreen`: loading, config failure and tower stage
    - `lib/screens/wizard_road_screen.dart`: `WizardRoadScreen`, `WizardRoadArgs { startAtStarSpace }`, `WizardStage`, re-export of `WizardExit`, layer stack from the design (black base, stage layers, `BubbleStage`, `RoadFlash` overlays, loading state, `TopBar(bookButton: BookButton())` last), test hooks `config` / `random` / `sfx` / `ledger`
    - Add `Routes.wizardLab = '/wizard-lab'` to `main.dart` (builders come in 6.7)
    - Config load; on failure show a short loading state and `Navigator.pop` within 2 s without touching saved progress
    - Tower: fade-in of `wizard_road_bg.webp` with nothing else until done, `BalconyLifePainter` without lightning, Wizard bubble at the balcony (`voice_wizard` once), four `TowerCards` after `cardsDelayMs`, wrong card plays `spell_wrong` once and wobbles, no points change
    - Timers in a `Set<Timer>` cancelled in `dispose`; every async step checks `mounted`; `dispose` stops sounds
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.9, 1.10, 1.12, 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7, 2.8, 2.9, 2.10, 13.1, 13.2, 13.3, 13.4, 13.8, 13.11_
    - Commit: `Add wizard road screen with the tower stage`

  - [x] 6.2 `WizardRoadScreen`: right card, mist, footprints and camera slide
    - Right card: `veil_shimmer`, `WindowFlash` for `flashMs`, `GlowMist` that stays (optional `tower.mist.image` with placeholder), cards hidden, Apprentice bubble (`lineKey: 'wizard_road_vanished'`, at least 5 s unless tapped)
    - Footprints with `GlowPrintsPainter` one by one from the layout points with `footsteps` (stopped at the last print), taps ignored, camera slide of `cameraSlideMs` into the star space; `_starSpaceEntered` guard so it is entered once; same pace with sound off
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9, 3.10_
    - Commit: `Add vanishing wizard and footprints to the road`

  - [x] 6.3 `WizardRoadScreen`: star space stage
    - `StartAtStarSpace` entry (skips tower and footprints), `StarSpace`, `GateStage`, `HintAndCandle` with `candleSeconds`, `academy_chimes` once and cut after `chimesPlayMs`, `RoundLogic` fed by the stage, timeout with `wind_howl`, flicker-out, reshuffle and candle restart, hold hint bubble ("Hold until 100%!") with `avoid:` rectangles, preload of the lab picture and Wizard sprite while the player holds gates
    - _Requirements: 4.1, 4.2, 4.3, 4.5, 4.6, 4.7, 4.9, 4.10, 4.11, 5.7, 5.10, 5.11, 5.12, 6.1, 6.2, 6.3, 6.4, 6.5, 6.6_
    - Commit: `Add star space stage with three gates`

  - [x] 6.4 `WizardRoadScreen`: gate outcomes
    - Right gate: candle stops, input closed, window opens wide, `veil_shimmer`, white `RoadFlash` of `open.flashMs` (replaced by the coloured gate light in 10.3), `pushReplacementNamed(Routes.wizardLab)` with a `FadeRoute` of `open.fadeMs`, loading indicator for at most `preloadMaxMs`
    - Wrong gate: `spell_wrong`, crack for `crackMs`, dark for `darkMs`, black flash for `blackFlashMs`, `-1` through the ledger (nothing animated at 0 points), presses ignored, `chooseOutcome()`; `crossroads` pops with `WizardExit.wrongGate`; `yaga` enters the Yaga outcome stage (wired in 6.5)
    - _Requirements: 7.1, 7.9, 10.1, 10.2, 10.3, 10.4, 10.5, 10.6, 10.7, 11.1_
    - Commit: `Add right and wrong gate outcomes`

  - [x] 6.5 `WizardRoadScreen`: Yaga outcome stage
    - Show `YagaKickView` for the `yagaOutcome` stage: `creak` once, walk-in, Baba Yaga bubble (`speaker: 'yaga'`, `laugh_witch_cackle` once) after the walk, `_kickStarted` guard so the kick runs once, thump with `hut_stomp` cut after `thumpMs`, then `Navigator.pop(context, WizardExit.yagaKick)`; taps ignored during walk and kick; same timings with sound off
    - _Requirements: 12.1, 12.2, 12.3, 12.4, 12.5, 12.8, 12.11, 12.12, 12.13, 12.14_
    - Commit: `Add Baba Yaga kick outcome to the road`

  - [x] 6.6 `WizardLabScreen`
    - `lib/screens/wizard_lab_screen.dart`: `wizard_lab_inside.webp` with `BoxFit.cover` and `Alignment(2 * pos - 1, 0)`, horizontal drag clamped to 0..1, `LabPan` auto-pan only below aspect 1.0 and stopped by the first drag, `drag_hint` that fades after `hintMs`, one placeholder and the screen stays when the picture fails, `TopBar(bookButton: BookButton())` as the only control, no automatic navigation
    - Intro with `LabIntroTimeline`: `GlowMist` on the rug, `wizard_greet.webp` fades in on `lab.wizard.anchor` (placeholder when missing), mist thins away; bubbles strictly one after the other: Wizard (`voice_wizard` once, avoid the sprite rect), then Apprentice (`lineKey: 'wizard_lab_apprentice'`, bottom centre, tail down); `LabLife` over the picture; `dispose` stops sounds and evicts the ghost frames
    - Without a usable config show a dark room with the Top_Bar only
    - _Requirements: 1.4, 1.12, 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 8.8, 8.9, 9.9, 9.12, 9.13, 13.1, 13.2, 13.3, 13.4, 13.6, 13.7, 13.8, 13.11_
    - Commit: `Add wizard laboratory screen`

  - [x] 6.7 Router, dialogue data and cleanup
    - `lib/main.dart`: build `Routes.wizard` (with `WizardRoadArgs`) and `Routes.wizardLab` in `onGenerateRoute` with `FadeRoute`; remove the `Routes.wizard` entry from `routes:` (it would shadow `onGenerateRoute`); remove the placeholder import
    - Delete `lib/screens/wizard_placeholder_screen.dart`; remove `wizard.coming_soon` from `assets/data/dialogue.json` and `lib/data/dialogue_fallbacks.dart` (keep `placeholder.back_button`)
    - Add the `lineSounds` entries `wizard_road_vanished` and `wizard_lab_apprentice` (both `apprentice_oh`); `voices` stays unchanged
    - Confirm no file under `lib/` or `test/` still mentions `WizardPlaceholderScreen`
    - _Requirements: 1.1, 1.7, 2.3, 3.4, 8.5_
    - Commit: `Route the wizard path to the new road screens`

  - [x] 6.8 Crossroads return and Wizard sign
    - `lib/screens/crossroads_screen.dart`: `_openRoute` accepts args; a `WizardExit` result calls `_runWizardReturn(exit)` (`holdForHelpers`, `WizardReturnPlan.make` with `WizardRoadConfig.lastGood`, helper line through `_sayText`, no bubble when there are no lines, then `openShortcut(target: PathChoice.wizard)`, `glow_wizard` stays until tap or leaving); a tap on the glowing `path_wizard` opens `Routes.wizard` with `WizardRoadArgs(startAtStarSpace: true)`, skipping the clip
    - The Wizard sign does nothing while the helper talks; every other crossroads behaviour and the Yaga return stay unchanged
    - _Requirements: 11.1, 11.2, 11.3, 11.4, 11.5, 11.6, 11.7, 12.8, 12.9, 12.10_
    - Commit: `Add crossroads return after a wrong gate`

  - [x] 6.9 Debug jumps on the title screen
    - `lib/screens/title_screen.dart`: two more icons inside the same `if (kDebugMode)`: `debug_jump_wizard_road` (opens `Routes.wizard` with `WizardRoadArgs(startAtStarSpace: true)`) and `debug_jump_wizard_lab` (opens `Routes.wizardLab`), each after `AudioService.instance.allowPlayback()`
    - _Requirements: 1.11_
    - Commit: `Add wizard debug jumps to the title screen`

- [x] 7. Widget and repository tests
  - [x] 7.1 Test rig and tower test
    - `test/helpers/wizard_rig.dart` (mirrors `road_rig.dart`: load config, pump at a size, record played sounds, silent voice backend, seeded `Random`, `MemoryLedger`)
    - File: `test/widgets/wizard_road_tower_test.dart` (R15.1): tower fade-in, bubble, four cards in a shuffled order with the four exact texts; wrong card wobbles 600 ms, keeps all four on screen, plays `spell_wrong` once, score unchanged; taps during the wobble do nothing; right card leads to flash, mist, Apprentice bubble, footprints, camera slide and exactly three gate windows
    - _Requirements: 2.1, 2.3, 2.4, 2.5, 2.6, 2.8, 2.9, 3.1, 3.2, 3.3, 3.4, 3.8, 15.1_
    - Commit: `Test the wizard tower stage`

  - [x] 7.2 Gates test
    - File: `test/widgets/wizard_road_gates_test.dart` (R15.2, R15.3): hold the Right_Window with `tester.startGesture` for 2.0 s opens the lab with an `Image` of `wizard_lab_inside.webp` and zero `PlaceholderWidget`; hold a gate for 1.0 s and release gives 0%, the text "Hold until 100%!", the candle still counting and no outcome screen; counter shows steps of 10; a second finger on another gate does nothing; moving off the gate cancels; timeout reshuffles; hold areas at least 44 x 44 at 1280x800 and 360x640; no overlap or cut-off at both sizes
    - _Requirements: 4.10, 5.1, 5.2, 5.3, 5.6, 5.7, 5.8, 6.1, 6.3, 7.1, 7.2, 15.2, 15.3_
    - Commit: `Test the gate windows`

  - [x] 7.3 Outcomes test
    - File: `test/widgets/wizard_road_outcomes_test.dart` (R15.4): forced `GateOutcome.yaga` ends at the crossroads with the Wizard sign glowing and no other screen of the flow on the navigation stack; forced crossroads outcome shows one helper bubble with one of the three lines, the sign glows after the bubble and a tap opens the star space directly; a wrong gate at 0 points stays at 0 and still runs the outcome; the Wizard sign does nothing while the helper talks
    - _Requirements: 10.2, 10.3, 11.1, 11.2, 11.3, 11.4, 11.6, 12.8, 12.9, 12.10, 15.4_
    - Commit: `Test wrong gate outcomes`

  - [x] 7.4 Lab test
    - File: `test/widgets/wizard_lab_test.dart`: picture, mist then Wizard fade, two bubbles in order with the recording voice backend (`voice_wizard` once, then `apprentice_oh` once, never two at once), drag clamps at both edges, hint text, auto-pan only below aspect 1.0 and stopped by the first drag, Top_Bar only, no navigation after 60 s, taps pass through the life layer, missing `wizard_lab_inside.webp` shows one placeholder and the screen stays, bubble rect never overlaps the sprite rect at the four layouts
    - _Requirements: 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 8.2, 8.4, 8.5, 8.6, 8.7, 9.9_
    - Commit: `Test the wizard laboratory`

  - [x] 7.5 Repository checks test
    - File: `test/widgets/wizard_no_placeholder_test.dart` (reads files with `dart:io`): no file under `lib/` or `test/` contains `WizardPlaceholderScreen`; `pubspec.yaml` lists `assets/images/wizard_road/`, keeps the SDK constraint `>=3.1.5 <4.0.0` and adds no package; no Cyrillic (U+0400 to U+04FF) in `lib/`, `test/`, `assets/data/`, `devpost/`, `.kiro/specs/wizard-road/`; the two screens contain none of the config file names or texts as string literals
    - _Requirements: 1.4, 1.5, 1.7, 15.12_
    - Commit: `Test wizard road repository rules`

  - [x] 7.6 Debug jump test
    - File: `test/widgets/wizard_debug_jump_test.dart`: `debug_jump_wizard_road` opens the star space; `debug_jump_wizard_lab` opens the lab
    - _Requirements: 1.11_
    - Commit: `Test wizard debug jumps`

  - [x] 7.7 Config failure test
    - File: `test/widgets/wizard_config_failure_test.dart`: a missing or broken config leads back to the previous route within 2 s, shows no scene, and leaves the saved score unchanged; the lab without a config shows a dark room with the Top_Bar and does not crash
    - _Requirements: 1.10, 14.2_
    - Commit: `Test wizard config failure`

- [x] 8. Final checkpoint
  - Run `flutter analyze` (0 issues) and `flutter test` (0 failing); confirm all `yaga_*` and path choice tests passed without edits; confirm `git status` is clean and nothing was pushed.
  - Ensure all tests pass, ask the user if questions arise.
  - List in the final notes: any missing pictures or sounds, and that the lab and tower anchors in `wizard_road.json` are starting guesses for the author to set.
  - _Requirements: 1.6, 1.13, 15.10, 15.11, 15.12_

- [x] 9. Fixes after the author's playthrough
  - [x] 9.1 Baba Yaga only once per Trip: `lib/game/yaga_trip.dart` (`YagaTrip`), `RoundLogic.chooseOutcome` returns the crossroads outcome once the hut was seen; reset in `WizardLabScreen` and `TitleScreen`. Property 30 in `test/game/yaga_trip_prop_test.dart`.
    - _Requirements: 10.5, 10.5a_
  - [x] 9.2 Baba Yaga's hit with the swing frames and the comic BAM burst: new `yagaKick` data (frames, `faceAnchor`, `bamAnchor`, `bamMs`, `popMs`, `flashes`, `rays`, `sparks`), `KickTimeline` (swing, BAM, jolt, tumble, flashes), `lib/widgets/bam_burst.dart`, `YagaKickView` rewritten, `bam` sound (0.9 s) in the sounds list, text key `bonk` now "BAM!". `yaga_angry.webp` is no longer used here. Properties 18, 28, 29 and the outcome widget test.
    - _Requirements: 12.2, 12.3, 12.5, 12.6, 12.14_
  - [x] 9.3 Two bats hang from the beam and one at a time drops and flies a loop (`BatSchedule`, `LabLife.quiet`); the code-drawn pumpkins are replaced by the `jack_01` to `jack_70` clips with floor glow, shadow, squash and stretch (`HopSchedule`, `HopPose`, `pingPongIndex`), kept out of the Wizard's area by the parser. Properties 20, 24 to 27 and the lab widget tests.
    - _Requirements: 9.6, 9.7_
  - [x] 9.4 Debug jump `debug_jump_wizard_yaga` (`WizardRoadArgs.startAtYaga`) straight to the hut outcome, with a widget test.
    - _Requirements: 1.11_
  - [x] 9.5 Final check: `flutter analyze` 0 issues, full `flutter test` run once.
- [x] 10. Polish after the author's second playthrough (11 Nov)
  - [x] 10.1 Lab bats the right way up: `bat_hang.webp` hangs by its top edge (feet up, head down, not rotated) and sways about the hook; in flight `batPose` swaps to `bat_fly_side.webp` (mirrored by direction) or `bat_fly.webp` (turning towards the viewer, below `bat.frontBelow` of the top sideways speed), wings flapping between `bat.flapMin` (0.8) and 1 at `bat.flapHz` (6); back to `bat_hang.webp` at the anchor. New `lab.life.bat` keys: `hangImage`, `flyImage`, `flySideImage`, `flyHeight`, `flapHz`, `flapMin`, `dropAt`, `landAt`, `frontBelow` (the old `image` is gone). The lab widget test checks the pictures, the mirroring, the flap range and that no bat flies over the Wizard.
    - _Requirements: 9.6_
  - [x] 10.2 Balcony bats: the code-drawn painter `BalconyLifePainter` is replaced by `BalconyBats` (`bat_fly_side.webp`, about 3% of the picture height, mirrored, gentle flap), used by the Wizard view of the Yaga road (`wizardRoad.bats` in `yaga_road.json`) and by the tower (`tower.bats` in `wizard_road.json`), both read as `BalconyBatsCfg`. `test/widgets/balcony_bats_test.dart`.
    - _Requirements: 2.2_
  - [x] 10.3 Right gate to laboratory without a white sheet: `GateLightSwell` (the gate's own colour, soft edge, sparkles, at most 70%) swells from the gate over `open.glowMs` (500); the star space and the gates stay on screen (stage `opening`), so there is no black or grey frame; the lab fades in through the light over `open.fadeMs` (700). `open.flashMs` is replaced by `glowMs`, `glowPeak`, `glowSoftEdge`, `glowSparkles`; the gate no longer whitens. The loading wait shows only a spinner. `test/widgets/wizard_gate_glow_test.dart` reads the screen pixels in 50 ms steps for each of the three gates: no frame is flat bright, flat grey or black.
    - _Requirements: 7.1, 7.9_
  - [x] 10.4 Specs updated; `flutter analyze` 0 issues, full `flutter test` run once at the end.
## Notes

- Test sub-tasks are NOT marked optional, because the author asked for the tests of requirement 15 and `flutter test` must pass at the end.
- Each property test references its property number from the design and the requirement clauses it checks.
- Tasks that edit the same file are in different waves (`wizard_road_screen.dart`: 6.1 to 6.5; `main.dart`: 6.1 and 6.7).
- Every task ends with a commit of its own files. No task pushes.
- Not testable by code and left for the author's eyes: how the Tower_Mist covers the Wizard, the look of the star sky and gate light, the cartoon kick, the Lab_Life, the real lab anchors, and the 30 fps target in Chrome on the 2014 laptop.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2", "2.1", "2.3", "2.13", "2.15", "4.1", "4.2", "4.5"] },
    { "id": 2, "tasks": ["1.3", "2.2", "2.4", "2.5", "2.7", "2.9", "2.11", "2.14", "4.3", "4.4", "4.7"] },
    { "id": 3, "tasks": ["2.6", "2.8", "2.10", "2.12", "4.6", "4.8", "4.9"] },
    { "id": 4, "tasks": ["6.1", "6.6"] },
    { "id": 5, "tasks": ["6.2"] },
    { "id": 6, "tasks": ["6.3"] },
    { "id": 7, "tasks": ["6.4"] },
    { "id": 8, "tasks": ["6.5"] },
    { "id": 9, "tasks": ["6.7", "6.8", "6.9"] },
    { "id": 10, "tasks": ["7.1"] },
    { "id": 11, "tasks": ["7.2", "7.3", "7.4", "7.5", "7.6", "7.7"] },
    { "id": 12, "tasks": ["9.1", "9.2", "9.3", "9.4"] },
    { "id": 13, "tasks": ["9.5"] },
    { "id": 14, "tasks": ["10.1", "10.2", "10.3"] },
    { "id": 15, "tasks": ["10.4"] }
  ]
}
```
