# Implementation Plan: finale-vodyanoy

## Working rules for every task

- Flutter 3.13.9 / Dart 3.1 only. No new packages. Do not run `flutter upgrade`.
- Run only the tests of the task while working (`flutter test test/finale/<file>`), then `flutter analyze`. The full suite runs once, in the last task.
- Commit after each finished task with a short English message. Never push.
- All texts come from the data files exactly as in the requirements. English only, no Cyrillic anywhere.
- Every new code-drawn object follows `.kiro/steering/drawing.md` and is wrapped in `SlotArt`.
- Missing pictures are listed in the task notes (picture slots: cauldron, vial, spoon, elixir_glass, telescope_view, gauge, seal; also the bell sound if no bell exists).

## Tasks

- [x] 1. Foundations: drawing rules, data files, config loaders, picture slots
  - [x] 1.1 Write `.kiro/steering/drawing.md` with the eight drawing rules (light top-left, gradients, specular, rim, contact shadow, liquids and glows, picture slot, check at largest size)
    - _Requirements: 11.1–11.8, 11.10_
  - [x] 1.2 Create `lib/widgets/finale/draw_kit.dart` with the shared helpers: `bodyGradient`, `specular`, `rim`, `contactShadow`, `meniscus`, `softGlow` (additive)
    - _Requirements: 11.2–11.7, 11.9_
  - [x] 1.3 Create the data files `assets/data/finale_lab.json`, `finale_brew.json`, `finale_quest.json`, `finale_slots.json` with all author texts word for word, the item names (Lemon, Flaxseed oil, Honey, Olive oil, Lime, Maple syrup), the print-unavailable message, first-guess rectangles / anchors / star points, and the gauge numbers from the design
    - Read the lab picture size from the real file and write `picture.width/height`; choose free shelf and table spots for the six items, the telescope, the vial and the door
    - _Requirements: 2.1–2.2, 2.4, 2.10–2.14, 3.6, 4.5, 5.2–5.3, 5.7–5.8, 6.7–6.10, 7.10, 8.3, 8.7, 8.10, 9.12, 12.1, 12.5, 12.6_
  - [x] 1.4 Create `lib/data/finale_config.dart` (`LabConfig`, `BrewConfig`, `GaugeCfg`, `QuestDef`) and `lib/data/slot_config.dart` (`SlotConfig`); tolerant parsing, safe defaults, debug log on failure
    - _Requirements: 12.1, 12.5, 12.6, 15.1–15.2, 15.8_
  - [x] 1.5 Add `assets/images/finale/` (with a `.gitkeep`) to `pubspec.yaml`
    - _Requirements: 15.10_
  - [x] 1.6 Write config tests: all author texts are present and exact, no Cyrillic in the new JSON files and `recipes.json`, item rectangles are inside the picture and do not overlap, each is at least 44×44 px at 1280×800, quest ids exist in `journal.json`, `recipes.json` and `artifacts.json`
    - _Requirements: 2.4, 12.1, 12.2, 12.6_

- [x] 2. Picture slots (`SlotArt`)
  - [x] 2.1 Implement `lib/widgets/finale/slot_art.dart`: cached existence check, picture in the same box with uniform scale, silent fallback to the code drawing, optional overlay, debug log of missing pictures
    - _Requirements: 15.3–15.8_
  - [x] 2.2 Write widget tests: picture shown in the same box when the file exists, fallback when the file is missing, fallback when the slot has no path, interaction attached outside works in both cases, overlay drawn over the picture
    - _Requirements: 15.3–15.8_
  - [x] 2.3 Write a test that scans `assets/images/finale/` for files over 150 KB (passes when the folder is empty)
    - _Requirements: 15.10_

- [x] 3. Journal feedback layer (used by every scene)
  - [x] 3.1 Extend `PointsAward` with `text`, `kind` and `shown`; update `JournalState.record`, `open(announce)` and `complete` to emit them; add `lastCompleted` notifier and `reset()`; the float is emitted for a clamped penalty with the original number; set `"points": [20]` for `magician_essence` in `journal.json`; add `task_completed_prefix` and `new_task_prefix`
    - Keep the old two-argument `PointsAward` constructor working
    - _Requirements: 1.1–1.3, 1.8–1.11, 3.9–3.10_
  - [x] 3.2 Update `PointsFloat` (number with the reason under it, `signedText` pure function, 2 s, no input blocking) and keep `ScoreCounter` on the applied value
    - _Requirements: 1.1–1.3, 1.10_
  - [x] 3.3 Implement `ProgressChip` under the top bar, and use it in `YagaHutScreen` for `Herbal base n/6` while gathering (add `chip_label` to `yaga_kitchen.json`); hide when the step is done
    - _Requirements: 1.4–1.7_
  - [x] 3.4 Implement `CompletionBanner` hosted next to the float (2 s, non-blocking) and `GoldSeal` (code drawing + `seal` slot)
    - _Requirements: 1.8–1.9, 11.9, 15.1_
  - [x] 3.5 Update `JournalPage`: gold seal on done tasks, red minus on penalty entries, one marker per entry, `Score: N` as the last row
    - _Requirements: 9.4–9.5_
  - [x] 3.6 Write unit and widget tests: `signedText` examples from the requirements, float shows the reason, chip counts and hides, chip is below the bar, banner text and 2 s and does not block taps, seal shown, `magician_essence` completes with 20, score row text
    - _Requirements: 1.1–1.9, 3.9, 9.4–9.5, 14.6_
  - [x] 3.7 Write the property test: the score is never below 0 and every wrong item id is paid once over random event sequences (0–100 events)
    - **Property: score floor and single penalty**
    - _Requirements: 1.10–1.11, 14.5_

- [x] 4. Laboratory rules and persistence
  - [x] 4.1 Create `lib/game/finale/lab_game.dart` (`LabGame`, `LabStage`) reusing `KitchenLedger` and `GatherResult`: right item +5 once with `Found: <name>`, wrong item −1 once with `Not this one: <name>`, ticks `lemon` / `flaxseed_oil` / `honey` in `RecipeStore`, stage ends exactly when the three are found, `toJson` / `restore`
    - _Requirements: 2.8–2.9, 2.13, 2.15–2.18, 10.3–10.4, 10.7_
  - [x] 4.2 Create `lib/game/finale/finale_progress.dart` (`FinalePhase`, persisted under `finale_progress`, monotonic `advance`, `reset`) and `lib/game/finale/lab_exit.dart` (`LabExit`)
    - _Requirements: 4.2–4.4, 4.6_
  - [x] 4.3 Write the property test for lab gathering: random tap sequences (0–50), each wrong item paid once, found set only grows, step ends exactly when the three are found, no points after the end
    - **Property: lab gathering invariants**
    - _Requirements: 14.1_

- [x] 5. Laboratory screen: items, tap rule, hints, door
  - [x] 5.1 Implement `LabItemsLayer`: six items at the config rectangles (cover transform of the lab picture), `IngredientImage` with the violet-blue glow, `FlaxseedOilBottle` and `MapleSyrupJar` from `kitchen_vessels.dart`, sway and name tag on the first tap for 2 s, take on the second tap, a fresh first tap needed after the tag ends, flight to the book on a right item
    - Add a code-drawn `flaxseed_oil` branch to `IngredientImage` (like marjoram)
    - _Requirements: 2.3–2.8, 2.10, 12.8_
  - [x] 5.2 Update `WizardLabScreen`: after the greeting the Wizard asks once, `ProgressChip` `The Magician's part n/3`, 20 s hint timer restarted by each right item, wrong-item bubble (2 s, auto-close, no close button), found-all line, no gathering when the essence was already collected
    - _Requirements: 1.5, 1.7, 2.1–2.2, 2.9–2.17, 4.6_
  - [x] 5.3 Add the door hit zone (min 44×44 px) that opens the existing `ExitQuestion` with `Yes` / `Stay`; `_leave()` pops `LabExit.leftWithEssence` only with `magician_part` in the satchel, else `LabExit.left`
    - _Requirements: 4.1–4.4_
  - [x] 5.4 Write widget tests: first tap shows a tag with no points, second tap takes, tag expiry needs a new first tap, each decoy line text and auto-close, hint after 20 s, chip counts, exit result values, cancel keeps state
    - _Requirements: 2.6–2.17, 4.1–4.4, 14.6_

- [x] 6. Telescope
  - [x] 6.1 Create `lib/game/finale/telescope_game.dart` (`TelescopeGame`: two ring angles, normalisation, ±8° inclusive, order independent, latch `everSolved`)
    - _Requirements: 3.4–3.5, 3.7–3.8_
  - [x] 6.2 Write the property test: random drag sequences (0–30, any ring, any order); solved if and only if both rings are within ±8° (boundary included); same result for any order of the same drags
    - **Property: telescope solved iff both rings within ±8°**
    - _Requirements: 14.2_
  - [x] 6.3 Implement `TelescopeView` and painters: brass rim, night sky, faint Water Bearer constellation from data, two rings with marks, horizontal drag rotates the touched ring, close button (min 44×44), ring angles kept when closed and reopened; in the `telescope_view` slot with fallback; follow the drawing rules
    - _Requirements: 3.3–3.4, 3.14, 11.9, 15.1_
  - [x] 6.4 Implement the reveal: constellation lights up, silver-blue beam, `Starlight vial` fills in under 3 s (vial painter + `vial` slot, meniscus, glow, contact shadow)
    - _Requirements: 3.5, 11.9, 15.1_
  - [x] 6.5 Wire the telescope into the lab: soft glow (2 s pulse) only after the found-all line has finished, tap before that does nothing, tap after opens the view, `onSolved` once: Wizard line, `complete('magician_essence')`, `collect('magician_part')`; add `magician_part`, `elixir`, `flaxseed_oil_spoon` to `artifacts.json`
    - _Requirements: 3.1–3.2, 3.6, 3.9, 3.11–3.13_
  - [x] 6.6 Write widget tests: glow only after the line, early tap ignored, solved gives 20 points and one satchel card, a second solve pays nothing, reopened view keeps ring angles
    - _Requirements: 3.1–3.14, 14.6_

- [x] 7. Checkpoint: laboratory
  - Run `flutter test test/finale/` for the tasks above and `flutter analyze`; ask the user if anything is unclear. Look at the lab at its largest size on a wide screen (vial, telescope view, items).

- [x] 8. Brew rules
  - [x] 8.1 Create `lib/game/finale/warmth_game.dart` (`WarmthGame`: needle, rise 25 / fall 10 from data, green zone timer reset on leaving, red zone resets needle to 50 and green time to 0, `+10 The water is warm` once at 3.0 s, no points in red)
    - _Requirements: 6.2–6.10_
  - [x] 8.2 Create `lib/game/finale/brew_game.dart` (`BrewGame`, `StirTracker`): base drop, three stirs of at least 330°, part accepted only after base and three stirs and only in the central 50%, `+10 The elixir is ready` once, consume base and part, collect `elixir` and `flaxseed_oil_spoon`
    - _Requirements: 7.2–7.11_
  - [x] 8.3 Create `lib/game/finale/give_game.dart` (`GiveGame`: oil first, elixir before oil gives a hint and no points, oil then elixir completes `guest_vodyanoy` once with 30 points and consumes the items)
    - _Requirements: 8.3–8.8_
  - [x] 8.4 Create `lib/game/finale/quest_plan.dart` (`QuestPlan`, `CrossroadsAction`) keyed by the guest id `vodyanoy` from `finale_quest.json`
    - _Requirements: 5.1–5.3, 5.9, 12.6_
  - [x] 8.5 Write property tests: warmth (random `dt` / held sequences, done only after 3.0 s continuous green, red never changes the score); brew order (random base / stir / part sequences, part accepted iff base added and 3 or more stirs, rejection leaves the state unchanged); stir tracker (circles of 330° or more count, shorter paths count nothing)
    - **Property: warmth timing and red zone**
    - **Property: brew order**
    - _Requirements: 14.3–14.4_
  - [x] 8.6 Write unit tests: oil-first rule, `guest_vodyanoy` completes with 30 once, `QuestPlan` answers for herbs only, part only, both, elixir in satchel, finished
    - _Requirements: 5.1–5.3, 8.3–8.8, 14.6_

- [x] 9. Brew at the crossroads
  - [x] 9.1 Implement the code-drawn `CodeCauldron` (tripod, iron body, rim, fire glow, contact shadow), the liquid overlay (cold to emerald, meniscus, glow) and `CauldronArt` in the `cauldron` slot; per-layout anchors from `finale_brew.json`, glued to the backdrop with `CoverMapper`
    - _Requirements: 5.4–5.6, 11.9, 15.1–15.2_
  - [x] 9.2 Implement `WarmthGauge` (`gauge` slot, zones and needle drawn in code over the picture), `DragonFlame` (thin golden flame, press and hold on the Dragon's rectangle) and the steam burst (at most 8 soft circles, 1 s)
    - _Requirements: 6.1–6.3, 6.7, 11.9, 15.7_
  - [x] 9.3 Implement `SatchelStrip` (drag cards, rejected card returns in 300 ms), `StirPad` (circular arrow guide, ladle turn per stir) and the finish effect (bells, gold and violet sparks at most 24, glow 2 s; sound through the existing audio service, silent with a note if no bell exists)
    - _Requirements: 7.1–7.9_
  - [x] 9.4 Wire the brew into `CrossroadsScreen`: `LabExit` and `HutExit` returns, helper line `Starlight in a bottle! Now let us see what the old book says.`, hints for one part only, auto start with both parts, start lines in strict order (Keeper, then Dragon), no repeat of the start lines on re-entry, `Too hot!` line without stacking bubbles, `FinaleProgress` phases, resume after reload
    - _Requirements: 4.5, 5.1–5.3, 5.7–5.9, 6.1, 6.7–6.10, 7.1, 7.8_
  - [x] 9.5 Write widget tests: lab return line, herbs-only and part-only hints, brew starts by itself with both parts, cauldron present with and without a picture, part dropped early returns to the strip, three stirs enable the part, items consumed and `elixir` / spoon collected, `+10` events recorded once
    - _Requirements: 4.5, 5.1–5.9, 7.1–7.11, 14.6_

- [x] 10. Vodyanoy: give step
  - [x] 10.1 Add `reopenForGive()`, `playWarm()` and `closeWindow()` to `GuestStage` (same window and card, shiver loop, play the shiver frames to the last frame then hold the warm frame); existing behaviour unchanged
    - _Requirements: 8.1, 8.6_
  - [x] 10.2 Implement `GiveLayer` with the code-drawn spoon and elixir glass in `spoon` and `elixir_glass` slots (follow the drawing rules), tap handling through `GiveGame`, the oil-first line, the thanks line, window close, then the Dragon's dawn line
    - _Requirements: 8.1–8.10, 11.9, 15.1_
  - [x] 10.3 Write widget tests: both items appear, elixir first shows the hint and keeps both items, no points lost, oil then elixir completes the task once with 30 points, thanks line, window closes, dawn line
    - _Requirements: 8.1–8.10, 14.6_

- [x] 11. The finished book, print, dawn, Play again
  - [x] 11.1 Fill `card` in `recipes.json` exactly as in requirement 9.2; write the test constant with the same text and compare
    - _Requirements: 9.2, 14.6_
  - [x] 11.2 Implement `RecipesTab` (replaces the empty tab): nine ingredient icons with the picture or code drawing, greyscale and 40% opacity when not found, full colour with a tick when found, read only from `RecipeStore`, safe on read failure; the card text shown through `TrText` in whole paragraphs without rewriting; the card shown once the finale phase is reached
    - _Requirements: 9.3, 10.1–10.8, 12.3_
  - [x] 11.3 Extend `BookOverlay.open` with `initialTab`, `finale` and `onClosed`; add the `Print / Save as PDF` button (min 44×44 px, after the guest task is done); open the book by itself after the Dragon's dawn line
    - _Requirements: 8.10, 9.1, 9.6_
  - [x] 11.4 Implement `buildPrintHtml` (pure, escaped, light background, no buttons, no scripts, no external URLs, recipe then journal then score) and `PrintService` with a conditional import (stub and web iframe print); on failure keep the book open and show "Printing is not available here. Open the game in a web browser to save your book."
    - _Requirements: 9.7–9.9, 9.12_
  - [x] 11.5 Implement dawn mode in `CrossroadsScreen`: empty stage, warm dawn tint overlay (gradient + soft glow, fade in), `Play again` button at the top under the top bar within 1 s; implement `resetAll()` (prefs keys including `finale_progress` and the in-memory singletons with `reset()` on `RecipeStore`, `ArtifactsState`, `FinaleProgress`), failure swallowed, then the title screen
    - _Requirements: 9.10–9.11, 9.13_
  - [x] 11.6 Write tests: card text exact, grey to colour (empty store, one tick, read failure), print page order and content with no `<button`, `<script` or `http`, escaped characters, `PrintService` stub returns false and shows the message, dawn mode shows no characters and the `Play again` button, `resetAll()` clears memory and prefs and does not throw when prefs fail
    - _Requirements: 9.2–9.13, 10.1–10.8, 14.6_

- [x] 12. Debug jumps
  - [x] 12.1 Add four debug buttons to `title_screen.dart` with the exact tooltips `Lab: gathering`, `Crossroads: brew (both parts in the satchel)`, `Vodyanoy: give`, `Final book`, and a `FinaleDebug` helper (`prepareLab`, `prepareBrew`, `prepareGive`, `prepareFinal`); failure stays on the title with a debug message and leaves progress unchanged; existing jumps untouched
    - _Requirements: 13.1–13.7_
  - [x] 12.2 Write a widget test: the four tooltips match exactly and the five existing jump keys still exist
    - _Requirements: 13.1–13.5, 14.6_

- [x] 13. Documentation and visual checks
  - [x] 13.1 Update `devpost/build-log.md` in English with the decisions of this feature (feedback layer, shared ledger, quest keyed by guest id, picture slots, print by iframe, drawing rules, gauge numbers, Play again at the top)
    - _Requirements: 14.8_
  - [x] 13.2 Check each code-drawn object at its largest size on a wide screen (cauldron, vial, spoon, glass, telescope view, gauge, seal) against the drawing rules; check the lab, brew and give step on phone portrait and landscape sizes; list the missing pictures and sound in the task notes
    - _Requirements: 11.8–11.9, 5.4, 12.8_

- [x] 14. Final checkpoint
  - Run `flutter analyze` (no errors) and the full test suite once; confirm `pubspec.yaml` has no new dependency; confirm no Cyrillic in the repository files of this feature; ask the user if anything is unclear.
    - _Requirements: 14.7–14.10, 12.2_

## Part F: Telescope hint, idle texts, straight exit (19 November)
- [x] 15. Telescope hint line and sliding finger (4 times, gone after the first touch) in `telescope_view.dart`; `telescope_hint` in `finale_lab.json`
- [x] 16. `idle_table`, `idle_telescope`, `idle_done` filled in `finale_lab.json`
- [x] 17.1 Bar door leaves at once when the vial is full
- [x] 17.2 Door in the picture does the same (fixed by Claude 19 Nov: `lab_door_zone` leaves at once when the vial is full)
- [x] 18. Verified by Kiro on 19 Nov, see `devpost/verify_2026-11-19.md`

## Part G: The crossroads finale becomes a game (25 November; by Claude, by hand; tests by Kiro)
- [x] 19. Arrival with both halves: greeter, open palms, take and send, Vodyanoy begs, palms down (`_arrival`, `_handsLayer`)
- [x] 20. Water first: the spring-water bottle on the bench, drag, ring, turn, drop (`BrewBench`, `_waterStep`)
- [x] 21. The Dragon's warmth as a repeat-after-me tap rhythm; `WarmthGame` rewritten, `WarmthGauge` deleted
- [x] 22. The bench by the cauldron (pot and pouch) instead of the card strip; the hand points at the cauldron
- [x] 23. Pour into three glasses, the Dragon's line jumps, three shakes of pepper (`PourGame`, `PourLayer`)
- [x] 24. Points for each brew step, −1 for each mistake
- [x] 25. The finished book leafs through by itself; the farewell with the wave, the string snap and the sun flash; `DawnOverlay` and `PlayAgainButton` deleted
- [x] 26. Evening fixes: `Task: ` before the goal line, no ticks line after both halves, silent idle repeat, one bubble per speaker, `rhythm_sos` text
- [x] 27. Title screen: debug jump to the brew; Wizard laboratory: cough after both blasts, a few lines removed
- [x] 28. Tests follow the new behaviour (Kiro)
  - [x] 28.1 `WarmthGame`: pattern, dot or dash by `long_ms`, wrong beat, rounds, one payment, random presses against a plain model
  - [x] 28.2 `PourGame` (new file): fill, short, spill, jumping line, glasses, pepper, sneeze
  - [x] 28.3 `BrewLayer` rhythm and the screen: arrival order, one voice at a time, bottle, wrong beat −1, three rounds
  - [x] 28.4 `BrewBench`: pot goes home, ring, half a turn, stirs, pouch, crystal refused, points, elixir
  - [x] 28.5 Goal lines with `Task: `, idle repeat; `dawn_test.dart` and `play_again_test.dart` deleted; config, debug-jump and revisit tests follow the new texts
- [x] 29. Checkpoint: `flutter analyze` clean; one full run
- [x] 30. Found by the tests, fixed by Claude the same evening: no ticks line once both halves are in (the arrival included); the pouch splash builder returns nothing when `_splash` is null. Kept as intended: the signs stay held through the water step
## Part H: Vodyanoy's goodbye, a real sunrise, translation retry (26 November)
- [x] 31. Translation retry (Claude): `_retryDelays` 2, 5 and 10 s in `translation_service.dart`; test: first request fails, second succeeds, cache and `revision` (Kiro)
- [x] 32. Vodyanoy's goodbye (`guest_stage.dart`, `crossroads_screen.dart`)
  - [x] 32.1 The card goes first (`hideCard`, 0.4 s, slides down)
  - [x] 32.2 `kVodyanoyByeFrames` (empty), `kVodyanoyByeFps`, `kVodyanoyByeFrameCount` in `guest_layout.dart`; fallback: warm frame cross-fades into `vodyanoy_happy_back.webp`, walks away, 85 %
  - [x] 32.3 Small local drop at his feet (`RipplePainter` made public with `scale`), `drop_ripple.mp3` through `onGoodbyeDrop`; he fades out over 0.6 s
  - [x] 32.4 Window closes, then `_dawnLine` as before
- [x] 33. The sunrise (`sunrise_effect.dart`, `_farewell`): disc, turning rays, warm sky, bloom at the peak; 1.5 s up, 0.7 s hold, 1 s down; key `farewell_sunrise`
- [x] 34. Tests: goodbye order and sunrise layer in `give_step_test.dart`; `sunrise_effect_test.dart`
- [x] 35. Spec part H and the build log of 26 Nov
## Part I: The glasses go to their owners (26 November, evening)
- [x] 36. `GlassFlight` and `OwnerEffect` (`glass_flight.dart`, `owner_effects.dart`): arc, dissolve, smoke and embers, leaves and blossoms, no glow
- [x] 37. `_sendGlasses` after the pepper: Dragon, Leshy, then Water Spirit; lines `glass_dragon`, `glass_leshy`; `PourLayer.gone`
- [x] 38. The goblet picture in Vodyanoy's window (`ElixirGlassArt`), the tap box follows its aspect
- [x] 39. His goodbye on the crossroads (`sayGoodbyeOnRoad`, walk to the `mist` item, `farAway`); the give layer closes first
- [x] 40. Tests: `glasses_fly_test.dart`, goodbye in `give_step_test.dart`
- [x] 41. Spec part I and the build log of 26 Nov (evening)
## Part J: Checkpoints for the crossroads (2 December)
- [x] 42. Herbs and starlight fly to the stump (`_heldTarget`) instead of pulsing in the palms
- [x] 43. `repairFinaleSatchel`, `ArtifactsState.restoreItem`, called in `_finaleStep`; the finished book and farewell reopen after the dawn line
- [x] 44. `BrewLayer.patternArea` and `PourLayer.playArea` in `_avoidRects`
- [x] 45. Tests: `save_repair_test.dart`, `bubble_keep_off_test.dart`; spec part J and the build log of 2 Dec
