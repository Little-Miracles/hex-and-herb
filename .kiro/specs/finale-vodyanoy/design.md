# Design Document: finale-vodyanoy

## Overview
> Update 1 Dec: the `Print / Save as PDF` button in the book is off (`BookOverlay.printInBook = false`). The text-only page is not needed, the keepsakes are printed on the treasures plate, and after the browser's print dialog was closed from the book the game screen turned grey. The code and its tests stay behind the switch.


This design closes the story of the first guest, Vodyanoy. It adds four pieces of play (the laboratory gathering, the telescope, the brew at the crossroads, the give step), a feedback layer (reasons on awards, progress chip, completion banner, gold seal), a finished book (recipe card, grey-to-colour recipe, score, print), and a dawn ending with `Play again`.

Design principles, taken from the existing code and the steering rules:

- **Rules without UI.** Every new rule set is a plain Dart class in `lib/game/` with no widgets (like `KitchenGame`). Screens and widgets only call it and draw its state. This is what the property tests exercise.
- **One ledger.** All points go through `JournalState` (`KitchenLedger` / `record` / `complete`). Nothing else writes points.
- **One recipe record.** Found ingredients live in `RecipeStore` ticks (the kitchen already writes them with `setTicked`). The laboratory writes `lemon`, `flaxseed_oil`, `honey` in the same place. The Recipes tab only reads it (Req 10.6).
- **Data, not code.** Texts, item rectangles, gauge numbers, stage timings and picture slots live in JSON under `assets/data/`. The quest chain is keyed by the guest id `vodyanoy`.
- **Picture or code drawing.** Every code-drawn object is wrapped in one `SlotArt` widget that shows a picture from the Slot_Config when the file exists, else the code drawing (Req 15).
- **Drawing rules.** Every new code painter follows `.kiro/steering/drawing.md` (Req 11).

### What the existing code gives us (verified by reading it)

| Area | Existing fact | Consequence for the design |
|---|---|---|
| Gathering | `KitchenGame` has `_gathered`, `_penalised`, `GatherResult {right, wrong, wrongAgain, ignored}`, `KitchenLedger.record(id, text:, points:)` | `LabGame` reuses `KitchenLedger`, `GatherResult` and the same rule (right `+5`, wrong `-1` once per item). No second ledger. |
| Ledger | `JournalState.record` clamps the score at 0; a duplicate id returns false; `complete(id)` uses `def.pointsFor(attempt)`; `lastAward` is `PointsAward(serial, points)` with no text | `PointsAward` gets `text`, `kind` and `shown` (see Journal changes). |
| Journal data | `magician_essence` has `"points": []`; `guest_vodyanoy` has `[30]` | `journal.json` is changed to `[20]` for `magician_essence`. |
| Recipes | `recipes.json` has `"card": ""`; ingredient ids `aloe_gel, ginger, turmeric, thyme, marjoram, rosemary` (yaga) and `lemon, flaxseed_oil, honey` (magician) | Fill `card`; the Recipes tab (today an empty `SizedBox`) gets a real widget. Lab ticks the three magician ids. |
| Ingredient pictures | `IngredientImage` has `glow` + `kMagicianGlow`; `lemon`, `honey`, `olive_oil`, `lime` exist as webp; `marjoram` is code-drawn; `FlaxseedOilBottle`, `MapleSyrupJar` exist in `kitchen_vessels.dart` | No new ingredient art. The lab and recipe page draw flaxseed/maple/marjoram through existing widgets. |
| Lab to crossroads | The Wizard road does `pushReplacementNamed('/wizard-lab')`. A replaced route completes the original `pushNamed` future with the result of the route that replaced it. The lab today pops with no result. | The lab pops `LabExit`; `CrossroadsScreen._openRoute` already awaits the future and can read it. No change to `WizardRoadScreen`. |
| Exit texts | `wizard_road.json` already has `exit_question: "Back to the crossroads?"`, `exit_yes: "Yes"`, `exit_stay: "Stay"` and the lab uses `ExitQuestion` | The confirm / cancel labels in Req 4 are these existing keys (confirmed by the author). They are reused. |
| Crossroads | `CrossroadsScreen` has `_sayText`, `_say`, `_bubbles`, `_guestKey` (`GuestStage` with `openWindow`, `showCard`, `closeAndWait`), `_runHutReturn`, `_openRoute` that reads `HutExit` / `WizardExit` | The brew and give steps are new layers driven from here. Return lines extend `_openRoute`. |
| Guest window | `GuestStage` loops the shiver (33..40..33) after the turn; `startWaiting` shows him waiting | Needs two small additions: `reopenForGive()` and `playWarm()` (see Vodyanoy). |
| Reset | `resetSavedProgress()` removes five prefs keys and runs only before `load()` in `main()`; singletons are not cleared in memory | A new `resetAll()` clears keys **and** the in-memory singletons (Play again). |
| Debug jumps | Hand-written `IconButton`s in `title_screen.dart` under `kDebugMode`; no data-driven list | Four new `IconButton`s + handlers, same style. |
| Tests | `test/helpers/prop_test.dart` has `propTest(name, body(Random), iterations: 100, seed: 42)` and `Gen` | All property tests use it. |
| Web code | No `dart:html` anywhere in `lib/` | Print uses one conditional import pair (stub + web). |

## Architecture

```mermaid
flowchart TD
  subgraph data[assets/data]
    FQ[finale_quest.json<br/>guest id vodyanoy]
    FL[finale_lab.json<br/>items, telescope, texts]
    FB[finale_brew.json<br/>gauge, brew, give, texts]
    FS[finale_slots.json<br/>picture slots]
    RJ[recipes.json card]
    JJ[journal.json]
  end
  subgraph game[lib/game/finale]
    QP[QuestPlan]
    LG[LabGame]
    TG[TelescopeGame]
    WG[WarmthGame]
    BG[BrewGame]
    GG[GiveGame]
    FP[FinaleProgress]
  end
  subgraph core[existing]
    JS[JournalState]
    RS[RecipeStore]
    AS[ArtifactsState]
  end
  subgraph ui[screens and widgets]
    LAB[WizardLabScreen]
    TV[TelescopeView]
    CR[CrossroadsScreen]
    BL[BrewLayer]
    GV[GiveLayer]
    BK[BookOverlay]
    DW[DawnScreen state of Crossroads]
    SA[SlotArt]
  end
  FQ --> QP
  FL --> LG
  FL --> TG
  FB --> WG
  FB --> BG
  FB --> GG
  FS --> SA
  LG --> JS
  LG --> RS
  TG --> JS
  TG --> AS
  WG --> JS
  BG --> JS
  BG --> AS
  GG --> JS
  GG --> AS
  FP --> QP
  LAB --> LG
  LAB --> TV
  TV --> TG
  CR --> BL
  CR --> GV
  BL --> WG
  BL --> BG
  GV --> GG
  BK --> JS
  BK --> RS
  CR --> DW
```

### New and changed files

New, `lib/game/finale/` (no widgets):

- `finale_progress.dart`: `FinaleProgress` (persisted phase flags) and `FinalePhase`.
- `quest_plan.dart`: `QuestPlan`, `QuestDef` (data of one guest) and `QuestPlan.crossroadsAction(...)`.
- `lab_game.dart`: `LabGame` (gathering rules).
- `telescope_game.dart`: `TelescopeGame` (two rings, ±8°).
- `warmth_game.dart`: `WarmthGame` (gauge, green timer, red burst).
- `brew_game.dart`: `BrewGame` (base, three stirs, magician part).
- `give_game.dart`: `GiveGame` (oil first).
- `lab_exit.dart`: `enum LabExit { left, leftWithEssence }`.
- `progress_reset.dart` extension: `resetAll()`.

New, `lib/data/`:

- `finale_config.dart`: parses `finale_lab.json`, `finale_brew.json`, `finale_quest.json`.
- `slot_config.dart`: parses `finale_slots.json`.

New, `lib/widgets/finale/` (one small widget per file):

- `slot_art.dart`: `SlotArt` (picture or code drawing).
- `progress_chip.dart`, `completion_banner.dart`, `gold_seal.dart`.
- `lab_items_layer.dart`: the six items on the lab picture with name tags and sway.
- `telescope_view.dart`, `telescope_painters.dart`.
- `cauldron.dart` (code drawing + `CauldronArt`), `warmth_gauge.dart`, `dragon_flame.dart`, `satchel_strip.dart`, `stir_pad.dart`, `brew_layer.dart`.
- `give_layer.dart`, `finale_vessels.dart` (spoon, elixir glass, starlight vial; added to or next to `kitchen_vessels.dart`).
- `recipes_tab.dart`, `print_page.dart` (HTML builder, pure), `print_service.dart`, `print_service_web.dart`, `print_service_stub.dart`.
- `dawn_overlay.dart`.

Changed:

- `lib/game/journal_state.dart`, `lib/widgets/points_float.dart`, `lib/widgets/score_counter.dart`, `lib/widgets/journal_page.dart`, `lib/widgets/book_overlay.dart`, `lib/widgets/book_button.dart` (shows banner host), `lib/screens/yaga_hut_screen.dart` (progress chip only), `lib/screens/wizard_lab_screen.dart`, `lib/screens/crossroads_screen.dart`, `lib/widgets/guest_stage.dart`, `lib/screens/title_screen.dart`, `lib/data/progress_reset.dart`, `lib/game/artifacts_state.dart` (reset only), `pubspec.yaml` (asset folders), `assets/data/*.json`, `devpost/build-log.md`, new `.kiro/steering/drawing.md`.

No new packages (Req 14.10).

## Components and Interfaces

### 1. Journal changes (Req 1, 3.9, 8.8)

`PointsAward` is extended; the old two-argument constructor keeps working so current tests and call sites stay valid.

```dart
enum AwardKind { points, newTask, taskDone }

@immutable
class PointsAward {
  const PointsAward(this.serial, this.points,
      {this.text = '', this.kind = AwardKind.points, int? shown})
      : shown = shown ?? points;
  final int serial;
  final int points;   // really applied to the score (after the 0 clamp)
  final int shown;    // what the player is told (the penalty before the clamp)
  final String text;  // the text the event was recorded with
  final AwardKind kind;
}
```

Rules in `JournalState`:

- `record(id, text, points)`: the float is emitted whenever `points != 0` (also when the clamp took nothing, Req 1.10). `points` of the award is the applied value; `shown` is the requested value; `text` is the recorded text.
- `open(id, announce: true)`: emits `PointsAward(serial, 0, text: def.text, kind: AwardKind.newTask)`.
- `complete(id)`: emits `PointsAward(serial, earned, text: def.text, kind: AwardKind.taskDone)` and also sets a new notifier `lastCompleted = TaskDone(serial, id, def.text)` for the banner. A task with 0 points still sets `lastCompleted`.
- Score never below 0 is unchanged: `record` already clamps; `deduct` already clamps. Nothing is added to the score on a duplicate id.
- `reset()` (new): clears `_entries`, `_score`, `_defs`, notifiers, sets `_loaded = false` and calls `load()`.
- `signedText(PointsAward)` is a pure function in `points_float.dart`: `+5 · Herb found: Thyme`, `−1 · Not this one: Dill` (U+2212 minus, absolute number, " · " separator), and `New task: <text>` for `newTask`.

`ScoreCounter` keeps using `points` (the applied value) for its count-up, so a clamped penalty does not move the number.

`journal.json`: `magician_essence` `"points": [20]`, text unchanged.

### 2. Reasons on the float, progress chip, banner, seal (Req 1)

- `PointsFloat` builds its label from `signedText(award)` (2 s, `IgnorePointer`). Two lines: the big number on top, the reason under it (as asked), so the visible text is `+5` over `Herb found: Thyme`; a single string `signedText` is exposed for tests and for the semantics label.
- `ProgressChip` (`lib/widgets/finale/progress_chip.dart`): `ProgressChip({label, found, total})`. It shows `"$label $found/$total"`. Hidden (`SizedBox.shrink` with a 300 ms fade) when the host passes `null`. Placement: a `Positioned` under `TopBar.barHeight + safe-area top + 6`, centered, `maxWidth` 90% of the screen, so it never overlaps the bar on any layout. Labels come from data: `Herbal base` is in `yaga_kitchen.json` (new key `chip_label`), `The Magician's part` in `finale_lab.json` (`chip_label`).
- Kitchen: `YagaHutScreen` listens to `KitchenGame` (already a `ChangeNotifier`) and shows the chip while `stage == gathering` with `found = gathered.length`, `total = cfg.required.length`. Nothing else in the hut changes.
- `CompletionBanner`: a host widget placed in `BookButton`'s overlay layer (the same place as `PointsFloat`, so it exists on every screen with the book). It listens to `JournalState.lastCompleted`, shows `Task completed: <text>` for 2 s, `IgnorePointer`, fades in and out. The prefix is data: `journal.json` gets `"task_completed_prefix": "Task completed:"` and `"new_task_prefix": "New task:"`.
- `GoldSeal` (`gold_seal.dart`): a `CustomPaint` of a wax-like gold seal following the drawing rules (radial gradient body lit top-left, a rim darker on the lower right, a specular streak, a star embossed, a tiny contact shadow). It is wrapped in `SlotArt('seal')`. `JournalPage` shows the seal on a done task and a red minus (`Icons.remove_circle`, red) on an entry whose points are negative; every entry has exactly one marker (Req 9.4). Open tasks (not done) show an empty ring so they still have a marker state; the "exactly one marker" rule applies to entries shown as events or tasks and is tested on the finished book where all tasks are done.
- Score at the bottom: `JournalPage` shows `Score: N` as the last row of the content, using `journal.json` `score_label` (today `"Score"`) with a colon added by the page. If the current top-of-page score stays, the bottom row is added, not moved.

### 3. Picture slots (Req 15)

`assets/data/finale_slots.json`:

```json
{
  "slots": {
    "cauldron":    { "path": "assets/images/crossroads/cauldron.webp" },
    "vial":        { "path": "assets/images/finale/vial.webp" },
    "spoon":       { "path": "assets/images/finale/spoon.webp" },
    "elixir_glass":{ "path": "assets/images/finale/elixir_glass.webp" },
    "telescope_view": { "path": "assets/images/finale/telescope_view.webp" },
    "gauge":       { "path": "assets/images/finale/gauge.webp" },
    "seal":        { "path": "assets/images/finale/seal.webp" }
  }
}
```

A slot with no `path` (or an empty string) always uses the code drawing (Req 15.8).

```dart
class SlotArt extends StatelessWidget {
  const SlotArt({super.key, required this.slot, required this.width,
      required this.height, required this.fallback, this.overlay});
  final String slot;         // id in finale_slots.json
  final double width, height;
  final Widget fallback;     // the code drawing, same box
  final Widget? overlay;     // animated parts drawn in code over the picture
}
```

Behaviour:

- Looks up the path in `SlotConfig`. It checks existence with `rootBundle.load(path)` once per path (cached in a static `Map<String, Future<bool>>`), so a missing file never throws into the UI and is not retried every frame.
- Picture present: `SizedBox(width, height)` with `Image.asset(path, fit: BoxFit.contain)`; uniform scale only, bottom-center aligned inside the same box as the code drawing, so size and position are identical (Req 15.3). The `overlay` (liquid level, beam, glow, needle) is stacked above it (Req 15.7).
- Picture missing or `errorBuilder` fires: shows `fallback`. No error text and no placeholder (Req 15.4); this differs on purpose from the labelled placeholder used for scene art.
- Interaction (taps, drags) is attached **outside** `SlotArt` by the caller, so it is the same in both cases (Req 15.6).
- A debug log line (debug mode only, like `PlaceholderWidget`) lists a slot whose picture is missing, so the task notes can list them (Req 12.8).
- `pubspec.yaml` lists `assets/images/finale/` and `assets/data/` (already listed). The folder gets a `.gitkeep` so the asset entry is valid before any picture exists. Size limit: at most 150 KB per sprite (Req 15.10), checked by a test that scans the folder.

#### Picture slot table (Req 15.9)

Sizes are fractions of the displayed backdrop height (crossroads, lab) or of the host box (telescope view, vessel icons), measured the same way for the picture and the code drawing. Positions are anchors (fractions of the backdrop, x and y, bottom-center unless noted). All values are defaults the author will tune in JSON.

| Slot id | Object | Picture path | Aspect (w/h) | Size | Position / anchor | Where drawn |
|---|---|---|---|---|---|---|
| `cauldron` | Cauldron on a tripod | `assets/images/crossroads/cauldron.webp` | 1.0 | 0.22 of backdrop height (`landscape`); per layout in `finale_brew.json` | in front of the stump, anchor `{x: 0.5, y: 0.66}` (landscape); per layout | Crossroads, brew layer |
| `vial` | Starlight vial (crystal) | `assets/images/finale/vial.webp` | 0.5 | 0.16 of the telescope-view height; in the lab picture 0.07 | on the lab table beside the telescope, anchor from `finale_lab.json` `vial`; in the telescope view: bottom-right of the stage | Telescope view and the lab table; later the satchel card icon |
| `spoon` | Spoon of flaxseed oil | `assets/images/finale/spoon.webp` | 1.6 | 0.16 of the window height | in front of Vodyanoy, left of the glass, anchor `{x: 0.38, y: 0.92}` of the guest window | Give step |
| `elixir_glass` | Elixir glass | `assets/images/finale/elixir_glass.webp` | 0.75 | 0.20 of the window height | in front of Vodyanoy, right of the spoon, anchor `{x: 0.62, y: 0.92}` of the guest window | Give step |
| `telescope_view` | Telescope close-up (brass rim, sky, lens, rings frame) | `assets/images/finale/telescope_view.webp` | 1.0 | `min(screen width * 0.9, screen height * 0.78)` square | screen center, under the top bar | Telescope view |
| `gauge` | Warmth gauge (glass tube with brass caps) | `assets/images/finale/gauge.webp` | 0.22 | 0.30 of the backdrop height | right of the cauldron, anchor `{x: 0.66, y: 0.66}`; per layout | Crossroads, brew layer |
| `seal` | Gold seal | `assets/images/finale/seal.webp` | 1.0 | 28 px (tonight page), 44 px (banner) | left of the task text in the Tonight tab | Journal page, completion banner |

Notes: the cauldron keeps the path from Req 5. Coloured parts that must stay alive under a picture (liquid colour and level in the cauldron, the needle, the beam, the vial fill, the glow) are drawn in code in the `overlay` with their own anchors inside the slot box, listed in each component below.

### 4. The laboratory (Req 2, 3, 4)

#### 4.1 Data: `assets/data/finale_lab.json`

```json
{
  "guest": "vodyanoy",
  "chip_label": "The Magician's part",
  "points_right": 5,
  "points_wrong": 1,
  "hint_after_sec": 20,
  "tag_ms": 2000,
  "wrong_bubble_ms": 2000,
  "required": ["lemon", "flaxseed_oil", "honey"],
  "items": [
    { "id": "lemon",        "name": "Lemon",         "correct": true,  "draw": "picture",
      "rect": [0, 0, 0, 0] },
    { "id": "flaxseed_oil", "name": "Flaxseed oil",  "correct": true,  "draw": "flaxseed_oil_bottle", "rect": [0,0,0,0] },
    { "id": "honey",        "name": "Honey",         "correct": true,  "draw": "picture", "rect": [0,0,0,0] },
    { "id": "olive_oil",    "name": "Olive oil",     "correct": false, "draw": "picture", "line_key": "wrong_olive_oil", "rect": [0,0,0,0] },
    { "id": "lime",         "name": "Lime",          "correct": false, "draw": "picture", "line_key": "wrong_lime", "rect": [0,0,0,0] },
    { "id": "maple_syrup",  "name": "Maple syrup",   "correct": false, "draw": "maple_syrup_jar", "line_key": "wrong_maple_syrup", "rect": [0,0,0,0] }
  ],
  "picture": { "width": 0, "height": 0 },
  "telescope": { "rect": [0,0,0,0], "glow": [0,0,0,0] },
  "vial": { "rect": [0,0,0,0] },
  "door": { "rect": [0,0,0,0] },
  "texts": {
    "ask": "Lemon, flaxseed oil and honey — they are somewhere on my shelves. Bring them to the table.",
    "hint": "Look where the light is warm. My shelves keep the honest things.",
    "wrong_olive_oil": "Olive oil? Good for a salad, not for this elixir.",
    "wrong_lime": "A lime is not a lemon, apprentice. Look again.",
    "wrong_maple_syrup": "Sweet, but the recipe asks for honey.",
    "found_all": "Good. Now they need starlight. Come to the telescope.",
    "starlight": "Starlight caught. The essence is yours — the Water Spirit is waiting.",
    "vial_label": "Starlight vial"
  }
}
```

- `rect` values are rectangles in lab-picture pixels `[x0, y0, x1, y1]`, the format of `yaga_kitchen.json`, converted to screen with the same cover transform the lab already uses (`coverPoint` with `lab.imageAspect` and the pan alignment). The author's final numbers replace the zeros; the implementation task picks clear free spots by looking at `assets/images/wizard/` lab picture and writes them. `picture.width/height` are the pixel size of that lab picture so the rectangles can be read directly (to be read from the real file, and checked by a test that every rectangle is inside the picture and none overlap).
- Every text above is the author's, copied word for word. Item names are the author's (confirmed): `Lemon`, `Flaxseed oil`, `Honey`, `Olive oil`, `Lime`, `Maple syrup`. They are used as tag text and journal text (`Found: Lemon`).
- Guest key `vodyanoy` is the key in `finale_quest.json` (below), so the lab file is looked up by quest, not by name in code.

#### 4.2 `LabGame` (pure rules)

```dart
enum LabStage { gathering, telescope, done }

class LabGame extends ChangeNotifier {
  LabGame(this.cfg, this.ledger, this.recipes);
  final LabConfig cfg;
  final KitchenLedger ledger;       // JournalState
  final RecipeStore recipes;        // ticks lemon, flaxseed_oil, honey
  Set<String> get found;            // only grows
  Set<String> get penalised;
  LabStage get stage;               // gathering until the three are found
  GatherResult take(String itemId); // second tap on the same item
  bool get vialFilled;
  Map<String, dynamic> toJson();
  void restore(Object? raw);
}
```

Rules, mirroring `KitchenGame._pick`:

- `take(id)`: unknown id or `stage != gathering` returns `ignored` (no points, Req 2.17).
- Right item: added to `found` once; ledger `record('lab_got_$id', text: 'Found: ${name}', points: +5)`; `recipes.setTicked('vodyanoy_elixir', id, true)`; returns `right`. A repeat returns `ignored`.
- Wrong item: `_penalised.add(id)` once; ledger `record('lab_wrong_$id', text: 'Not this one: ${name}', points: -1)` returns `wrong`; a repeat returns `wrongAgain` with no ledger call (Req 1.11, 2.15).
- The step ends exactly when `found` contains all of `cfg.required` (`stage` becomes `telescope`); never earlier.
- The `Found: ` and `Not this one: ` prefixes come from `finale_lab.json` (`found_prefix`, `wrong_prefix`). The `Not this one:` prefix is the one already used in the brief's float example (`−1 · Not this one: Dill`).
- Tap rule (first tap sways and shows a tag, second tap within 2 s takes) is **UI state** in `LabItemsLayer`: `Map<String, Timer> _tagged`. It is tested as a widget test. The rules class stays pure.
- The 20 s hint is a `Timer` in the lab screen, restarted on every right item and cancelled when the step ends. Fires once per quiet period (Req 2.2).
- The `KitchenLedger.record` id of a right item is stable, so a restored game cannot pay it twice.
- Persistence: `FinaleProgress` stores `lab: {found, penalised, vial}`; `restore` drops unknown ids and never throws (same pattern as `KitchenGame.restore`).

#### 4.3 Laboratory screen flow (`wizard_lab_screen.dart`)

Added after `_greet(cfg)` ends:

1. If `FinaleProgress.labDone` (essence already collected): skip the gathering; items are not drawn; the Wizard does not repeat his ask; the telescope stays dark; the vial is shown filled on the table (Req 4.6).
2. Else: `_startGathering()`:
   - the Wizard says `texts.ask` (existing `_say` queue with `wizard: true`);
   - `LabItemsLayer` appears (six items at their rectangles, violet-blue glow through `IngredientImage(id, glow: true)`; flaxseed oil and maple syrup through `SlotArt`-less vessel widgets since they have no slot; if a ingredient picture is missing `IngredientImage` already shows a labelled placeholder, which keeps the item tappable);
   - the chip is shown: `ProgressChip(label: chip_label, found: n, total: 3)`;
   - the hint timer starts.
3. On `take` result:
   - `right`: the item flies to the book (reusing the flight helper pattern in the hut: a small `_Flight` overlay that ends at the book target `Offset(size.width - 8 - 22, top + 27)`); no bubble.
   - `wrong`: short Wizard bubble for 2 s. This uses a new `_say` option `autoCloseMs: 2000` and `showClose: false`, so it needs no closing. The line is `texts[line_key]`.
   - `wrongAgain`: the item sways again, no bubble, no points (it is still "free" because it was already paid).
4. When the last right item is taken: the chip hides, the Wizard says `found_all`, then the telescope starts to glow: `LabTelescopeGlow` is a soft additive radial gradient pulse (2 s cycle) over `telescope.glow` rect. Before the Wizard has finished the line the telescope has no glow and ignores taps (Req 3.12).
5. Tap on the glowing telescope: `Navigator.push(FadeRoute(TelescopeView(...)))` or an in-screen overlay (see 4.4). In-screen overlay is chosen so the lab bubble queue and state stay alive.
6. When the telescope returns "solved": the vial fills on the table, the Wizard says `starlight`, `magician_essence` completes, the satchel gets `magician_part`.
7. Door: the existing `ExitQuestion` / `_askExit` stays; a tappable door zone from `finale_lab.json` `door.rect` (min 44×44 px on screen, enlarged if smaller) sets `_askExit = true`. `_leave()` now pops `LabExit.leftWithEssence` when `ArtifactsState.isCollected('magician_part')`, else `LabExit.left`. Confirm and cancel labels are the existing `exit_yes` and `exit_stay`.

Debug jump "Lab: gathering" (see Debug jumps) pushes the lab with a `LabArgs(debugGathering: true)` that clears the lab progress and skips the greeting.

#### 4.4 Telescope

`TelescopeGame` (pure):

```dart
class TelescopeGame extends ChangeNotifier {
  TelescopeGame({List<double>? start});       // two ring angles in degrees
  double get inner;  double get outer;        // normalised to (-180, 180]; 0 = top
  static const double toleranceDeg = 8.0;
  void dragRing(int ring, double deltaDeg);   // 0 or 1; any order, any count
  void setRing(int ring, double deg);         // tests, restore
  bool get solved;                            // both |angle| <= 8.0 (boundary included)
  bool get everSolved;                        // latches the first solve
}
```

- Angles are normalised with `((a + 180) % 360 + 360) % 360 - 180`; `solved` = `inner.abs() <= 8.0 && outer.abs() <= 8.0`, computed from the current angles only, so the order of drags never matters.
- Start angles are fixed and far from the top (for example 70° and -110°) so the puzzle is not solved at the start. They live in `finale_lab.json` `telescope.start`.
- `solved` is checked after each drag; the first time it becomes true `everSolved` latches and the view starts the 3 s reveal.
- No wrong-turn cost, no turn limit (Req 3.8).
- UI: `TelescopeView` (`telescope_view.dart`) has a `Stack`: a dim barrier, the `SlotArt('telescope_view')` box (square), the sky, the constellation, two ring painters with `GestureDetector(onHorizontalDragStart/Update)`. On drag start the touched ring is chosen by the distance of the touch from the lens centre (inner ring is nearer the centre), then only that ring rotates by `dx * degPerPx` (`degPerPx = 0.5`, data). Dragging above or below the lens centre uses the same horizontal delta; the drag direction and the rotation direction match (right drag turns clockwise).
- Close button (min 44×44) at the top right under the top bar; closing before solving keeps both ring angles in the parent state, so reopening shows the last positions (Req 3.14).
- Reveal (once solved): constellation stars brighten (alpha 0.25 → 1.0, 600 ms), a silver-blue beam grows from the lens to the vial over 1 s, the vial fills over 1.5 s (`fill` 0 → 1). Total under 3 s (Req 3.5). Painted with `CustomPainter`s that follow the drawing rules: brass rim and rings (linear + radial gradient, specular streak on the upper left, dark rim on the lower right), night sky (radial, lighter toward upper left, vignette), glass lens (light edge on the lit side), vial (glass: light rim lit side, dark rim shadow side, specular streak, meniscus line at the fill surface, additive glow). Contact shadow ellipse under the vial.
- Constellation: the Water Bearer pattern as a fixed list of 6 normalised points in `finale_lab.json` `telescope.stars` with lines between neighbours (data, not code).
- On the first solve `TelescopeView` calls `onSolved()`; the lab screen then runs step 6 above. `onSolved` is idempotent: a `_solvedHandled` flag prevents a second `complete('magician_essence')` or second satchel card (Req 3.13); `JournalState.complete` and `ArtifactsState.collect` are also idempotent.
- Drawing check at the largest size (Req 11.8) is a task step.

#### 4.5 Satchel items (Req 3.11, 7.9)

`assets/data/artifacts.json` (in the satchel container) gets three entries with `collected: false`: `magician_part`, `elixir`, `flaxseed_oil_spoon`. Their `image` points to `assets/images/finale/...` slots with the code drawing as fallback through `SlotArt` in the satchel card builder. `ArtifactsState.collect('magician_part')` on the first solve. The herbal base card already exists in the satchel (checked by id; the exact id is read from `artifacts.json` in the first implementation task, `herbal_base` is expected; if the existing id differs the data file for quests names it, see `finale_quest.json` `needs`).

Consume and add (brew end): `consume('satchel', 'herbal_base')`, `consume('satchel', 'magician_part')`, `collect('elixir')`, `collect('flaxseed_oil_spoon')`. A consumed item cannot be re-collected, which already holds in `ArtifactsState.collect`.

### 5. The quest chain, keyed by guest (Req 12.6)

`assets/data/finale_quest.json`:

```json
{
  "quests": {
    "vodyanoy": {
      "recipe": "vodyanoy_elixir",
      "task": "guest_vodyanoy",
      "needs": [
        { "id": "herbal_base",   "task": "yaga_base",         "from": "yaga" },
        { "id": "magician_part", "task": "magician_essence",  "from": "lab"  }
      ],
      "brew": "finale_brew.json#vodyanoy",
      "lab":  "finale_lab.json",
      "give": { "first": "flaxseed_oil_spoon", "then": "elixir" },
      "texts": {
        "need_magician": "You have Baba Yaga's herbs. The Magician still owes you his part.",
        "need_herbs": "Starlight, yes — but the herbs are still at Baba Yaga's.",
        "back_with_essence": "Starlight in a bottle! Now let us see what the old book says."
      }
    }
  }
}
```

`QuestPlan` is a pure class used by the crossroads:

```dart
enum CrossroadsAction { none, hintNeedMagician, hintNeedHerbs, startBrew, resumeBrew, startGive, finale }

class QuestPlan {
  QuestPlan(this.def, this.progress, this.satchel);
  CrossroadsAction next();
}
```

- both needs in the satchel and the brew not finished: `startBrew` (or `resumeBrew` when `progress.brew` is already started, Req 5.9);
- herbal base only: `hintNeedMagician`; magician part only: `hintNeedHerbs`; neither: `none`;
- `elixir` in the satchel and the guest not given: `startGive`;
- guest given, finale not shown: `finale`.

A second guest later adds a second entry in `quests`, a second lab file and slot ids; the code looks the quest up by guest id. The current screens use the `vodyanoy` key (one constant), as the brief says, with no per-guest code.

### 6. `FinaleProgress` (persisted)

```dart
enum FinalePhase { none, labDone, brewStarted, warm, mixed, given, finale }

class FinaleProgress extends ChangeNotifier {
  static final FinaleProgress instance = FinaleProgress();
  static const prefsKey = 'finale_progress';
  FinalePhase get phase;
  LabGame? lab;  // restored state
  int stirs; bool baseAdded; bool oilGiven;
  void advance(FinalePhase p);   // monotonic: never goes back
  Future<void> load();  Future<void> reset();
}
```

- Saved with `shared_preferences` under `finale_progress` (best effort, like the other stores). `resetAll()` removes this key too.
- It lets the player leave and come back (for example a reload in release) and continue at the same step. The brew restarts the current sub-step: after `warm` the gauge is not repeated; after `mixed` the elixir exists in the satchel.

### 7. The brew at the crossroads (Req 5, 6, 7)

#### 7.1 Data: `assets/data/finale_brew.json`

```json
{
  "vodyanoy": {
    "gauge": { "max": 100, "green": [40, 60], "red": [85, 100],
               "rise_per_sec": 25, "fall_per_sec": 10,
               "reset_to": 50, "hold_sec": 3.0, "steam_ms": 1000 },
    "stir": { "needed": 3, "min_degrees": 330 },
    "drop": { "centre_fraction": 0.5 },
    "points": { "warm": 10, "elixir": 10 },
    "texts": {
      "start_keeper": "Back with both hands full! Herbs from the hut and starlight from the tower.",
      "start_dragon": "And the warm water is mine. Warm, not boiling — this is a morning drink, not a soup!",
      "too_hot": "Too hot! Aloe does not like boiling.",
      "warm_done": "Just warm. Like a summer morning.",
      "elixir_ready": "By root, warm breath and starlight — the elixir is ready.",
      "warm_text": "The water is warm",
      "elixir_text": "The elixir is ready"
    },
    "layouts": {
      "landscape":      { "cauldron": {"x":0.50,"y":0.66,"size":0.22},
                          "gauge":    {"x":0.66,"y":0.66,"size":0.30},
                          "strip":    {"side":"bottom"} },
      "tabletPortrait": { ... }, "phonePortrait": { ... }, "phoneLandscape": { ... }
    }
  }
}
```

The four layouts follow `sceneLayoutFor`, like `crossroads.json`. Anchors are fractions of the crossroads backdrop and use `CoverMapper` (as the stump props do), so the cauldron stays glued to the picture on every screen shape. The default values above are tuned by the author in JSON.

The `texts` keys `warm_text` and `elixir_text` are the journal event texts (`The water is warm`, `The elixir is ready`).

#### 7.2 `WarmthGame` (pure)

```dart
class WarmthGame extends ChangeNotifier {
  WarmthGame(this.cfg, this.ledger);
  double get needle;            // 0..max
  double get greenSeconds;      // continuous time in green
  bool get done;
  bool get burstActive;         // a steam burst is playing
  void tick(double dt, {required bool held});   // dt in seconds
}
```

Per tick (`dt` clamped to 0..0.1 s, so a slow frame does not skip the red zone):

1. `needle += (held ? rise : -fall) * dt`, clamped to `[0, max]`.
2. If `needle >= red.start`: the red zone was entered. Set `burst`, `needle = reset_to` (50), `greenSeconds = 0`, raise `onTooHot` once per entry. No ledger call (Req 6.9, 14.3).
3. Else if `needle` is in `[green.start, green.end]`: `greenSeconds += dt`; otherwise `greenSeconds = 0`.
4. If `greenSeconds >= hold_sec` (3.0): `done = true`, stop ticking, `ledger.record('finale_warm', text: 'The water is warm', points: +10)` exactly once.

Notes on the numbers: at 25 units/s rise, the needle passes the 40..60 zone in 0.8 s while held, so the player has to tap-and-release to hold it. A fall of 10 units/s with a zone 20 wide lets the needle stay green for up to 2 s while falling; holding in short pulses keeps it there for 3 s. This is the intended skill. The numbers are data.

`WarmthGame` has no clock inside; the widget feeds it `dt` from a `Ticker`. That makes the 3 s rule exact in property tests (feed random sequences of `(dt, held)`).

#### 7.3 `BrewGame` (pure)

```dart
enum BrewStage { needBase, stirring, needPart, done }
enum DropResult { accepted, rejected, outsideSwirl }

class BrewGame extends ChangeNotifier {
  BrewGame(this.cfg, this.ledger, this.satchel);
  BrewStage get stage;
  int get stirs;
  bool get baseAdded;
  DropResult dropBase(bool overCauldron);        // base card released
  void addStir();                                // one full circle was drawn
  DropResult dropPart({required bool overSwirlCentre});
}
```

- `dropBase(true)`: when `needBase`: `baseAdded = true`, stage `stirring`. `dropBase(false)`: rejected, nothing changes (the card returns to the strip, Req 7.3).
- `addStir()`: only in `stirring`; `stirs++`; at `stirs >= needed` (3) the stage becomes `needPart`. Extra calls in `needPart` do nothing.
- `dropPart`: accepted **only** when `stage == needPart` and `overSwirlCentre`. Otherwise `rejected` (or `outsideSwirl` when the stage is right but the drop was outside the central 50%) and the state is **unchanged** (Req 7.8, 14.4). On accept: stage `done`, `ledger.record('finale_elixir', text: 'The elixir is ready', points: +10)` once, `satchel.consume(base)`, `satchel.consume(part)`, `satchel.collect('elixir')`, `satchel.collect('flaxseed_oil_spoon')`.
- The property "accepts the part iff base added and ≥ 3 stirs counted" is tested on random sequences of `dropBase`, `addStir`, `dropPart` events (with `overSwirlCentre: true` in that property).

`StirTracker` (pure helper in the same file) turns pointer positions around the cauldron centre into full circles: it accumulates the signed angle change between successive pointer angles (`atan2`), ignores jumps of more than 180° per step, resets on pointer-up, and reports one stir each time `|accumulated| >= min_degrees` (330°), then subtracts 360°. Less than a full circle on pointer-up changes nothing (Req 7.6). Tested with generated circles.

#### 7.4 Brew widgets

- `BrewLayer` is added to `CrossroadsScreen`'s stack above the backdrop and below the speech bubbles. It receives the `Size`, the layout and the `CoverMapper`.
- `CauldronArt` = `SlotArt('cauldron', fallback: CodeCauldron(...), overlay: CauldronLiquid(...))`. The overlay draws the water (colour from cold blue-grey to emerald when the base is added, meniscus line at the top, glow when the brew completes) at the `liquid` rectangle of the slot (`finale_brew.json` `cauldron.liquid` fractions of the slot box: `{x: 0.18, y: 0.26, w: 0.64, h: 0.14}`), so it works over a picture as well.
- `CodeCauldron`: iron pot body (radial gradient lit top-left, dark rim on the lower right, specular streak at 0.30 opacity), rim ring, three tripod legs, small fire glow under it (additive radial gradient), contact shadow ellipse.
- `WarmthGauge` = `SlotArt('gauge', fallback: CodeGauge, overlay: NeedleAndZones)`. Zones and needle are always drawn in code over the picture at fixed fractions of the slot box (`zones` rectangle in `finale_brew.json`), so a picture of an empty tube works with the same numbers.
- `DragonFlame`: while the player presses on the Dragon (a `Listener` over the Dragon's `faces.dragon` / `characters.dragon` rectangle already in `crossroads.json`), a thin golden flame is drawn from `snouts.dragon` towards the cauldron: a short `CustomPaint` with an additive radial/linear gradient and a gentle flicker (one `AnimationController`, no particles). `held` is fed to `WarmthGame.tick`.
- Steam burst: a few soft translucent circles (at most 8) rising above the cauldron for 1 s, using blurred radial gradients. Light enough for the old laptop.
- `SatchelStrip`: a small strip with the two cards (`herbal_base`, `magician_part`) built from the satchel items, placed at the bottom of the crossroads **only during the brew** (the spec's UI rule of "nothing of the game UI at the bottom" applies to controls; this is a drag strip for items, like the stage props, and is placed at the edge named in the layout data, default `bottom`, movable in JSON to `left`). Cards are `Draggable<String>`-like custom drags (`Listener` + overlay entry) so the drag follows the finger; releasing over the cauldron rectangle calls `BrewGame.dropBase` or `dropPart`; a rejected card animates back to the strip in 300 ms (Req 7.3, 7.8).
- `StirPad`: a transparent circular area over the cauldron (diameter 1.4 × the cauldron width, min 120 px). While `BrewGame.stage == stirring` it shows a circular arrow (`CustomPaint`, rotating slowly) and feeds `StirTracker`. Each stir turns a ladle drawn in code once (a 400 ms rotation of a small ladle `CustomPaint`).
- Finish effect: when `dropPart` is accepted: 6 bell sounds, gold and violet sparks (at most 24 small circles, 1.5 s, one controller), the cauldron glow pulses for 2 s (Req 7.9). Sounds: the project must have original sounds (tech rules). The bell and bubbling are made in code like the other sounds (a short generated tone sequence through the existing `AudioService`, played once, obeys the sound toggle). If the existing audio assets have no bell, a TODO note lists the missing sound and the effect plays silent (the game stays playable).

#### 7.5 Crossroads flow

`CrossroadsScreen` gets a `_runFinaleStep()` called from `_openRoute` returns and from `initState` when the screen is entered with `FinaleProgress.phase != none` (reload).

Entering the crossroads:

1. After a lab return with `LabExit.leftWithEssence`: the helper says `back_with_essence` (the helper is picked as in `_runHutReturn`: `pickOne(_random, ['dragon_road', 'keeper_road'])`). Then `QuestPlan.next()`.
2. After a hut return with `HutExit.leftWithBase` (existing line) then `QuestPlan.next()`: if the Magician part is missing, the Forest Keeper says `need_magician` ("You have Baba Yaga's herbs. ..."); this replaces nothing: the existing Dragon / Leshy line stays first, the hint follows (Req 5.2). If neither is present, nothing.
3. After a lab return where the part exists and the base is missing: the helper line `back_with_essence`, then the Forest Keeper says `need_herbs` (Req 5.3).
4. `startBrew`: `FinaleProgress.advance(brewStarted)`; the Cauldron appears (fade-in 400 ms) in front of the stump; Forest Keeper says `start_keeper`; when it has finished, Dragon says `start_dragon` (strict sequence through `_sayText`, which already waits on `done`, so two voices never overlap); then the gauge appears (Req 6.1) and `WarmthGame` starts ticking.
5. `resumeBrew`: the cauldron appears immediately with no start lines (Req 5.9); the stage is taken from `FinaleProgress`.
6. Warm done: `FinaleProgress.advance(warm)`; the Dragon says `warm_done`; `SatchelStrip` slides in (Req 7.1).
7. Brew done: `advance(mixed)`; Forest Keeper says `elixir_ready`; the strip hides; the cauldron stays with the glow.
8. Then `startGive` (next section).

All player waits use the existing `_wait` and `_sayText`; every `await` is followed by the existing `if (!_go) return;` check.

`Too hot`: `WarmthGame.onTooHot` triggers the steam burst and `_sayText('keeper_road', texts.too_hot)` through a non-blocking `unawaited` call, guarded so a second red entry within the same bubble does not stack bubbles (a `_tooHotShown` flag until the bubble closes).

### 8. Vodyanoy: the give step (Req 8)

`GiveGame` (pure):

```dart
enum GiveResult { oilGiven, oilFirstHint, elixirGiven, ignored }

class GiveGame extends ChangeNotifier {
  GiveGame(this.cfg, this.ledger, this.satchel);
  bool get oilGiven;  bool get elixirGiven;
  GiveResult tapOil();       // marks the oil given once
  GiveResult tapElixir();    // oilFirstHint if oil not given; else elixirGiven
}
```

- `tapElixir()` before the oil: returns `oilFirstHint`, **no** ledger call, the task stays open (Req 8.4).
- After the oil: `tapElixir()` sets `elixirGiven`, `ledger.complete('guest_vodyanoy')` (30 points from `journal.json`), `satchel.consume(...)` for the elixir and the oil spoon. A second tap returns `ignored` and cannot pay again (idempotent: `complete` returns false the second time).

`GiveLayer`:

- Opens with `GuestStage.reopenForGive()`: a new method that plays the window open + rise (frames 01 turn is **not** replayed), then goes straight to the shiver loop, with the card shown (the same window and card, Req 8.1). Implementation: it calls `openWindow()` with a `skipTurn: true` flag that sets `_turn.value = 1` and starts the shiver loop at once; the guest card is shown with `showCard()`.
- Two items appear in front of him inside the window rectangle: `SlotArt('spoon')` and `SlotArt('elixir_glass')`, at the anchors in the slot table, with a soft glow so they invite a tap. Both taps are plain `GestureDetector`s above `IgnorePointer`-wrapped `GuestStage` (the stage itself never takes taps, as before).
- Oil tapped: the spoon lifts and tilts toward him (400 ms), the spoon disappears; he keeps shivering.
- Elixir tapped first: Vodyanoy's bubble says `elixir_first` ("Brrr… the old book says — a spoon of oil first. Turmeric loves a little fat."), the glass wobbles, nothing is lost.
- Elixir after oil: the glass tilts to him, `GuestStage.playWarm()` plays the shiver frames once through to frame 40 (the last), then holds the warm frame (`kWarmFrame`, the last turn frame) and stops the loop (Req 8.6). The existing `_shiver` controller is stopped at its end value; the `_content` build already shows frame by controller value, so the held frame is one fixed index. The thanks line plays (`vodyanoy_thanks`), `complete('guest_vodyanoy')` fires when the warm frame first shows (Req 8.8); the bubble stays at least its reading time (the dialogue system already holds ≥ 5 s or until skipped). Then `closeAndWait()` is **not** used (he does not fly to his waiting place); instead `GuestStage.closeWindow()` (new) fades the window out and hides him.
- Then the Dragon says `dawn` ("Dawn is coming, student. Open your book.") and `FinaleProgress.advance(finale)`, and `BookOverlay.open(context, initialTab: recipes, finale: true)` is called without any input (Req 9.1) after a 500 ms pause.

Texts in `finale_brew.json` under `give`: `elixir_first`, `thanks`, `dawn` (author's strings, word for word).

### 9. The finished book (Req 9, 10)

#### 9.1 Book changes

- `BookOverlay.open(context, {initialTab, finale = false})`: `_BookOverlayPage` takes `initialTab` (default `tonight`, so every existing call is unchanged). With `finale: true` the Recipes tab is the first shown, the sparkles still play once, and a `Print / Save as PDF` button is shown (always shown in the Recipes and Tonight tabs once the guest task is done; the brief says "on the book", so it is shown on both tabs after the finale starts, and hidden before so early players do not see a dead button). Label comes from `finale_brew.json` `texts.print_button` = `Print / Save as PDF` (author's text).
- Closing the finale book (✕) runs the `onClosed` callback passed through `open(...)` that tells `CrossroadsScreen` to enter dawn mode (see 10). A normal book (non-finale) is not affected.
- The `Recipes` ribbon currently returns an empty box. New `RecipesTab` widget replaces it.

#### 9.2 `RecipesTab`

- Reads `RecipeData.instance.recipe('vodyanoy_elixir')` and `RecipeStore.instance` (an `AnimatedBuilder` on the store).
- Top: a wrap of ingredient icons (9 ingredients from `recipe.allIngredients`), each 56 px in a 72 px cell with the name under it:
  - picture: `IngredientImage(id, glow: group.source == 'magician')`; marjoram goes through `MarjoramBundle` (already done by `IngredientImage`); `flaxseed_oil` is drawn with `FlaxseedOilBottle` (`IngredientImage` gets a code-drawn branch for `flaxseed_oil`, the way it has for `marjoram`; `maple_syrup` too, for the lab);
  - not found: wrapped in `ColorFiltered(ColorFilter.matrix(greyscale))` + `Opacity(0.4)` (≤ 40%, Req 10.4), no tick;
  - found (`store.isTicked`): full colour, 100% opacity, small tick badge (`Icons.check_circle`, gold) at the lower right (Req 10.5);
  - reading the store throws or `loaded == false`: every ingredient is shown as not found (try/catch in the builder; no error screen) (Req 10.8).
- Below the icons: the recipe card text from `RecipeDef.card` in a scrollable column (`SingleChildScrollView`), parsed by a small `CardTextParser` into: title line, safety paragraph, ingredient paragraph, "No boiling…" line, numbered steps `0.`…`4.`, and the tip. It only splits on blank lines and on the leading `N.` markers; **it never rewrites text**. Plain `Text` widgets wrapped in the existing `TrText`, so the on-the-fly translator receives whole paragraphs / sentences (Req 12.3).
- When no ingredient is ticked yet and the card is empty (before the finale), the card text is shown only when the finale started (`FinaleProgress.phase >= finale`); before that the tab shows the icons and the title. This keeps the recipe a surprise reward; the brief says the card is complete at the end. Controlled by one boolean from `FinaleProgress`.
- At the finale all nine ingredients must be full colour with ticks (Req 9.3): the lab ticks `lemon`, `flaxseed_oil`, `honey`, the kitchen ticks the six others, so a normal playthrough reaches it. In the debug jump "Final book" the jump ticks all nine (see Debug jumps).
- The `recipes.json` `card` is stored as one JSON string with `\n` line breaks. The brief's blockquote shows blank `>` lines between sections; the requirement text (9.2) has the reflowed version. To keep "exactly as written", the implementation stores the card as in the brief: title, blank line, safety line, blank line, ingredient line, blank line, `No boiling — a cold-blended elixir.`, then the steps `0.` to `4.` on consecutive lines, blank line, tip. A unit test compares the stored string with the same expected text constant (Req 14.6). Open point for the author: the brief shows a blank line after the "No boiling" line in the quoted source and none in the acceptance criterion; the stored file follows requirement 9.2 and the test fixes it. If the author wants the blank line, only the JSON and the test constant change.

#### 9.3 Tonight tab

`JournalPage` already lists entries with check mark, text and points. Changes:

- Done task → `GoldSeal` (slot `seal`), red minus for a penalty entry, open task → empty ring.
- A new last row `Score: N` (`scoreLabel` + `: ` + `JournalState.score`). `N` is a non-negative integer.

#### 9.4 Print (Req 9.6 to 9.9, 9.12)

- `buildPrintHtml({recipe, entries, score, labels})` is a **pure function** returning a complete HTML string: a light page (`background:#fff; color:#1b1b1b`), serif font stack, `@media print` rules, **no buttons**, no scripts, no external URLs. Order: recipe card first (title, safety paragraph, ingredients, steps, tip), then the Tonight entries (same order as the tab: text, `✔` or `−`, points), then `Score: N`. All text is HTML-escaped (`&`, `<`, `>`, `"`, `'`) so the recipe's `½`, `·`, `–`, `—` and apostrophes appear unchanged.
- `PrintService.print(String html) → Future<bool>`:
  - `print_service_web.dart` (used when `dart.library.html` exists): creates a hidden `IFrameElement`, sets `srcdoc = html`, appends it to `document.body`, waits for `onLoad`, calls `contentWindow.print()`, removes the frame after `afterprint` or a 60 s timeout. No network request (the HTML is inline), and no popup, so popup blockers do not apply. Returns `true` when `print()` was called.
  - `print_service_stub.dart`: returns `false` (tests, non-web).
  - Chosen with a conditional export: `export 'print_service_stub.dart' if (dart.library.html) 'print_service_web.dart';`.
- If `PrintService.print` returns `false` or throws, the book stays open on the same tab and a small message appears (`texts.print_unavailable`). The text is the author's (confirmed): "Printing is not available here. Open the game in a web browser to save your book." It is stored in `finale_brew.json` (Req 9.12).
- The browser's own print dialog is the "Save as PDF" path; no PDF library is added.

### 10. Dawn and Play again (Req 9.10, 9.11)

- After the finale book closes: `CrossroadsScreen` enters `_dawn = true`.
  - The stage is empty: the characters (Dragon, Forest Keeper), the guest stage, the cauldron, the gauge and the strip are not drawn; the top bar stays.
  - `DawnOverlay`: a `Stack` over the backdrop with (a) a warm tint `Container` with a vertical `LinearGradient` from `Color(0x55FFB066)` (top) to `Color(0x22FF8A50)` (bottom) in `BlendMode.softLight`/`srcOver` (a `ColorFiltered` is avoided because it forces an extra layer), (b) a faint radial glow near the horizon (additive soft radial gradient), animated in over 1.5 s with one `AnimationController`. The backdrop is the existing crossroads picture, unchanged.
  - A `Play again` button (data: `finale_brew.json` `texts.play_again` = `Play again`) at the top bar's edge? The scene-layout rule says no game UI at the bottom and fixed controls live in the top bar area; the book and globe are there already. The button is placed centered at the **top**, under the top bar (min 56×44), because the brief demands it be present and visible; this keeps to "nothing of the game UI at the bottom". It appears within 1 s of the book closing (Req 9.10).
- `Play again` calls `resetAll()` then `Navigator.pushNamedAndRemoveUntil(context, Routes.title, (_) => false)`.
  - `resetAll()` (in `progress_reset.dart`): runs `resetSavedProgress()` (the five keys + `finale_progress`), then clears the in-memory singletons: `JournalState.instance.reset()`, `RecipeStore.instance.reset()`, `ArtifactsState.instance.reset()`, `KitchenStore.instance.forget()` (already), `FinaleProgress.instance.reset()`, `StoreroomState` if it keeps state. Every call is wrapped in `try/catch`; a failure is swallowed so the title screen still opens with no error shown (Req 9.13).
  - `reset()` on each store sets its sets/lists empty, `_loaded` back, and re-`load()`s from assets without reading prefs (the keys were just removed).

### 11. Drawing rules file (Req 11)

New `.kiro/steering/drawing.md` (always included), English, one numbered rule per item:

1. One light source, top-left, warm. Lit side lighter than base, opposite side darker.
2. Bodies use a gradient with at least 2 stops (linear for flat sides, radial for round bodies), never one flat colour.
3. One specular highlight on the lit side: stronger (opacity 0.5 to 0.8) on glass and metal, weaker (0.15 to 0.3) on wood and cloth.
4. A thin darker rim on the shadow side; glass also gets a thin light edge on the lit side.
5. A soft dark contact shadow ellipse under every object that stands on a surface, plus a darker strip where it touches.
6. Liquids are lighter at the top surface with a thin bright meniscus line; glows are additive soft radial gradients fading to fully transparent, never hard circles.
7. Every code-drawn object has a picture slot (`finale_slots.json`) and a `SlotArt` wrapper.
8. Check each object at its largest size on a wide screen (≥ 1280 px) before calling it done.

Shared helper `lib/widgets/finale/draw_kit.dart` implements the repeated pieces so painters stay short and consistent: `lightDirection = Alignment.topLeft`, `bodyGradient(Rect, base)`, `specular(Canvas, Rect, strength)`, `rim(Canvas, Path, base, lit: bool)`, `contactShadow(Canvas, Rect)`, `meniscus(Canvas, Rect)`, `softGlow(Canvas, Offset, radius, Color)` (uses `BlendMode.plus`).

### 12. Debug jumps (Req 13)

Four new `IconButton`s in `title_screen.dart` (same style, keys `debug_jump_lab_gathering`, `debug_jump_brew`, `debug_jump_give`, `debug_jump_final_book`). Each has a tooltip with the exact required name: `Lab: gathering`, `Crossroads: brew (both parts in the satchel)`, `Vodyanoy: give`, `Final book`. Each handler calls `AudioService.instance.allowPlayback()` and then:

- `Lab: gathering`: `FinaleDebug.prepareLab()` (clears lab progress, marks the Academy flag if needed) then `Navigator.pushNamed(Routes.wizardLab, arguments: LabArgs(skipGreeting: true))`. The lab starts gathering at once.
- `Crossroads: brew (both parts in the satchel)`: `FinaleDebug.prepareBrew()` collects `herbal_base` and `magician_part` in the satchel, opens the tasks, sets the progress to `none`, ticks the nine ingredients, then pushes `CrossroadsScreen(playStory: false, finaleStart: true)`. The crossroads sees both parts and starts the brew by itself.
- `Vodyanoy: give`: `prepareGive()` puts `elixir` and `flaxseed_oil_spoon` in the satchel, sets the phase to `mixed`, then pushes the crossroads, which starts `startGive`.
- `Final book`: `prepareFinal()` completes all tasks, ticks the nine ingredients, sets the phase `finale`, and opens `BookOverlay.open(..., initialTab: recipes, finale: true)` over a crossroads screen in dawn mode.

Rules for all four: the existing five debug jumps are untouched; every handler is wrapped in `try/catch`; on failure it stays on the title and shows a `SnackBar('Jump failed')` (debug only) and does not change saved progress (the prepare functions run inside the same `try`, and they only write what normal play would write, Req 13.6, 13.7). Because debug builds already clear progress on every start, no extra clean-up is needed. The jumps work in release builds too if the `kDebugMode` check is removed, but they stay debug-only as before.

### 13. Texts and language (Req 12)

- All new player-facing strings live in `finale_lab.json`, `finale_brew.json`, `finale_quest.json`, `journal.json` or `recipes.json`. Widgets get them through `FinaleConfig` getters; there are no string literals in widgets, except the debug tooltips and the exact `Print / Save as PDF` label, which is also data.
- Display goes through the existing `Text` wrapper / `TrText` (as `wizard_lab_screen.dart` does with `hide Text`), so every text is passed to the on-the-fly translator as whole sentences; with no internet the English source is shown and nothing is cached on disk.
- A test scans the three new JSON files and `recipes.json` for Cyrillic characters (Req 12.2) and for each author text constant.
- A missing text key resolves to `TODO: text from author` through the existing `kMissingText` pattern.
- Missing pictures: the cauldron, vial, spoon, elixir glass, telescope view, gauge and seal pictures are expected to be missing at first (code drawings are used, nothing is shown to the player). The lab picture rectangles use the author's lab picture. The task notes list: the seven slot pictures, the Water Bearer star points (a default pattern is placed) and the bell sound.

## Data Models

### Config classes (`lib/data/`)

```dart
class LabItemDef { final String id, name, draw; final bool correct;
  final String? lineKey; final Rect rect; }
class LabConfig { final String guest, chipLabel; final int pointsRight, pointsWrong,
  hintAfterSec, tagMs, wrongBubbleMs; final List<String> required;
  final List<LabItemDef> items; final Size picture;
  final Rect telescopeRect, telescopeGlow, vialRect, doorRect;
  final List<double> telescopeStart; final List<Offset> stars;
  final Map<String,String> texts; static Future<LabConfig> load(); }
class GaugeCfg { final double max, greenLo, greenHi, redLo, redHi,
  risePerSec, fallPerSec, resetTo, holdSec; final int steamMs; }
class BrewConfig { final GaugeCfg gauge; final int stirsNeeded;
  final double minStirDegrees, centreFraction; final int pointsWarm, pointsElixir;
  final Map<SceneLayout, BrewLayout> layouts; final Map<String,String> texts; }
class QuestDef { final String id, recipe, task; final List<QuestNeed> needs;
  final String firstGive, thenGive; final Map<String,String> texts; }
class SlotConfig { final Map<String, String?> paths; String? pathOf(String slot); }
```

All parsers are tolerant: a missing key falls back to a safe default, and a broken file leaves the screen in its existing state (the lab stays a lab without gathering) with a debug log, as `WizardRoadConfig` does today.

### Persisted state

| Key | Content | Reset by |
|---|---|---|
| `finale_progress` | `{phase, lab:{found, penalised, vial}, stirs, baseAdded, oilGiven}` | `resetAll()` |
| existing `journal_progress` | now also holds `lab_got_*`, `lab_wrong_*`, `finale_warm`, `finale_elixir` events | `resetAll()` |
| existing `recipe_progress` | ticks for the three magician ingredients | `resetAll()` |
| existing `artifacts_progress` | `magician_part`, `elixir`, `flaxseed_oil_spoon` collected/consumed | `resetAll()` |

Event ids: `lab_got_<item>`, `lab_wrong_<item>`, `finale_warm`, `finale_elixir`. They are not in `journal.json`; `JournalState.record` creates their entries with their saved text (already supported). `magician_essence` and `guest_vodyanoy` are in `journal.json` and are completed with `complete(id)`.

### Points summary

| Event | Points | Source |
|---|---|---|
| right lab item (×3) | +5 each | `LabGame` |
| wrong lab item (×3, once each) | −1 each (clamped at 0) | `LabGame` |
| telescope solved | +20 (`magician_essence`) | `journal.json` |
| water is warm | +10 | `WarmthGame` |
| elixir is ready | +10 | `BrewGame` |
| guest served | +30 (`guest_vodyanoy`) | `GiveGame` |

## Error Handling

- **Missing or broken JSON**: each loader catches, logs in debug, and returns `null`. A screen with a `null` config skips its new step (the lab stays the lab; the crossroads does not start a brew). The game never crashes.
- **Missing pictures**: scene art uses the existing labelled placeholder; slot art falls back silently to the code drawing (Req 15.4).
- **Failed asset existence check**: treated as "missing"; the code drawing is shown.
- **Persistence failure** (`shared_preferences`): best effort, as in the other stores; the in-memory state still works.
- **Print failure**: the book stays open, a short message is shown. Never an exception in the UI.
- **Reset failure**: swallowed; the title screen opens (Req 9.13).
- **Disposed screens**: every `await` in the lab and crossroads flows is followed by a `_go` check; timers are tracked and cancelled in `dispose`, as `YagaHutScreen` and `WizardLabScreen` already do. Controllers and tickers are disposed.
- **Order races**: `BrewGame`, `GiveGame` and `LabGame` are state machines that ignore calls in the wrong stage, so a double tap or a late drop cannot pay twice or skip a step. Journal ids are unique (`record`/`complete` are idempotent).
- **Penalty clamp**: the score floor is enforced inside `JournalState`; the float still shows the original number (Req 1.10).
- **Performance**: no particle system larger than 24 items; the steam burst uses at most 8 blurred circles; the telescope uses three painters with `RepaintBoundary`; frames are not preloaded by the new code; slot picture checks are cached; one `Ticker` per active mini-game and stopped when done.
- **Small screens**: all new widgets use fractions of the backdrop or of the host box, `FittedBox` for labels, and min 44×44 hit areas. The telescope view is square-fitted to `min(width*0.9, height*0.78)`.

## Testing Strategy

Run only the tests of this feature while working (`flutter test test/finale/`), and the full suite once at the end with `flutter analyze` (Req 14.7). Property tests use `propTest` (100 iterations, seeded).

### Property tests (`test/finale/*_prop_test.dart`)

1. **Lab gathering** (Req 14.1): random tap sequences (0–50 taps, any of the six items or an unknown id). Invariants after every step: each wrong item's points are charged at most once (compare ledger events with a fake ledger that counts `lab_wrong_*`); `found` never shrinks; `stage == telescope` exactly when `found ⊇ required`; no points after the step ends.
2. **Telescope** (Req 14.2): random drag sequences (0–30 drags, ring 0 or 1, delta 0–360°). `solved` equals `|inner| ≤ 8 && |outer| ≤ 8` computed independently; test boundary values 8.0 and 8.0001 explicitly; shuffling the same drag multiset in any order gives the same final angles when deltas are summed per ring (order independence).
3. **Warmth** (Req 14.3): random `(dt, held)` sequences. A reference model recomputes the continuous green time; `done` iff the model reached 3.0 s; the ledger never receives a negative event and the score never changes except for the single `+10` at completion; entering red resets the needle to 50 and the green time to 0.
4. **Brew order** (Req 14.4): random sequences of `dropBase(bool)`, `addStir()`, `dropPart(centre: true)`. The part is accepted iff `baseAdded && stirs >= 3` at that moment; a rejected drop leaves `(stage, stirs, baseAdded)` unchanged.
5. **Score floor** (Req 14.5): random event sequences (0–100 events) mixing `record` with positive and negative points, `deduct`, `complete`, `open`, lab wrong items; `score >= 0` after each event; and every wrong item id appears once.
6. Extra (cheap): `StirTracker` random circle generator: a path of ≥ 330° in either direction counts exactly `floor(total / 330-ish)` stirs; a path of less than 330° counts none.

### Unit and widget tests (`test/finale/`)

- Points float: `signedText` for `+5 · Herb found: Thyme`, `−1 · Not this one: Dill`, `+20 · Herbal base ready`, `New task: …`; widget test that `PointsFloat` shows the reason under the number and disappears after 2 s.
- Progress chip: `Herbal base 4/6` in the hut, `The Magician's part 1/3` in the lab; hides when the step is done; placed below the top bar (offset ≥ bar height).
- Completion banner shows `Task completed: …` for 2 s and does not block taps (a button under it still receives a tap); the Tonight tab shows a `GoldSeal` for a done task.
- `magician_essence` completes with 20 points and `guest_vodyanoy` with 30 (`JournalState.fromDefs` with the real `journal.json` values read in the test).
- Lab tap rule (widget): first tap shows the tag for 2 s with no points; second tap takes; after 2 s a new first tap is needed.
- Lab wrong lines: each decoy shows its bubble text and auto-closes after 2 s.
- Oil-first rule: `GiveGame.tapElixir()` before `tapOil()` returns `oilFirstHint`, score unchanged, task open; oil then elixir completes the task once.
- Recipe card text equals the expected constant; JSON files contain no Cyrillic; every author text in the requirements is present in the data (table-driven test).
- Grey to colour: `RecipesTab` with an empty store shows nine faded, greyscale icons and no ticks; ticking `lemon` makes exactly that icon opaque with one tick; a store that throws shows all not found without an error.
- Print page: `buildPrintHtml` contains the card title, the safety line, every ingredient, the journal entries in order, and `Score: N`; contains no `<button`, no `<script`, no `http`; the recipe appears before the journal and the journal before the score (index order).
- Return lines: `LabExit.leftWithEssence` makes the crossroads helper say `Starlight in a bottle! Now let us see what the old book says.`; the herbs-only and part-only hints; the lab screen pops `leftWithEssence` only with `magician_part` in the satchel.
- `SlotArt`: with a bundled test image it shows `Image` at the same box; with a missing path it shows the fallback; with no path it shows the fallback; the box size is identical (Req 15.3 to 15.8). A test scans `assets/images/finale/` for files over 150 KB (skipped when the folder is empty).
- `resetAll()` clears the journal, recipe store, satchel and finale progress in memory and in prefs, and does not throw when prefs fail.
- Debug jumps: the four tooltips equal the required names and the five existing jumps still exist (find by key).
- Config sanity: lab item rectangles are inside the picture and do not overlap; every rectangle is at least 44×44 px at 1280×800; the quest file for `vodyanoy` references ids that exist in `journal.json`, `recipes.json` and `artifacts.json`.

### Manual checks (listed in the tasks)

- Each code-drawn object at its largest size on a ≥ 1280 px screen against the drawing rules (Req 11.8).
- Print preview in Chrome shows the recipe first, light background, no buttons.
- Pan, telescope drag, gauge hold and the circle stir with a mouse and with touch on a phone-sized window.

## Decisions confirmed by the author

1. Recipe card line breaks follow requirement 9.2.
2. Item names: Lemon, Flaxseed oil, Honey, Olive oil, Lime, Maple syrup.
3. Print-unavailable message: "Printing is not available here. Open the game in a web browser to save your book."
4. `Play again` sits at the top, under the top bar.
5. Lab rectangles, cauldron and gauge anchors, and star points are first guesses in JSON; the author tunes them.
6. The lab door reuses `Yes` and `Stay`.
7. The Wizard asks once, when gathering starts; he does not ask again on return.

## Part F: Telescope hint, idle texts, straight exit (19 November)
- `TelescopeView(hint:)` shows the line under the top edge (`telescope_hint`, max 2 lines, right margin 64 for the close button). `_fingerHint` draws `Icons.touch_app` on the gem of the first ring outside `TelescopeGame.toleranceDeg`; `_finger` (1400 ms) runs 4 times (`_fingerRuns`), `_touch()` stops it on the first drag start or tap.
- `WizardLabScreen`: `idle_<step>` is read from `finale_lab.json`; the bar door calls `_leave()` when `_vialFull`, else sets `_askExit`.
- Known gap: the door zone in the picture (`lab_door_zone`) still asks; see `devpost/verify_2026-11-19.md`.

## Part G: The crossroads finale becomes a game (25 November)
- `CrossroadsScreen._arrival` plays the arrival (greeter chosen by chance, palms rise, glow on the herbs and the starlight, stones and yarn ball fly to the book, palms go down). `_startBrew` then runs `_waterStep` (the bottle on the bench), the Dragon's lines and the rhythm. A resume (`FinalePhase.brewStarted` or later) skips the arrival and the water; the signs are held only on a fresh start.
- `WarmthGame` (pure): `Beat { dot, dash }`, `RhythmPhase { demo, input, done }`, `PressResult`. `press(ms)` compares with `RhythmCfg.longMs`; a wrong beat sets the phase back to `demo` and calls `onMistake`; the last round writes `finale_warm` (+10). `BrewLayer` runs the demo (times from `RhythmCfg`), shows the pattern and the cue (`brew_rhythm_pattern`, `brew_rhythm_cue`), and reads the press time from the real clock.
- `BrewBench` replaces the card strip: `BenchMode { none, water, herbs, pouch }`; keys `bench_bottle`, `bench_pot`, `bench_ring`, `bench_pouch`, `bench_item_<id>`. The vessel goes `home → dragging → tipping → pouring → gone`; the ring turns 90° to pour. The pouch opens a panel; items dropped inside the cauldron zone are given (`onPouchItem`), a crystal calls `onRefuse`; with lemon, honey and starlight in, `BrewGame.dropPart` runs.
- `PourGame` (pure) with `PourStage { pouring, pepper, done }` and `PourEvent`; `tick(dt, held:)` and `shake()`. `PourLayer` draws it; the screen turns events into lines and points (`_onPourEvent`).
- Points: `_award(id, key, fallback)` records once per id (`pt_*` texts); `_miss` deducts `points.miss`. The score may go below 0 (as `JournalState.deduct` always did).
- Goal line: `_goalHud` writes `"<task_title>: <line>"`; `_goalText` returns null after the elixir until the give step, and `_idleSpeak` says nothing when it is null.
- Farewell: `_openFinaleBook` opens the book with `tour: true`; `onClosed` runs `_farewell` (`_waving`, `_emptied`, `_flash` controller 0.45 s up and 1 s down, `string_snap.mp3`, palms with `yarn_ball`, `rock_crystal`, `moonstone`, then `Routes.academy`).
- Deleted: `lib/widgets/finale/warmth_gauge.dart`, `lib/widgets/finale/dawn_overlay.dart`, `BrewLayer.cardKey`, `BrewLayer.cauldronTapKey`, `GaugeCfg.holdSec`.
- Tests: `test/game/pour_game_test.dart` (new), `test/finale/brew_rules_test.dart` (rhythm), `test/finale/crossroads_brew_test.dart` (arrival, rhythm, bench, `BrewLayer`), `test/screens/crossroads_play_test.dart` (goal lines, bench, idle hint). `dawn_test.dart` and `play_again_test.dart` are deleted (they only tested the deleted widgets). A press time is read from `DateTime.now()`, so tests wait out a dash in real time (`tester.runAsync`).
- Known gaps found while writing the tests (not fixed): the old ticks line still shows during the arrival (`crossroads_screen.dart` `_goalText`, last return), skipped test `the old ticks line does not come back while the keepers talk`; the splash builder in `brew_bench.dart:536` throws a null check once per pouch item (`_splash!` after `_splash = null`); the signs stay held through the whole water step.
## Part H: Vodyanoy's goodbye, a real sunrise, translation retry (26 November)
- `GuestStageState.hideCard()` reverses the card controller (400 ms) and slides it down by a fraction of the screen height. `sayGoodbye()` runs `_bye` (the frames at `kVodyanoyByeFps`, or 1.5 s: 0.3 s cross-fade, 1.2 s walk with `easeInOut`, scale 1 to 0.85, lift 6 % of his height), then `_drop` (1.4 s). He fades from `_drop` 0.25 for 0.6 s. The drop is a `RipplePainter` (the former private `_RipplePainter` of `intro_effects.dart`, now with a `scale` for line widths and the drop), centred on his feet, `maxR` = 0.6 x his figure width; the figure width is 0.71 x the frame for the turn and goodbye frames and the height x `kVodyanoyHappyBackAspect` for the still. `GuestStage.onGoodbyeDrop` lets the screen play `drop_ripple.mp3`. Keys: `GuestStage.goodbyeKey`, `GuestStage.goodbyeDropKey`.
- `CrossroadsScreen._onGiveElixir`: `thanks`, `hideCard`, `sayGoodbye`, `closeWindow`, `_dawnLine`. All waits are controller animations, so the pause stops them.
- Frame drop-in: put `vodyanoy_bye_01.webp` to `vodyanoy_bye_NN.webp` in `assets/images/guests/` (same size and anchor as `vodyanoy_turn_*`) and set `kVodyanoyByeFrameCount` to NN in `lib/data/guest_layout.dart` (`kVodyanoyByeFrames`; `kVodyanoyByeFps` is 8).
- `lib/widgets/sunrise_effect.dart`: `Sunrise.levels(t)` (pure: rise, disc, rays, glow, bloom) and `SunriseLayer` (a `CustomPainter`: sky glow, light tint below, 14 turning beams, bloom, halo and disc). `_flash` is one 3.2 s controller: up to `Sunrise.peak` (the swap), hold to `Sunrise.holdEnd`, down to 1; the layer key is `farewell_sunrise` (was `farewell_flash`) and shows while `_sunriseOn`. The sun is at `CoverMapper.toScreen(0.5, 0.225)`.
- `TranslationService._fetchWithRetry`: one attempt, then retries after `_retryDelays` (2, 5, 10 s); `_inFlight` keeps the key until the last attempt ends.
- Tests: `test/finale/give_step_test.dart` (goodbye order, sunrise layer), `test/widgets/sunrise_effect_test.dart`, `test/translation_service_test.dart` (retry). `CrossroadsScreen` state has `farewellForTest()` (the book is not needed).
## Part I: The glasses go to their owners (26 November, evening)
- `lib/widgets/finale/glass_flight.dart`: `GlassFlight` (one controller of flight + dissolve; a quadratic arc that lifts by 22 % of the distance and 15 % of the glass height; scale from 1 to `endScale` on the way, 15 % less while it dissolves; `onArrive` at the end of the flight, `onDone` at the end). `lib/widgets/finale/owner_effects.dart`: `OwnerEffect` with `SmokePainter` (three oval rings of warm grey, eight embers from two nostrils) and `LeavesPainter` (7 leaves, 4 blossoms, a swirl that rises and falls). Both ignore pointers; no glow, no gradient halo.
- `CrossroadsScreen._sendGlasses(cfg)` runs at the end of `_runPour` (so the debug jump has it too): for each owner it hides the glass in `PourLayer` (`gone`), adds a `_GlassFlightRequest`, waits for the arrival, starts the effect and the line, waits for the dissolve and the effect. Targets are `faces[...]` centres (the bubble anchors) and the `guest_wait` rectangle, moved with `_viewPoint` (the camera). End height: 1.6 x the face height (Dragon, Leshy), 0.4 x his height (Vodyanoy). The pour layer stays until the third glass is gone. `pourGameForTest` lets tests drive the pour.
- `ElixirGlassArt` shows `goblet_vodyanoy_full.webp` (key `give_glass_picture`), box aspect `294 / 640` (also in `GiveLayer.targetRects`).
- `GuestStageState.sayGoodbyeOnRoad()`: `closeAndWait()`, `sayGoodbye(walkAway: true)` (now also in the `waiting` phase), then hidden. `_walk` (1.5 s) moves his rectangle with `Rect.lerp(wait, GuestGeometry.farAway(...))`, the drop is at his feet at the far end. `GuestStage.farItem` is the `mist` item of the scene. `_onGiveElixir`: `thanks`, `hideCard`, give layer off, `sayGoodbyeOnRoad`, `_dawnLine`. `closeWindow` is no longer used by the screen.
- Texts: `glass_dragon`, `glass_leshy` in `finale_brew.json`.
- Tests: `test/finale/glasses_fly_test.dart` (order, duration, effects, lines, goblet picture, spoon first); `give_step_test.dart` (goodbye on the road).
## Part J: Checkpoints for the crossroads (2 December)
- Palms: `_heldTarget` is `BrewRects.cauldron.center`; the held herbs and starlight no longer pulse and fly there. Yarn and stones still fly to the book button.
- `lib/game/finale/save_repair.dart`: `repairFinaleSatchel(phase, oilGiven, satchel)` returns what it put back (using `ArtifactsState.restoreItem`). `CrossroadsScreen._finaleStep` calls it first; in the `none` case with `FinalePhase.finale` and no dawn yet it calls `_openFinaleBook()`.
- `BrewLayer.patternArea` and `PourLayer.playArea` are added to `_avoidRects`, so the bubble layout (`bubble_layout.dart`) keeps off them.
- Tests: `test/finale/save_repair_test.dart` (5), `test/finale/bubble_keep_off_test.dart` (three screen shapes).
