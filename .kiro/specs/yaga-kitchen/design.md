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
