# Implementation Plan: yaga-kitchen
## Change of 12 November (evening)
- [x] C.1 Data: lines for all wrong items, 6 drawn bundles, 12 more decoy jars, `rubbish`, `jarSpots`, `bucket`, `door`, `sway`, `guide`, step texts; `tock.mp3`
- [x] C.2 `KitchenGuide`, `GuideLayout`, `chooseGuideSide`, `JarPlacement`; `activeAreas` with jars and door
- [x] C.3 Widgets: guide figure, ingredient list, swaying and drawn bundles, jar spots with rim light, jar zoom, exit question, vessel slide and glows
- [x] C.4 `YagaHutScreen`: guide, steps, idle repeat, jar zoom, door, list; crossroads line `back_from_yaga_base`
- [x] C.5 `ScoreCounter` in `TopBar`; `PointsRise` flies to it
- [x] C.6 Tests: `kitchen_guide_prop_test.dart`, `score_counter_test.dart`, `yaga_kitchen_hut_test.dart` (guided hut), `hut_exit_flow_test.dart`; no `TODO: text from author` in any JSON
- [x] C.7 Jar spots checked on rendered screenshots (laptop and phone); build log and README updated

Rules: Dart 3.1, no new package, texts word for word from the author (missing = `TODO: text from author`), positions and numbers only in JSON, English only, no commit and no push.

## Tasks

- [x] 1. Data and config
  - [x] 1.1 `assets/data/yaga_kitchen.json`, `YagaKitchenConfig`, speaker `yaga_hut`, `yaga_base` points [20]
  - [x] 1.2 `JournalState.record`, journal page shows negative points, progress reset
- [x] 2. Rules
  - [x] 2.1 `KitchenGame`, `KitchenStore`
  - [x] 2.2 `PictureMap`, `pickHit`, `activeAreas`
- [x] 3. Reusable widgets
  - [x] 3.1 `kitchen_vessels.dart`, `ingredient_image.dart` (glow), `fly_to_book.dart`, public steam painter
  - [x] 3.2 `tool/make_chop.py` and `chop.mp3`
- [x] 4. Scene widgets
  - [x] 4.1 herb motions and gaps
  - [x] 4.2 cupboard
  - [x] 4.3 table: chopping, vessels, borscht, base
  - [x] 4.4 hut life and skeleton pop
- [x] 5. Hut screen integration
- [x] 6. Tests: rules, property test, widget tests, vessels, bottles
- [x] 7. Build log (12 Nov), README ("How it is built", "Property-based testing")
- [x] 8. Full `flutter analyze` and `flutter test` once

## Part D: Entrance and task note (18 November)
- [x] 9. Data: `tableBook`, `entrance`, `task`, `creak` in `yaga_kitchen.json`; config parsing (`test/data/yaga_kitchen_config_test.dart` loads the real file)
- [x] 10. Entrance
  - [x] 10.1 `chooseEntranceStop`, `hutAlignment` (`test/game/hut_entrance_prop_test.dart`: stop never meets the book, 300 random screens)
  - [x] 10.2 Empty hut, creak, flash, walk, bubbles, hands, book pulse, tap (`yaga_hut_play_test.dart` "first entry", laptop and phone)
  - [x] 10.3 Later visit has no entrance (`yaga_hut_play_test.dart` "a later visit"); leaving early repeats it ("leaving before the book is tapped")
- [x] 11. Task note
  - [x] 11.1 `TaskNotePlace` (`test/game/task_note_place_prop_test.dart`: inside the screen after any drags; first place)
  - [x] 11.2 `TaskNote` widget, hut integration, old goal line and strip removed (`yaga_hut_play_test.dart` "the task note", drag and fold test)
- [x] 12. One Baba Yaga bubble at a time (`yaga_hut_play_test.dart` "one Baba Yaga bubble at a time", 12 seeded sequences)
- [x] 13. Satchel in the top bar; debug jump marks it packed (the top bar already shows `SatchelButton` in the hut)
- [x] 14. Existing tests updated: `yaga_hut_look_test.dart`, `hut_exit_flow_test.dart` (later visit), shots in `play_clear_shots_test.dart`
- [x] 15. Build log (18 Nov); full `flutter analyze` and `flutter test` once

## Part E: One scene from door to door (18 November, evening; by Claude)
- [x] 16. Deal line, hands from the first line, book opens the Herbarium (`yaga_hut_play_test.dart` "first entry")
- [x] 17. No pointing hand, rarer idle lines in turn, all bundles sway, `other1..5` wrong bundles (`hunt_zones_data_test.dart`, `yaga_kitchen_config_test.dart`)
- [x] 18. Gifts taken by hand, yarn ball once, points 15 + 10 + 10 (`hut_steps_prop_test.dart` "gifts in any order…", `yaga_hut_play_test.dart` "a done hut…")
- [x] 19. Way out: note gone, arrow, no question (`yaga_hut_play_test.dart` "a done hut…")
- [x] 20. Debug jumps give the Water Spirit's task; full `flutter analyze` and `flutter test` once (793 passed)
- [x] 21. (Done on 19 Nov, see part F and `pause-save-revisits`; the Wizard items are in `finale-vodyanoy` part F.) Author's evening playthrough list: telescope hint, hands in the mortar wider, gifts stay in the palms, pause + keep progress, short repeat visit, gender-free "stranger", Wizard idle texts, finale pictures, no exit question in the lab

## Part F: Baba Yaga alive, the door at her finger (19 November)
- [x] 22. Entrance: Baba Yaga speaks first, the hands answer after her words
- [x] 23. Poses `sit`, `angry`, `point_left` with `frames`, `fps`, `tip`, `mirrorSide`, `anchorX`; `GuideLayout` and `YagaGuideFigure` follow
- [x] 24. Golden round door from the top bar to her fingertip (`hut_finger_door`); top-bar door hides; bubbles avoid it
- [x] 25. Gifts and the yarn ball stay in the palms; the yarn ball (`held_yarn`) goes to the satchel on tap
- [x] 26. Wide hands pictures (`hands_book_wide`, `hands_open_wide`, `hands_grip_wide`, `ApprenticeHands.sideExtra`)
- [x] 27. `HutVisitors` (bat, pumpkin, ghost, cat every 6 to 14 s)
- [x] 28. Cat text line; `FrameAnimationWidget.loading`; the hut preloads the pose frames
- [x] 29. Book ribbons stop before the close button; "someone new"; kick scene 0.84; four satchel pictures
- [x] 30. Verified by Kiro on 19 Nov, see `devpost/verify_2026-11-19.md`
- [x] 31. The aloe gift ticks `aloe_gel` in the book; `gift_aloe_tip` without "cut the leaf" (2 Dec)
