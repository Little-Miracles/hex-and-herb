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
