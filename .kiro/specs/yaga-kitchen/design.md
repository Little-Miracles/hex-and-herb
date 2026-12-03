# Design Document: yaga-kitchen
## Change of 12 November (evening)
**New pure classes** (`lib/game/`): `KitchenGuide` (steps 1 to 5, `finished` = 6; `update()` moves forward over done steps; `textKey`, `againKey`, `pose`, `glow`, `glowRects()`), `GuideLayout.compute` and `chooseGuideSide` (where she stands), `JarPlacement.draw` (ginger and turmeric on two different places out of the cupboard and the eight spots; the cupboard always shows eight jars), `HutExit` (`left`, `leftWithBase`, the result of the hut route). `activeAreas` takes the placement and adds jar spots, the bucket and the door (`HitKind.jar`, `HitKind.door`).
**Data** (`yaga_kitchen.json`): `herbs[].drawn` for code-drawn bundles (18 bundles in all), `jars` (20: two right, 18 decoys), `rubbish`, `jarSpots` (picture pixels, `foot` = bottom centre on a surface), `bucket`, `door.rect`, `sway`, `guide` (idle seconds, height, list, two poses with face rectangles), `texts.step1..5`, `step1_again..5_again`, `exit_*`, `back_from_yaga_base`; the old `order` is gone. The config rejects a jar spot, the bucket or the door that overlaps a bundle, and fewer decoys than spots plus eight.
**Widgets**: `YagaGuideFigure` and `IngredientList`, `SwayingBundle` (feathered clip turned around its top point), `HangingBundle` (code-drawn bundles), `JarSpotThing`, `BucketThing`, `JarSpotsLayer`, `RimGlow` (flat warm copy of the shape, blurred, under the shape), `JarZoom` (grow, hold, ask the rules, shake or fly), `ExitQuestion`. `KitchenTable` slides the vessels in one by one with a "tock" and breathes a glow around the board or the vessels.
**Layer order matters**: the step glow lies over the swaying clips; under them it made every clip look like a dark rectangle (found by rendering the screen in a test). The bubble stage avoids the table too, so a bubble never covers the vessels.
**Score**: `ScoreCounter` in `TopBar` (shown whenever the bar has the book button). `PointsRise` flies to `ScoreCounter.target()` and calls `ScoreCounter.arrived()`; the counter holds its old number until then (at most 3 s) and ticks to `JournalState.score`.

## Overview

```
YagaHutScreen
 |- picture + HutInsideEffects (existing, one alignment = the view)
 |- HerbGaps / HerbMotionView  (clips of the picture: glow, sway, fly, dust)
 |- shelf + aloe glow
 |- HutLife (spider, skeleton peeks / walk)           -- IgnorePointer
 |- KitchenTable (Board -> Vessels, borscht, base)
 |- YagaCupboard (overlay)
 |- FlyToBook flights, Skeleton_Pop, BubbleStage
 '- TopBar (existing)
```

Rules live in `KitchenGame` (no UI). The screen only turns taps into rules calls and rules answers into pictures.

## Data

`assets/data/yaga_kitchen.json` -> `YagaKitchenConfig` (`lib/data/yaga_kitchen_config.dart`): `herbs[]`, `shelves[]`, `jars[]`, `aloe`, `required[]`, `points`, `chop`, `spider`, `peeks[]`, `walk`, `timings`, `sounds`, `texts`. `YagaKitchenConfig.lastGood` keeps the last parsed config.

Texts the author gave: the order, the wormwood line, the base line, the borscht line. Other wrong lines are `TODO: text from author` (visible marker, to be replaced by the author).

## Rules (`lib/game/yaga_kitchen.dart`)

- `KitchenGame(cfg, ledger)`; stage is derived: `gathering` -> `chopping` (all six gathered) -> `vessels` (strokes = needed) -> `done` (base made).
- `tapBundle(id)`, `tapJar(id)`, `tapAloe()` return a `GatherResult` (`right`, `wrong`, `wrongAgain`, `ignored`).
- `chop()` returns the new stroke count; `chooseVessel(v)` returns `VesselResult` (`base`, `borscht`, `borschtAgain`, `ignored`).
- A wrong id is paid once (`penalised` set). Gathered only grows. Score never below 0 (the ledger clamps).
- `toJson` / `restore` keep gathered, penalised, strokes, base. `KitchenStore` saves under `yaga_kitchen_progress` in shared_preferences and is cleared by `resetSavedProgress`.
- Ledger: `KitchenLedger.record(id, text, points)`; `JournalState.record` is the one place that writes events. A known journal id (`yaga_base`) completes the existing entry; other ids are saved with their text.

## Picture mapping (`lib/game/hut_hit.dart`)

`PictureMap(screen, alignment, picture)` has `toScreen`, `toPicture`, `rectToScreen`; it is the same cover transform as `coverPoint`. `pickHit(areas, picturePoint)` implements the overlap rule. `activeAreas(game, cfg)` lists what can be tapped now.

## Widgets

- `kitchen_vessels.dart`: `GlassJar`, `ClayPot`, `WoodenBowl`, `CarvedBox(lidOpen, glow)`, `CuttingBoard`, `Knife`, `MarjoramBundle`, `HerbVial`, `FlaxseedOilBottle`, `MapleSyrupJar` (all `CustomPainter`).
- `ingredient_image.dart`: `IngredientImage(id, glow: false)`.
- `fly_to_book.dart`: lift, swing, bezier flight, shrink.
- `herb_motion.dart`: gaps, glow, name label, sway, dust, clip of the picture region.
- `yaga_cupboard.dart`, `kitchen_table.dart`, `hut_life.dart`, `skeleton_pop.dart`.
- The steam painter in `hut_inside_effects.dart` is made public (`paintSteamPuffs`) and reused for the borscht.
- `tool/make_chop.py` makes `assets/audio/chop.mp3`.

## Decisions

- A wrong vessel is paid once per vessel (at most 2 points), like herbs.
- Wrong-item lines are shown as an apprentice bubble; Yaga speaks the order, the base line and the borscht line (her cackle plays).
- The apprentice's entrance line stays; Yaga's order follows it (one voice at a time).
- Journal text of an event is the item's name from the data.

## Testing

Unit tests for the rules; `propTest` for "wrong never counted twice and gathered only grows"; widget tests for the hut, the hit map on 1280x800 and 390x844, the cupboard, the vessels and the two new bottles.

## Part D: Entrance and task note (18 November)
- Data (`assets/data/yaga_kitchen.json`): `tableBook.rect` [x, y, w, h] in picture pixels (measured on the 1536x719 picture: [610, 354, 132, 70]), `entrance` (times, `handsHeight`, `bookMarginPx`, `minScale`, `viewSteps`), `task` (width, folded size, margins, `hintMs`), sound `creak`. Parsed into `EntranceCfg`, `TaskNoteCfg` and `YagaKitchenConfig.tableBook`.
- `lib/game/hut_entrance.dart`: `chooseEntranceStop(screen, cfg)` returns an `EntranceStop` (side, view, scale, layout). It tries views nearest the middle first, both edges, and shrinks her step by step; the book must be fully on the screen and clear of her sprite by `bookMarginPx`. `hutAlignment` is the view maths of the screen.
- `lib/game/task_note_place.dart`: `TaskNotePlace.clamp` and `initial` (pure; phone near the bottom).
- `lib/widgets/play/task_note.dart`: `TaskNote` (drag, fold, window hint; `CustomSingleChildLayout` clamps with the real size, so a long translation cannot leave the screen). Taps outside the card pass through.
- `lib/widgets/apprentice_hands.dart`: `ApprenticeHands` (the crossroads hands and sleeves, slide from the bottom).
- `lib/screens/yaga_hut_screen.dart`: state `_Entrance` (none, waiting, walking, talking, ready); `_startEntrance`, `_openDoor`, `_entranceWho`, `_entranceReply`, `_entranceBook`, `_entranceReady`, `_bookTapped`. The goal line (`PlayHud`) is removed; `TaskNote` holds the strip. `YagaGuideFigure` got `opacity` for the fade-in.
- `lib/screens/title_screen.dart`: the hut debug jump loads and solves `StoreroomState` first.
- Decisions: on the first visit the view is fixed (no glide) and dragging is off until the book is tapped, so her stop stays clear of the book. The Herbarium no longer opens by itself on the first visit; the book on the table starts the hunt. The texts `hut_intro`, `goal_*` stay in the file, unused.
- Testing: `test/screens/yaga_hut_play_test.dart` (entrance, later visit, note, one bubble), `test/game/hut_entrance_prop_test.dart`, `test/game/task_note_place_prop_test.dart`.

## Part E: One scene from door to door (18 November, evening; by Claude)
- `HutSteps` (pure): `gifts`, `giftsDone`, `takeGift(id)` (0 points), `yarnGiven`, `giveYarn()` (+`pointsYarn`), `finished`; saved as `gifts` and `yarn` in the v2 JSON. `payDoneRewards` pays only the base.
- `KitchenStore`: ticks the gifts in the recipe when taken; puts `yarn_ball` into the satchel (`artifacts.json`).
- Data: `gifts` (ginger, turmeric rects), `aloe.rect`, `idleMs`, `herbariumPictures`, `hunt.pointsBase` 10, `pointsYarn` 10, five `other` zones and sway spots; texts `enter_yaga_deal`, `idle_herbHunt_2/3`, `gifts_take`, `gift_*`, `gift_aloe_tip`, `yarn_bubble`, `yarn_ready`, `exit_go`, `task_gifts`, `decoy_other`.
- Widgets: `AloePot` (code-drawn), `ApprenticeHands(open:)` (open palms picture), `MortarPanel` hands at the bottom holding the pestle (`hands_grip.webp`), `DoorBurst` on the road (warm light into the hut), real herb pictures with a bundle inset in `HerbariumPage`.
## Part F: Baba Yaga alive, the door at her finger (19 November)
- Data: `guide.poses` in `yaga_kitchen.json` gains `sit`, `angry`, `point_left`. `GuidePoseCfg` (`yaga_kitchen_config.dart`) has `frames`, `fps`, `tip`, `mirrorSide` (default `left` when `tip` is set), `anchorX`; `mirroredAt(side)` and `anchorAt(side)` are pure.
- `GuideLayout.compute` (`hut_guide_layout.dart`) puts `anchorX` of the sprite at her place and mirrors the face point when the pose is mirrored, so bubbles keep pointing at her face.
- `YagaGuideFigure` cross-fades poses (`AnimatedSwitcher`, key per pose) and plays `frames` once through `FrameAnimationWidget(loop: false, loading: first frame)`.
- `YagaHutScreen._poseCfg`: angry (timed by `_crossUntilMs`) > `point_left` (finished) > `sit` (hunt started) > `herbs` (mortar) > `point`. `_beCross(ms)` sets the angry time.
- Door: `_dropDoorSoon` waits as long as the `point_left` frames, then `_doorFrom` is the top-bar door centre; `_doorDrop` (900 ms) moves it to `_fingerTip`. `_fingerDoor` is drawn over the scene, the bar door shows `SizedBox.shrink()`. `_avoid` adds its rectangle.
- Palms: `_held` (gifts), `_yarnInHands`; `_takeYarn` flies both to the book button, then `giveYarn()` and `_dropDoorSoon()`.
- `HutVisitors` (`lib/widgets/hut_visitors.dart`): one `AnimationController` per crossing, the gap is a `PausableTimer`; positions come from the picture map (ceiling 120, middle 380, floor 690).
- Tests: `yaga_hut_play_test.dart`, `hunt_zones_data_test.dart`, `play_clear_guards_test.dart` updated.
- 2 Dec: `KitchenStore._recipeIds` maps the gift id `aloe` to the recipe line `aloe_gel` (the ids were different, so it was never ticked). `gift_aloe_tip` in `yaga_kitchen.json` replaced by the author's text.
