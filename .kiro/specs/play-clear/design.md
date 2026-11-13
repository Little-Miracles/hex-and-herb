# Design Document: play-clear

## Overview

This feature makes three rooms playable and readable: Baba Yaga's hut, the Wizard's laboratory and the crossroads. All three follow one rule set: a goal line, only the next thing glows, an idle hint after 6 s, a visible "done", and a tap fallback for every drag. The old hut gathering (18 bundles, jars, aloe, chopping board, three vessels) and the six items scattered in the laboratory are replaced by two short quests.

- **Hut:** `herbHunt` (find thyme, marjoram and rosemary among 7 swaying bundles, guided by the cat) → `mortar` (draw circles) → `done`.
- **Laboratory:** `table` (tap lemon, flaxseed oil and honey in a close-up row of six) → `telescope` → `done`.
- **Crossroads:** a goal line with two ticks, three Forest Keeper "what is missing" lines with sign pulses, and goal lines plus tap fallback for the existing brew steps.

The game logic lives in `lib/game/` without any widget import, so it can be tested with the project's own `propTest` helper. Texts, rectangles and timings live in `assets/data/*.json`. Every player-facing text is copied word for word from `requirements.md`; texts the author has not supplied hold the marker `TODO: text from author`.

### What the real code looks like today (research summary)

I read the three screens and the files they use. These facts shape the design:

| Finding | Where | Consequence |
| --- | --- | --- |
| `YagaHutScreen` is driven by `KitchenGame` (stages gathering → chopping → vessels → done) and `KitchenGuide` (5 orders). `HutExit {left, leftWithBase}`. | `lib/screens/yaga_hut_screen.dart`, `lib/game/yaga_kitchen.dart`, `lib/game/kitchen_guide.dart` | Replace `KitchenGame`/`KitchenGuide` with `HutSteps`. Keep `HutExit` unchanged. |
| `KitchenStore` keeps one `KitchenGame`, saves it under `yaga_kitchen_progress`, ticks recipe items and collects `herbal_base` into the satchel. `progress_reset.dart` removes that key. | `lib/game/kitchen_store.dart` | Keep the class and the key; it now stores `HutSteps` and reads the old format once (migration). Reset keeps working with no change. |
| `yaga_kitchen.dart` also exports `KitchenLedger`, `GatherResult`, which `LabGame`, `JournalState` and `BrewGame` import. | `lib/game/yaga_kitchen.dart` | The file stays. Only `KitchenGame` and its enums become unused and are removed (see Requirement 16 plan). |
| The hut has 18 bundle rects `h1..h18` in `yaga_kitchen.json`. Neighbouring rects overlap by 2 to 3 px (`h2`/`h3`, `h3`/`h4`). `dill` (h14) and `hop_cones` (h18) are existing code-drawn bundles (`drawn`). | `assets/data/yaga_kitchen.json` | A new `hunt` block lists exactly 7 zones with trimmed, non-overlapping rects. The existing code-drawn dill and hops are reused, nothing new is drawn (Req 9.8). |
| **There are no cat eyes in the hut.** `lib/game/dark_eyes.dart` (`EyePair`, `EyeSchedule`) belongs to the dark Yaga road and is painted only by `dark_life.dart`. The hut has a spider, peeking skeletons and a walking skeleton (`hut_life.dart`). | `lib/game/dark_eyes.dart`, `lib/widgets/dark_life.dart` | Req 11 needs a **new** `CatEyes` widget, drawn over the black cat painted on the shelf above the pumpkin, right of the window. It reuses the `EyePair.openness` curve and the two eye colours from `dark_life.dart`. |
| Lab: `LabGame` has `LabStage {gathering, telescope, done}`, `take(id)` pays once, penalises once, ticks the recipe. `LabItemsLayer` uses a two-tap rule (first tap shows a name tag, second takes) on six items placed on the shelves. | `lib/game/finale/lab_game.dart`, `lib/widgets/finale/lab_items_layer.dart` | Keep `LabGame` as the scoring authority. Replace `LabItemsLayer` with `TablePanel`. `LabSteps` wraps `LabGame` and adds the entry step. |
| Lab "floating lights": `LabLife` paints "glowing jack-o'-lanterns", "sparkles in the air" and "hopping jack-o'-lantern clips" (`LabLifePlan.airSparkles`, `beamSparkles`). `lab_plans.dart` is imported by `lab_life.dart`, the lab screen and `lab_plans_prop_test.dart`. | `lib/widgets/lab_life.dart`, `lib/game/lab_plans.dart` | The author confirmed: remove only the sparkles in the air (`LabLifePlan.airSparkles`, the small white diamond-shaped lights over the walls and the cauldron). The jack-o'-lanterns and the moonbeam sparkles (`beamSparkles`) stay. |
| Crossroads: `QuestPlan.next()` returns `hintNeedMagician` / `hintNeedHerbs` / `none` (when both parts are missing). Texts live in `finale_quest.json` (`need_magician`, `need_herbs`). `_mayHaveFinale` is false when nothing is carried and the phase is `none`. | `lib/game/finale/quest_plan.dart`, `lib/screens/crossroads_screen.dart` | Add a third action `hintNeedBoth`, change the `need_magician` text to the author's new wording, relax `_mayHaveFinale`. |
| Signs are `SwayingSignpost` items `sign_wizard` and `sign_yaga` from `scenes/crossroads.json`, tappable only while `PathPhase.waiting`. Helpers hold the signs with `holdForHelpers()`. | `lib/screens/crossroads_screen.dart`, `lib/game/path_choice.dart` | The pulse is a soft glow behind the sign, started with the Keeper line and stopped on bubble close, tap or 10 s. |
| The book is `BookOverlay.open(initialTab: BookTab...)` with tabs `tonight, artifacts, recipes`. `BookOverlay.isOpen` is a guard. Closing runs `onClosed`. | `lib/widgets/book_overlay.dart` | Add `BookTab.herbarium` and a `HerbariumPage`. A new optional argument shows the "Find them" button. |
| `PointsFloat` shows `+N · <award.text>`. `JournalState.complete('yaga_base')` awards 20 with the text from `journal.json` ("Find the herbal base at Baba Yaga's"). | `lib/widgets/points_float.dart`, `lib/game/journal_state.dart` | Req 15.4 needs the text "Herbal base ready". Add an optional `award_text` to a journal entry (see Data Models). |
| `SlotArt` (in `lib/widgets/finale/slot_art.dart`) loads a picture from `finale_slots.json` and falls back silently to the code drawing. Drawing helpers: `bodyGradient`, `specular`, `rim`, `contactShadow`, `meniscus`, `softGlow` in `draw_kit.dart`. | `lib/widgets/finale/` | Mortar, pestle, pouch, flaxseed bottle, maple syrup jar and hand pointer are code-drawn with `draw_kit` and wrapped in `SlotArt`. |
| `assets/images/finale/` is empty and already listed in `pubspec.yaml`. | `pubspec.yaml` | Req 14.14 is already satisfied. A test keeps it that way. |
| No sound exists for a purr or a grind. `academy_chimes.mp3` exists. | `assets/audio/` | Chime reuses `academy_chimes`. The purr is `assets/audio/purr.mp3` and the grind is `assets/audio/grind.mp3`; the author makes both in code. While a file is missing, that sound is silent. |
| Tests use `propTest`/`Gen` in `test/helpers/prop_test.dart` (seeded `Random`, 100+ iterations, no package). | `test/helpers/prop_test.dart` | Property tests use this helper. No package is added (tech rule). |

## Architecture

```mermaid
flowchart TD
  subgraph Data["assets/data"]
    YK[yaga_kitchen.json hunt, mortar, texts]
    FL[finale_lab.json table, texts]
    FQ[finale_quest.json missing lines]
    PC[play_clear.json shared rules and texts]
    FS[finale_slots.json picture slots]
  end
  subgraph Game["lib/game  no widgets"]
    HS[HutSteps]
    MG[MortarGame]
    LS[LabSteps wraps LabGame]
    QP[QuestPlan + MissingPartPlan]
    CT[crossroadsTicks]
    IH[IdleHint]
    TC[TapCarry]
    GL[GoalLineResolver]
    HZ[HuntZones pick]
  end
  subgraph Widgets["lib/widgets/play"]
    HUD[PlayHud: GoalLineBar + ItemStrip]
    PG[PulseGlow]
    HP[HandPointer]
    CE[CatEyes]
    MP[MortarPanel]
    TP[TablePanel]
    HB[HerbariumPage]
  end
  subgraph Screens
    HUT[YagaHutScreen]
    LAB[WizardLabScreen]
    CRX[CrossroadsScreen]
  end
  Data --> Game
  Game --> Screens
  Widgets --> Screens
  HUT --> HS & MG & HZ
  LAB --> LS
  CRX --> QP & CT
  HUT & LAB & CRX --> IH & GL & TC
  KS[KitchenStore persists HutSteps] --> HS
  FP[FinaleProgress persists LabSteps] --> LS
```

### Hut flow

```mermaid
stateDiagram-v2
  [*] --> herbHunt: enter (no save / invalid save)
  herbHunt --> mortar: 3rd different right bundle
  mortar --> done: grind progress 100 percent
  done --> done: leave => HutExit.leftWithBase
  note right of herbHunt
    first entry: Baba Yaga bubble, then Herbarium page,
    then Find them / close starts the hunt
  end note
```

### Laboratory flow

```mermaid
stateDiagram-v2
  [*] --> table: greeting ends, Wizard line, camera glides to table
  table --> telescope: 3rd different needed item
  telescope --> done: starlight caught and vial reached satchel
  done --> done: leave => LabExit.leftWithEssence
```

### Design decisions

1. **One step machine per room, no widget imports.** `HutSteps` and `LabSteps` are plain Dart (`ChangeNotifier` from `foundation` only, as `KitchenGame` does today). They accept events and ignore foreign ones. This gives Requirements 6, 17 and 26 a pure target.
2. **`LabGame` stays.** It already pays, penalises and ticks the recipe once per item. `LabSteps` adds the entry step and the "table complete" event on top, so scoring is not rewritten.
3. **`HutSteps` reuses `KitchenLedger`.** The same ledger interface (journal in the app, `MemoryKitchenLedger` in tests) gives "once per id" and "never below 0" for free.
4. **Shared, data-driven helpers instead of per-screen code.** `GoalLineBar`, `PulseGlow`, `HandPointer`, `ItemStrip`, `IdleHint` and `TapCarry` are written once and used by all three screens (Requirements 1 to 5).
5. **Zone picking is pure.** `HuntZones.pick` decides which bundle a tap reaches, so 44 px enlarged zones can never steal a tap from the core of a neighbour (Req 9.3 and 9.2).
6. **Pulse is one shared controller per screen.** A single `AnimationController` drives every `PulseGlow` of a screen (old-laptop rule: no particle systems).
7. **Property tests use `propTest`.** The workflow says not to build property testing from scratch. The project already has a small seeded helper used by about 30 test files, and the tech rules forbid new packages without asking, so the new tests use it too.

## Components and Interfaces

### Game logic (`lib/game/`)

#### `hut_steps.dart`

```dart
enum HutStep { herbHunt, mortar, done }
enum BundleTap { found, alreadyFound, decoyFirst, decoyAgain, ignored }

class HutSteps extends ChangeNotifier {
  HutSteps(this.cfg, this.ledger);          // cfg: HuntConfig, ledger: KitchenLedger

  HutStep get step;
  int get stepIndex;                         // 0, 1, 2
  Set<String> get found;                     // right bundle ids (thyme, marjoram, rosemary)
  int get grindSteps;                        // 0..10
  bool get mortarOpen => step == HutStep.mortar;

  BundleTap tapBundle(String zoneId);        // only counts while step == herbHunt
  bool grind();                              // +1 grind step while step == mortar; false otherwise
  bool get rewardsGiven;                     // ginger, turmeric, aloe and yaga_base were paid

  /// Writes the done rewards once (15 points + yaga_base). Safe to call twice.
  void payDoneRewards();

  Map<String, dynamic> toJson();             // {v:2, step, found, penalised, grind, rewards}
  void restore(Object? raw, {required bool baseTaskDone});  // never throws
}
```

Rules:

- `tapBundle` on a right bundle that is not found: add to `found`, `ledger.record('yaga_got_<id>', text: <herbFound text>, points: 5)`. When `found.length` becomes 3 the step moves to `mortar` (exactly then, Req 6.5 and 12.7).
- `tapBundle` on a decoy: first time `ledger.record('yaga_wrong_<id>', points: -1)` (the ledger never takes the score below 0) and result `decoyFirst`; later `decoyAgain` with no ledger call. Ids that are not zones, or any tap outside `herbHunt`, give `ignored` and change nothing (Req 6.8).
- `grind()` raises `grindSteps` by one while the step is `mortar`; at 10 the step moves to `done`. After that it returns false.
- The step only moves forward by one (`stepIndex` rises by at most 1 per call).
- `restore`: a value that is not a map, an unknown step name, or a bad type means "no save" → `herbHunt`. The old format (has a `gathered` key and no `v`) migrates: `baseTaskDone` true → `done`, else `herbHunt` (Req 16.5 to 16.7). The Journal is never touched by `restore`.

#### `mortar_game.dart`

Pure pointer maths for the grinding step, so the circle rule can be tested without a widget.

```dart
class MortarGame {
  static const double circleDeg = 330;
  void pointerDown();
  /// angle step in degrees (signed), pointer inside the mortar area
  bool addAngle(double deltaDeg);   // true when this call completed a circle
  void pointerUp({required bool wasTap}); // a tap = <300 ms and <10 px; a partial circle is dropped
  int get circles;                  // completed circles + taps (feeds HutSteps.grind)
  bool get frozen;                  // after the 10th step
}
```

`MortarGame` only produces "one grind step" events. `HutSteps` owns the 10-step progress and the cap. The widget turns pointer positions into angle steps around the mortar centre (`atan2` difference, wrapped to ±180°).

#### `lab_steps.dart`

```dart
enum LabStepId { table, telescope, done }

class LabSteps extends ChangeNotifier {
  LabSteps(this.game);                       // LabGame
  LabStepId get step;
  GatherResult tapItem(String itemId);       // delegates to game.take(id)
  bool starlightCaught();                    // telescope -> done, once
  LabExit get exitResult;                    // done ? leftWithEssence : left
  Map<String, dynamic> toJson();             // adds 'step' to LabGame's json
  void restore(Object? raw);
}
```

- `table → telescope` happens exactly when `game.allFound` is true (3 different needed items). Repeated taps and decoy taps never change the count (they go through `LabGame.take`).
- `starlightCaught()` is accepted only in `telescope`. A second call returns false, so `magician_essence` and its points are given once (Req 19.9).
- A saved step `table` makes the screen skip the greeting (Req 17.6). The step is stored inside the `lab` map that `FinaleProgress.saveLab` already persists, so no new prefs key exists.

#### `idle_hint.dart`

```dart
class IdleHint {
  IdleHint({this.idleMs = 6000});
  void input(int nowMs);                      // any tap, click, key, drag
  void setActive(bool on, int nowMs);         // false while the room is done, or paused
  IdleState at(int nowMs);                    // {showPointer, speakNow}
}
```

- `showPointer` is true from `lastInput + idleMs` until the next `input`.
- `speakNow` is true once per idle period, the first time `at` is called at or after `lastInput + idleMs` (Req 3.7). The widget passes `bubbleOfHelperOpen` to suppress the spoken line (Req 3.4) without consuming it twice.
- Time is injected, so widget tests use `tester.pump(Duration(...))` on a fake clock and the logic test needs no timers.

#### `tap_carry.dart`

```dart
enum CarryResult { picked, droppedOk, droppedRejected, putBack, ignored }

class TapCarry<I, T> {
  TapCarry(this.resolve);                     // resolve(item, target) -> bool accepted
  I? get picked;
  Set<T> get validTargets;                    // set by the caller for the picked item
  CarryResult tapItem(I item);
  CarryResult tapTarget(T target);
  CarryResult tapElsewhere();
}
```

The drag path and the tap path both call the same `resolve(item, target)`, so the result of a tap sequence equals the result of a drag by construction (Req 5.1, 5.8). One picked item at a time (Req 5.6). A rejected target keeps the item picked (Req 5.7).

#### `goal_line.dart`

```dart
class GoalLineResolver {
  /// Remembers the last text that was present. Missing/empty step text keeps it.
  String resolve(String? stepText);
  static const String placeholder = 'TODO: text from author';
}
```

A text that equals the marker is shown unchanged and never replaced by a fallback (Req 20.4).

#### `hunt_zones.dart`

```dart
class HuntZone { final String id; final bool right; final Rect rect; }  // picture px

class HuntZones {
  HuntZones(this.zones);
  /// Core rect hit wins. Otherwise the nearest enlarged (>=44 px) zone whose
  /// enlarged rect contains the point. At most one result.
  HuntZone? pick(Offset screenPoint, PictureMap map);
  Rect enlarged(HuntZone z, PictureMap map);  // at least 44 x 44 on screen
}
```

It uses the existing `PictureMap` (same cover transform as the background, so zones stay within 2 px of their bundle, Req 9.9).

#### `missing_part.dart` and `crossroads_ticks.dart`

```dart
enum MissingPart { none, herbsOnly, starOnly, neither }  // what the player holds
MissingPart missingPartFor({required bool herbs, required bool star});
Set<String> signsToPulse(MissingPart m);      // herbsOnly -> {sign_wizard}, starOnly -> {sign_yaga}, neither -> both

({bool herbs, bool star}) crossroadsTicks(ArtifactsState satchel);
```

`crossroadsTicks` uses `isCollected('herbal_base')` and `isCollected('magician_part')`. `isCollected` stays true after an item is consumed into the brew, so a tick stays filled (Req 22.4 and 22.8).

`QuestPlan.next()` gets one more result, `hintNeedBoth`, when no need is held and the phase is before the brew. The `need_magician` text in `finale_quest.json` changes to the author's new line; a new key `need_both` is added.

### Widgets (`lib/widgets/play/`)

| Widget | Purpose | Notes |
| --- | --- | --- |
| `GoalLineBar` | One sentence under the Top_Bar. | Placed at `safeTop + TopBar.barHeight`. Uses `Text` from `tr_text.dart` (translating). At most 2 lines on phone portrait. Drawn above `BubbleStage`, below `TopBar`. `AnimatedSwitcher` of 250 ms for the 300 ms rule. |
| `PlayHud` | Column: `GoalLineBar`, 4 px gap, then an optional `ItemStrip`. | One widget so the two never overlap (Req 1.8). The old `ProgressChip` is not used in the hut or the lab any more. |
| `ItemStrip` | 3 slots + counter (`Herbs N/3`, `N/3`). | Slot is grey (`ColorFiltered` saturation matrix) until found, full colour after. Whole strip is a tap target ≥ 44 px (hut: opens the Herbarium). Each slot has a `GlobalKey` so the fly animation knows where to land. |
| `PulseGlow` | Soft additive radial glow, repeating. | Built on `softGlow` from `draw_kit.dart`. Takes a shared `Animation<double>`. Fades in and out within 300 ms. |
| `HandPointer` | Code-drawn hand that moves to a target rect. | Slot `hand_pointer` in `finale_slots.json`. Hides within 300 ms on input. |
| `CatEyes` | Two eyes at a picture position. | States `normal`, `pleased` (green, brighter), `wary` (narrowed, looking away). Uses `EyePair.openness` curve. Ignores pointers. |
| `HerbariumPage` | Book page with 3 cutouts, names, hints, bottom line, optional "Find them". | Cutouts are painted with `ui.Image` source rects from the hut background (see below). Placeholder with the herb name if decoding fails. Scrolls vertically if the text is long. |
| `MortarPanel` | Close-up mortar, pestle, circular arrow, progress ring, particles. | Code-drawn with `draw_kit`; slots `mortar`, `pestle`, `pouch`. Max 30 leaf bits. |
| `TablePanel` | Close-up row of six items. | Lemon, honey, olive oil, lime from `IngredientImage`; flaxseed bottle and maple syrup jar code-drawn (slots `flaxseed_oil_bottle`, `maple_syrup_jar`). |
| `PouchFlight` | Pouch flies to the satchel, three items fly to the book. | Reuses `FlyToBook`. |

#### Herb cutouts (Req 8.3)

`HerbariumPage` and the `ItemStrip` slots use one helper, `HerbCutout`. It loads `cfg.hut.backdrop` once through an `ImageStream` (the same way `_resolveWizardSize` in the lab screen does), then paints `canvas.drawImageRect(image, srcRect, dstRect, paint)` where `srcRect` is the bundle's rectangle in `yaga_kitchen.json`. The destination keeps the source aspect ratio (uniform scale). A soft ink outline is a blurred dark `drawImageRect` pass behind it. On a decode error `HerbCutout` shows `PlaceholderWidget` with the herb name.

### Screens

#### `YagaHutScreen`

- Keeps: backdrop and pan, `PictureMap`, `HutInsideEffects`, `HutLife`, `YagaGuideFigure`, `BubbleStage`, `ExitQuestion`, `TopBar` with `ExitDoorButton`, `SwayingBundle`, `FlyToBook`.
- Removes: `KitchenTable`, `YagaCupboard`, `JarZoom`, `JarSpotsLayer`, `HerbGaps`, aloe leaf, `KitchenGuide`, `JarPlacement`, skeleton pops, `_ingredientList`, `ProgressChip`.
- Adds: `HutSteps`, `HuntZones`, `PlayHud`, `CatEyes`, `MortarPanel`, `IdleHint`, `PulseGlow` on the exit door.
- Baba Yaga's figure uses `GuideLayout`/`chooseGuideSide`, which move from `kitchen_guide.dart` to a new `hut_guide_layout.dart` (these two have no dependency on `KitchenGame`). The pose is `point` in `herbHunt`/`done`, `herbs` in `mortar`.
- **Step content:**
  - `herbHunt`: seven `SwayingBundle`s (the existing widget, ≤ 3° per `sway` config). Other bundles are not drawn as swaying and get no tap. A tap uses `HuntZones.pick` → `HutSteps.tapBundle`.
  - Touch devices: the first tap on a zone shows the cat reaction only; a second tap on the same right bundle while the reaction is shown counts (Req 11.5 to 11.7). Mouse hover drives the reaction directly via `MouseRegion` on the stage. Both go through `CatEyes` state; the "first tap" state is a small field `_armedZoneId` that resets on any other tap.
  - `mortar`: the camera glides to the table (`_pos` animated to `hunt.tableViewX`, ≤ 1 s) and `MortarPanel` opens. Baba Yaga says "Round and round, child. Like stirring porridge." once.
  - `done`: pouch flight, then the done bubble in pages of ≤ 2 sentences; at bubble start ginger, turmeric and aloe fly to the book and `payDoneRewards()` runs.
- **Leaving:** `_leave()` calls `payDoneRewards()` first when the step is `done` (Req 15.8), then pops `HutExit.leftWithBase` (done) or `HutExit.left`.
- **First entry flag:** `KitchenStore` saves `introSeen` (bool) in the same prefs value, set when the herb hunt starts (not when the bubble starts), so leaving earlier repeats the intro (Req 7.6).

#### `WizardLabScreen`

- Keeps: backdrop, pan, mist, Wizard, `LabLife`, `TelescopeView`, vial, telescope zone, door zone, bubbles.
- Removes: `LabItemsLayer`, `ProgressChip`, the 20 s hint timer (replaced by `IdleHint`), the drag hint text is kept.
- Adds: `LabSteps`, `PlayHud` with `ItemStrip` (lemon, flaxseed oil, honey), `TablePanel`, `PulseGlow` on the telescope (replaces `_glowPulse` painter `_TelescopeGlow`, which already has the right look and is reused inside `PulseGlow`), `IdleHint`.
- Entry: after the greeting finishes or is skipped, `_say` the new Wizard line (text key `table_ask` in `finale_lab.json`), and when it starts typing, glide `_pos` to the table (1 to 2 s). A glide that cannot complete is stopped and the Goal_Line stays (Req 17.7). A saved `table` step skips the greeting and the line.
- The `TablePanel` is a modal-looking panel over the table, but not a dialog route (the book guard `BookOverlay.isOpen` must still work). It owns six tappable items in one row; a tap calls `LabSteps.tapItem`. A right item flies to its `ItemStrip` slot (≤ 1 s). A decoy shows the existing `wrong_*` line as a bubble with no ✕ (`autoCloseMs`, `showClose: false`, as `_remarkLine` does today).
- Decoy lines for olive oil, lime and maple syrup already exist in `finale_lab.json`, so they are not marked `TODO`.
- `starlightCaught()` runs `_starlightCaught` as today, then closes the `TelescopeView` after the vial reaches the satchel and sets the step `done`.
- `_leave()` pops `LabExit.leftWithEssence` only when the step is `done` (Req 19.11 and 19.12). Today it checks the satchel; the step check is stricter and equivalent in normal play.

#### `CrossroadsScreen`

- Adds `GoalLineBar` (and tick boxes) under the top bar. Visible when `!_storyActive && !_brewStarted && !_dawn && !_hideOverlays`. While a brew step is active the bar shows that step's line (Req 24) and no ticks.
- The tick line is two inline boxes: the text from data is `Bring ☐ Baba Yaga's herbs and ☐ the Wizard's starlight.`; the `☐` glyphs are replaced by painted boxes (`CheckBoxGlyph` in `recipe_checkbox.dart` style) via a small split on the `☐` character, so the sentence remains whole for the translator.
- `_finaleStep` handles `hintNeedBoth`; `_sayText('keeper_road', ...)` runs the line, then `_pulseSigns` is set from `signsToPulse`, and cleared on the bubble's completion, on a sign tap, or after 10 s (a `Timer`, cancelled in `dispose`).
- The pulse is a `PulseGlow` stack item placed at each sign's anchor from `scene.itemsFor(layout)` (`sign_wizard`, `sign_yaga`), under the signpost, so the signs stay tappable.
- Brew steps: `BrewLayer` and `GiveLayer` get a `TapCarry` each. The `StirPad` counts a tap on the cauldron as one stir step. The Idle_Hint targets are the satchel card, the cauldron, the spoon or the glass (Req 24.9).
- Arrival rule: the missing-part line is said on every arrival from the hut, the laboratory or a road (including a return with the path-specific helper line). It is **not** said directly after the opening story in the same visit (the story just explained the quest); confirmed by the author.

## Data Models

All shapes are additive. The existing keys stay.

### `assets/data/yaga_kitchen.json` (new keys)

```json
"hunt": {
  "zones": [
    { "id": "thyme",    "right": true,  "rect": [640, 95, 681, 195] },
    { "id": "wormwood", "right": false, "rect": [683, 95, 719, 205] },
    { "id": "rosemary", "right": true,  "rect": [721, 105, 744, 190] },
    { "id": "garlic",   "right": false, "rect": [746, 95, 796, 195] },
    { "id": "marjoram", "right": true,  "rect": [798, 105, 838, 205] },
    { "id": "dill",     "right": false, "rect": [1005, 55, 1040, 125] },
    { "id": "hops",     "right": false, "rect": [1042, 60, 1076, 130] }
  ],
  "swayHerbIds": { "thyme": "h1", "wormwood": "h2", "rosemary": "h3", "garlic": "h4", "marjoram": "h5", "dill": "h14", "hops": "h18" },
  "catEyes": { "x": 1079, "y": 160, "gap": 10, "radius": 3, "imageW": 1536, "imageH": 719 },
  "tableViewX": 0.5,
  "mortarGlideMs": 900,
  "grindSteps": 10,
  "circleDeg": 330,
  "tapMaxMs": 300,
  "tapMaxMovePx": 10,
  "maxLeafBits": 30,
  "leafLifeMs": 2000,
  "minHitPx": 44,
  "decoyBubbleMs": 2000,
  "pointsHerb": 5,
  "pointsDecoy": 1,
  "pointsDone": 15,
  "pointsBase": 20
}
```

- Rects are the existing bundle rects, trimmed by 1 to 3 px where neighbours touched, so the data test sees 0 overlap. Dill (`h14`) and hops (`h18`) are the existing code-drawn bundles.
- The garlic decoy is the painted braid `h4` (confirmed by the author).
- `catEyes` holds the author's numbers in `yaga_hut_inside.webp` pixels (1536 x 719): the left eye is at (`x`, `y`) = (1079, 160), the right eye is `gap` = 10 px to its right at (1089, 160), and the eye radius is about 3 px. They sit on the black cat painted on the shelf above the pumpkin, right of the window. `CatEyes` is drawn over those painted eyes with the same cover transform as the background.
- New `texts` keys (values are the author's words from the requirements, copied word for word): `hut_intro`, `goal_herbHunt`, `goal_mortar`, `herb_found_thyme`, `herb_found_marjoram`, `herb_found_rosemary`, `decoy_dill`, `decoy_garlic`, `decoy_hops`, `decoy_wormwood`, `mortar_start`, `done_bubble`, `base_ready`, `herbs_counter`, `find_them`, `herbarium_name_*`, `herbarium_hint_*`, `herbarium_bottom`.
- Not supplied by the author → value is exactly `TODO: text from author`: `idle_herbHunt`, `idle_mortar`, `idle_done` (Baba Yaga's repeat lines), `slot_label_thyme`, `slot_label_marjoram`, `slot_label_rosemary` (screen reader labels). The ribbon label of the new book tab is supplied: `herbarium_tab_label` is "Herbarium".
- The old texts (`step1..step5`, `*_again`, `borscht`, `base`, `chip_label`) and the keys only they used (`jars`, `jarSpots`, `bucket`, `vessels`, `chop`, `rubbish`, `aloe`, `shelves`, `beam`, `pop`) are removed together with their code (Req 16.3), unless a remaining test or screen still reads them. `back_from_yaga_base`, `exit_*` and the `guide`, `door`, `spider`, `peeks`, `walk`, `sway`, `sounds`, `timings` blocks stay.

### `assets/data/finale_lab.json` (new keys)

```json
"table": {
  "order": ["lemon", "honey", "olive_oil", "lime", "flaxseed_oil", "maple_syrup"],
  "glideMs": 1500,
  "toTelescopeMs": 1500,
  "minItemPx": 44
},
"texts": {
  "table_ask": "Lemon, flaxseed oil and honey wait on my table. Bring them, then we catch some starlight.",
  "goal_table": "Take lemon, flaxseed oil and honey from the Wizard's table.",
  "goal_telescope": "Catch the starlight: turn the telescope rings.",
  "starlight": "Starlight caught. Go — the Water Spirit is waiting.",
  "idle_table": "TODO: text from author",
  "idle_telescope": "TODO: text from author",
  "idle_done": "TODO: text from author"
}
```

The six `items` entries keep `id`, `name`, `correct`, `line_key`; their old shelf `rect` values are no longer used by the screen and are removed with `LabItemsLayer`. The old `ask`, `hint`, `found_all` texts are removed with their code. `starlight` changes to the author's new line.

### `assets/data/finale_quest.json`

```json
"texts": {
  "need_magician": "You have Baba Yaga's herbs. The Wizard still owes you his starlight.",
  "need_herbs": "Starlight, yes — but the herbs are still at Baba Yaga's.",
  "need_both": "The recipe needs two halves: herbs from Baba Yaga and starlight from the Wizard.",
  "goal_ticks": "Bring ☐ Baba Yaga's herbs and ☐ the Wizard's starlight.",
  "idle_brew": "TODO: text from author"
}
```

The brew goal lines (warm, herbs, stir, starlight, give) go in `finale_brew.json` under `texts`, with the exact wording from Requirement 24.

### `assets/data/play_clear.json` (new, shared)

```json
{
  "idleMs": 6000,
  "pulse": { "periodMs": 1600, "fadeMs": 250, "doneGapMaxMs": 2000 },
  "hand": { "hideMs": 250 },
  "goalLine": { "gapPx": 4, "maxLinesPhone": 2 },
  "signPulseMaxMs": 10000,
  "texts": { "goal_done": "Done! Go back to the crossroads." }
}
```

### `assets/data/finale_slots.json` (new slots)

`mortar` (`assets/images/finale/mortar.webp`, as Req 14.13 requires), `pestle`, `pouch`, `flaxseed_oil_bottle`, `maple_syrup_jar`, `hand_pointer`. Paths are `assets/images/finale/<slot>.webp`. Files are supplied by the author; until then the code drawing shows.

### `assets/data/journal.json`

`yaga_base` gets `"award_text": "Herbal base ready"`. `JournalEntryDef` gets an optional `awardText`; `JournalState.complete` passes `def.awardText ?? def.text` to the `PointsAward`, so `PointsFloat` reads `+20 · Herbal base ready`. Entries without `award_text` behave as before.

### Saved state

| Key | Content | Change |
| --- | --- | --- |
| `yaga_kitchen_progress` | `{v:2, step, found[], penalised[], grind, rewards, introSeen}` | New format. Old format migrates by `baseTaskDone`. Key name unchanged, so `resetSavedProgress` keeps working. |
| `finale_progress` → `lab` map | `LabGame` json + `step` | `step` added. |
| `artifacts_progress`, `journal_progress` | unchanged | – |

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

Prework reflection: the idle-hint, tap-carry and text-loader properties are universal over generated input. The hut step order (6.1, 6.7, 6.8) and the "mortar iff 3" rule (6.5, 12.7) are kept as two properties because one is about every event and the other about the count. The decoy rule is two properties because the hut and the laboratory use different engines (`HutSteps` and `LabGame`). Properties for the table counter and `LabSteps` order were merged into one. UI layout, timing of animations, screenshots and removal of old files are covered by example and smoke tests, not properties.

### Property 1: Hut steps only move forward, one at a time

*For any* sequence of 1 to 50 events (bundle taps on any zone id or on an unknown id, grind steps, and restores of arbitrary saved values), after every event the `HutSteps` index is greater than or equal to its previous value and at most one higher, and an event that does not belong to the current step leaves `found` and `grindSteps` unchanged.

**Validates: Requirements 6.1, 6.7, 6.8, 26.1**

### Property 2: The mortar opens exactly when three different right bundles are found

*For any* sequence of bundle taps (right bundles, decoys and unknown ids, with repeats), the Mortar is open if and only if exactly 3 different right bundles have been found; with 0, 1 or 2 found it is closed, and a repeated tap on a found bundle never raises the count.

**Validates: Requirements 6.5, 12.7, 14.12, 26.2**

### Property 3: Saved hut state is always normalised and round-trips

*For any* raw saved value (valid new format, old format, random JSON, wrong types, unknown step names) and any `baseTaskDone` flag, `restore` gives a valid step without throwing; garbage gives `herbHunt`; the old format gives `done` when `baseTaskDone` is true and `herbHunt` otherwise; and for any reachable state, `restore(toJson())` gives the same step, found set and grind steps.

**Validates: Requirements 6.2, 6.3, 6.4, 6.9, 16.5, 16.6, 16.7**

### Property 4: A decoy bundle costs at most one point and herbs pay once

*For any* sequence of taps on the seven bundles with any starting score, each decoy lowers the score by at most 1 in total, the total deduction is at most 4, the score never goes below 0, each right bundle adds exactly 5 points once, and a repeated tap on a decoy still reports `decoyAgain` with no further deduction.

**Validates: Requirements 12.3, 12.5, 13.6, 13.7, 13.8, 13.10, 26.3**

### Property 5: Laboratory steps and decoy items

*For any* sequence of taps on the six table items (with repeats), `LabSteps` leaves `table` if and only if exactly 3 different needed items have been found, never moves back or skips, ignores `starlightCaught` before `telescope`, each decoy item lowers the score by at most 1 in total (at most 3 in all), and the score never goes below 0.

**Validates: Requirements 17.2, 18.6, 18.7, 18.8, 18.9, 18.11, 26.3, 26.4**

### Property 6: Mortar progress is monotonic, capped and frozen at 100 percent

*For any* sequence of pointer inputs (angle steps of either sign, lifts with partial circles, taps), `grindSteps` never decreases, never exceeds 10, a stroke whose total travel stays under 330 degrees adds nothing when lifted, and once 10 is reached further input changes nothing.

**Validates: Requirements 14.4, 14.5, 14.9, 14.10, 14.11**

### Property 7: A tap sequence gives the same result as a drag

*For any* sequence of tap operations on a `TapCarry` (tap item, tap target, tap elsewhere), at most one item is picked at a time; tapping a valid target after picking item `x` gives exactly the result of `resolve(x, target)`, which is also what a drag of `x` onto that target gives; tapping elsewhere or a second item changes nothing; tapping the picked item again puts it back.

**Validates: Requirements 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8, 24.10**

### Property 8: The idle hint follows the last input

*For any* list of input times and any query time `t` in a room that is not done, the pointer is shown if and only if `t - lastInput >= 6000 ms`; the spoken repeat is due at most once per idle period; every input hides the pointer and restarts the count from zero.

**Validates: Requirements 3.1, 3.3, 3.6, 3.7, 26.7**

### Property 9: A tap reaches exactly one hunt zone and never loses a bundle's core

*For any* supported screen size, pan position and tap point, `HuntZones.pick` returns at most one zone; a point inside a bundle's core rectangle returns that bundle even when neighbouring enlarged zones overlap it; every enlarged zone is at least 44 x 44 px on screen; and a point outside every enlarged zone returns nothing.

**Validates: Requirements 9.2, 9.3, 9.6, 9.7, 9.9**

### Property 10: Crossroads ticks match the parts that were collected

*For any* sequence of collect and consume operations on the satchel (in any order, with unrelated items mixed in), the first tick is filled if and only if the herbal base was collected, the second if and only if the Magician's part was collected, and consuming a part into the brew never empties its tick; the number of filled ticks equals the number of parts collected.

**Validates: Requirements 22.2, 22.3, 22.4, 22.5, 26.5**

### Property 11: The goal line never loses its text

*For any* sequence of step texts where some are missing or empty, the resolver shows the latest present text, or the placeholder `TODO: text from author` when none exists yet, and a text equal to the marker is shown unchanged.

**Validates: Requirements 1.5, 20.4**

### Property 12: Texts round-trip through the data file

*For any* string (including the marker `TODO: text from author`, punctuation, the em dash and the `☐` glyph), writing it into the play-clear data shape and loading it gives the identical string, and no fallback replaces it; replacing a marker with a supplied text changes the displayed text with no code change.

**Validates: Requirements 20.1, 20.4, 20.5, 1.4**

## Error Handling

| Situation | Behaviour |
| --- | --- |
| `yaga_kitchen.json` `hunt` block missing or invalid | `YagaKitchenConfig` keeps its current rule: the loader throws, the screen stays a dark room with the Top_Bar (as today). A data test catches it. |
| A text key missing in the data | `GoalLineResolver` keeps the previous line or shows the placeholder; bubbles show the placeholder text (`kMissingText` pattern already used by the hut). Never a crash. |
| Text value equals `TODO: text from author` | Shown unchanged, scene continues (Req 20.4). |
| Hut backdrop cannot be decoded | `HerbCutout` shows a labelled placeholder per herb; names, hints and the bottom line still show; the page is still closable (Req 8.9). |
| A `SlotArt` picture is missing | Silent fallback to the code drawing (existing behaviour). |
| Sound file missing (purr, grind, chime) | Skipped silently; `AudioService.playOnce` is already best effort. Sound off plays nothing (Req 25.8). |
| Saved hut state unreadable | Treated as no save → `herbHunt`; the Journal is untouched (Req 16.7). |
| Camera glide interrupted (screen left or resized) | Glide stops, step and Goal_Line stay (Req 17.7). All timers and controllers are cancelled in `dispose`. |
| Book already open when the hut wants to open it | `BookOverlay.open` is a no-op by its guard; the hut starts the hunt on the next close anyway (a flag, not the open result). |
| Leaving mid-animation | `payDoneRewards()` is idempotent and runs before the pop. |
| Two voices at once | One bubble per `tag` as today, plus the existing `VoiceService` rule. The decoy bubble replaces the previous decoy bubble (Req 13.9). |
| Touch first-tap state stale | Reset on any other tap, on a step change, and on `dispose`. |

## Testing Strategy

Property-based testing applies to the pure game logic (step machines, scoring rules, mortar maths, tap carry, idle clock, zone picking, tick function, text round trip). It does not apply to layout, animation, screenshots, file removal or build checks; those use example, widget and smoke tests.

### Property tests

- **Library:** the project helper `propTest` and `Gen` from `test/helpers/prop_test.dart` (seeded `Random`, failure message names the seed). No package is added.
- **Iterations:** at least 100 per property (200 for properties 1, 2 and 6).
- **Tag each test** with `// Feature: play-clear, Property N: <text>` and `// **Validates: Requirements ...**`, matching the style of the existing `*_prop_test.dart` files.
- **Each property is one `propTest`.**

| Property | File |
| --- | --- |
| 1, 2, 3, 4 | `test/game/hut_steps_prop_test.dart` |
| 5 | `test/game/lab_steps_prop_test.dart` |
| 6 | `test/game/mortar_game_prop_test.dart` |
| 7 | `test/game/tap_carry_prop_test.dart` |
| 8 | `test/game/idle_hint_prop_test.dart` |
| 9 | `test/game/hunt_zones_prop_test.dart` |
| 10 | `test/game/crossroads_ticks_prop_test.dart` |
| 11, 12 | `test/data/play_texts_prop_test.dart` |

Generators: `HutSteps` events draw from the 7 zone ids, unknown ids, `grind`, and `restore` of random JSON built with `Gen`. Tests use `MemoryKitchenLedger` from `test/helpers/kitchen_rig.dart` (updated to the new config) and a `LabGame` with the same in-memory ledger and `RecipeStore.forTesting()`.

### Unit and widget tests (examples)

- **Data tests:** exactly 7 hunt zones, 3 right, 4 decoy, 0 overlap by area (Req 26.10); every `TODO: text from author` listed in Requirement 20.3 is present and no other text is the marker; no Cyrillic character in `lib`, `assets/data`, `test` and `.kiro` (Req 20.6); `pubspec.yaml` lists `assets/images/finale/`; `lib/game/` files import no `package:flutter/material.dart`, `widgets.dart` or `painting.dart` (Req 6.10) except the files that already use `dart:ui` types.
- **Goal line tests (Req 26.6):** for each step of the hut, laboratory and crossroads, the shown text equals the text in the data file word for word, at 1280x800 and 390x844, with no overlap with the strip and with a bubble open.
- **Idle hint widget test (Req 26.7):** fake clock; no hint at 5 s 999 ms, hint at 6 s 0 ms, any input resets.
- **Tap fallback widget tests (Req 26.8):** mortar tap, table item tap, telescope ring tap, and each brew step (herbs, starlight, spoon, elixir, stir) reach the same result as the drag.
- **Keeper tests (Req 26.9):** three lines word for word; the pulse starts with the line and stops on bubble close, tap or 10 s.
- **Hut flow tests:** first entry bubble → Herbarium → hunt start once; re-entry skips both; cat eyes states; touch two-tap rule; decoy bubble auto-close at 2 s ±0.2 s and replacement; mortar start bubble; done rewards once across a reload; `HutExit.leftWithBase` also when leaving mid-animation.
- **Lab flow tests:** greeting → table line → glide; saved `table` skips the greeting; panel shows six items ≥ 44 px in one row at both sizes; telescope close-hint arrows; `LabExit` result by step.
- **Existing tests:** `yaga_kitchen_hut_test.dart`, `kitchen_guide_prop_test.dart`, `yaga_hut_placement_test.dart` and the old-gathering parts of `yaga_kitchen_prop_test.dart`, `yaga_kitchen_test.dart` and `herbal_base_item_test.dart` cover only removed code and are removed or rewritten with it. `kitchen_vessels_test.dart` stays because `kitchen_vessels.dart` is still imported by `lab_items_layer.dart`, `ingredient_image.dart` and others (the old `LabItemsLayer` import goes away with it; the file is kept if any other import remains, otherwise removed with its test). `lab_screen_test.dart`, `telescope_lab_test.dart` and `wizard_lab_test.dart` are updated to the new table flow.
- **Screenshots (Req 26.11 to 26.15):** a test-driven script writes 22 PNGs to `build/play_clear_shots/` (11 views × 1280x800 and 390x844) using the existing paint probe helper pattern in `test/helpers/paint_probe.dart`. `build/` is git-ignored, so the files are not committed. Missing ones are listed in the task notes.
- **Run policy (Req 26.14):** each task runs only its own tests; the full `flutter test` and `flutter analyze` run once at the end.

### Old-code removal plan (Req 16, 21)

Remove only what no remaining file or test imports (checked with the import scan above):

- Hut only: `yaga_cupboard.dart`, `kitchen_table.dart`, `jar_zoom.dart`, `hut_spots.dart`, `herb_motion.dart`, `jar_placement.dart`, `kitchen_guide.dart` (after `GuideLayout` moves), `skeleton_pop.dart` (if unused), and the `KitchenGame` class.
- Kept because they are imported elsewhere: `yaga_kitchen.dart` (`KitchenLedger`, `GatherResult`), `kitchen_vessels.dart`, `ingredient_image.dart`, `fly_to_book.dart`, `hut_inside_effects.dart`, `hut_life.dart`, `hut_hit.dart` (`PictureMap`; `HitArea`/`activeAreas` go).
- Lab: `lab_items_layer.dart` goes; `labRectOnScreen` and `kMinHit` (used by the lab screen) move to `lab_geometry.dart`.
- Lab air sparkles: remove `LabLifePlan.airSparkles`, their painting in `LabLife` and their test cases. `lab_plans.dart` and its test stay because the jack-o'-lanterns and `beamSparkles` still use the plan.

## Open points for the author

1. **Decoy lines (2 s):** the author's 2 s display time for hut decoy lines is applied to those bubbles only; every other bubble keeps the 5 s dialogue rule.
