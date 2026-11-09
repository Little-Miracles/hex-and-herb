# Design Document: Recipe and Path Choice

## Overview

This spec continues `CrossroadsScreen` right after Scene 5 (`dragon_reply`). It adds:

1. **Scene 6**: the Morning Elixir recipe is written into the player's book (camera glide to the stump, a code-drawn open book page, typewriter lines, a smoke ring, the book flies into the Book button, two journal tasks).
2. **Path choice**: the player decides. Swaying signposts, a Light_Path, the author's Canva clips, then the route.
3. **Text-key fix**: no label ever shows a key such as `crossroads.wizard_sign`.
4. **Three tests** (+ property tests), **ambient life** and a **build-log entry**.

Everything that works today stays: Scenes 1 to 5, `BookOverlay`, `JournalState`, the centre path (`path_wrong`), the voices.

### Findings from the existing code (read before designing)

| Area | What exists | Consequence for the design |
|---|---|---|
| `CrossroadsScreen` | One `_runStory()` plays Scene 4 and 5. `_storyActive` blocks taps. Camera is `_zoom` (1800 ms, `Curves.easeInOut`, scale `1 + 0.9 * (1 - t)`, alignment `(0, 0.15)`) plus a tablecloth fade. Code overlays (signs, glows, pumpkin) sit in a separate `Stack` that is NOT scaled by the camera. `_openPath` pushes `Routes.wizard`/`Routes.yaga` directly, and `path_wrong` clears the stack. | Scene 6 is appended to `_runStory()`. A second controller `_focus` mirrors the pull-back. Overlays and `GuestStage` get the same scale transform so they stay glued to the backdrop while focused. `_openPath` is replaced by the `PathChoice` state machine for the two signs. `path_wrong` stays. |
| `BubbleStage` | Takes `avoid: List<Rect> Function(Size)`. Speakers come from `StoryData.speaker(id)` (`intro_speakers.json`), `_faceAnchor` and `_vodyanoyAnchor` build anchors. One bubble at a time in `_say`. | The recipe page rect is passed through `avoid`. A third anchor helper `_waitAnchor` is added for Vodyanoy at his waiting place. |
| `BookOverlay` | `_OpenBookPainter` and `_BookGeometry` are private. `BookOpenSparkles` and `BookFlyAnimation` are public and take an anchor and size. | Painter and geometry move to a public file `book_painter.dart` (rename `OpenBookPainter`, `BookGeometry`). No visual change to the overlay. |
| `JournalState` | `open(id, announce: true)` returns false when the id exists, and only then sets `lastAward`. `_defs` come from `journal.json`. `PointsFloat` shows every new `serial`. | Both tasks just call `open(..., announce: true)`. Repeat plays add nothing and play no "+". Two calls in a row each get their own serial, so both plus signs float. |
| `DialogueService` | `get()` returns the key on a miss. `main()` does not load it; `TitleScreen` does. After a hot restart the crossroads screen builds before the cache exists, so the sign shows the key. | `get` gets a `fallback` and never returns a key. `main()` awaits `load()`. Labels listen to a `ready` notifier. |
| `dialogue.json` keys (confirmed) | Texts: `title.play_button`, `intro.skip_button`, `crossroads.wizard_sign` ("To the Wizard"), `crossroads.yaga_sign` ("To Baba Yaga"), `crossroads.locked_tooltip`, `wizard.coming_soon`, `yaga.coming_soon`, `placeholder.back_button`, `sound.on`, `sound.off`, `language.tooltip`, `language.not_saved`. Objects (skipped by `DialogueService`, read by `VoiceService`): `voices` (has `dragon_road`, `keeper_road`, `vodyanoy`, ...) and `lineSounds`. | The two sign keys exist, so no new text key is needed there. `lineSounds` gets one new line key for the apprentice (`apprentice_hm`). The sound file `assets/audio/apprentice_hm.mp3` exists. |
| `crossroads_story.json` | `dialogue` (rules_1..8, guest_hush, vodyanoy_hello, dragon_reply, ...), `pauses_ms` (incl. `after_window`), `spell`. `StoryData.line(key)` returns the key on a miss. | Five new dialogue keys and a few pauses are added. `StoryData.line` is made key-safe as well (see Error Handling). |
| `scenes/crossroads.json` | `paths` still point at `assets/images/intro/path_*`. The clips are also in `assets/images/crossroads/` (30 frames each for `path_yaga_` and `path_wizard_`; both folders are in `pubspec.yaml`). `faces`, `stump_props`, `guest_wait` exist per layout. | `paths` patterns change to `crossroads/` and get `light` points. `SceneDef` learns `paths`, `pumpkins` and `snouts`. |
| Tests | `propTest`/`Gen` helper in `test/helpers/prop_test.dart` (seeded `Random`, 100 iterations). `first_guest_test.dart` shows the widget-test pattern (silent voice backend, `SceneDef` passed in, mock prefs, pumping in 500 ms steps). | New tests follow these patterns. No network. |

## Architecture

```mermaid
flowchart TD
    CS[CrossroadsScreen] -->|runs| Story[_runStory: scenes 4, 5, 6]
    CS -->|owns| PC[PathChoice state machine]
    CS -->|draws| Overlays[Code_Overlays + Ambient_Life]
    Story --> RP[RecipePage]
    RP --> BP[OpenBookPainter / BookGeometry]
    RP --> BOS[BookOpenSparkles]
    Story --> BFA[BookFlyAnimation]
    Story --> JS[JournalState.open x2]
    RP --> RS[RecipeStore]
    RS --> RD[RecipeData from recipes.json]
    JP[JournalPage / Tonight] --> RS
    PC --> Clip[PathClipPlayer]
    PC --> LP[LightPathPainter]
    CS --> SD[SceneDef paths, pumpkins, snouts]
    Labels[Signpost labels] --> DS[DialogueService.get with fallback]
```

Layers follow the project rules: logic without UI in `lib/game/` and `lib/data/` (testable in plain Dart), one widget per file in `lib/widgets/`, texts in `assets/data/*.json`, positions and sizes in the scene JSON.

### Timeline of Scene 6

```mermaid
sequenceDiagram
    participant S as _runStory
    participant U as UI
    Note over S: Scene 5 ends (after_window pause)
    S->>U: lock taps on signs and centre sign (tapsLocked = true)
    S->>U: Keeper bubble: keeper_elixir_intro
    S->>U: _focus.forward() camera glides to the stump
    S->>U: RecipePage opens + BookOpenSparkles
    U->>U: typewriter writes title, group 1, group 2
    S->>U: RecipeStore.markKnown (after writing)
    S->>U: Keeper bubble beside the page: keeper_book_remembers
    S->>U: Dragon bubble + smoke ring: dragon_magician_part
    S->>U: RecipePage closes, BookFlyAnimation to the Book button
    S->>U: _focus.reverse() camera back to the whole crossroads
    S->>U: JournalState.open(yaga_base), open(magician_essence)
    S->>U: Vodyanoy bubble: vodyanoy_hurry
    S->>U: Apprentice bubble: player_where_first (voice apprentice_hm)
    S->>U: tapsLocked = false, signs sway, preload both clips
```

## Components and Interfaces

### 1. Data files

**`assets/data/crossroads_story.json`**: add to `dialogue` (text copied word for word from the requirements, same punctuation):

| Key | Speaker | Requirement |
|---|---|---|
| `keeper_elixir_intro` | `keeper_road` | 1.1 |
| `keeper_book_remembers` | `keeper_road` | 1.8 |
| `dragon_magician_part` | `dragon_road` | 1.9 |
| `vodyanoy_hurry` | `vodyanoy` | 1.13 |
| `player_where_first` | `player` | 1.14 |

Add to `pauses_ms`: `after_focus` (pause once the camera has arrived) and `after_fly` (pause after the book lands). Values are for the author to tune; defaults 400 and 500.

**`assets/data/dialogue.json`**: add one entry under the existing `lineSounds` object: `"player_where_first": "apprentice_hm"`. The voice plays once when the bubble starts typing (existing `VoiceService` behaviour). No change to the text keys.

**`assets/data/recipes.json`** (new, listed through the existing `assets/data/` entry in `pubspec.yaml`):

```json
{
  "recipes": [
    {
      "id": "vodyanoy_elixir",
      "title": "Vodyanoy's Morning Elixir",
      "separator": " · ",
      "groups": [
        { "source": "yaga", "heading": "From Baba Yaga:", "ingredients": [
          { "id": "aloe_gel", "name": "aloe gel" },
          { "id": "ginger", "name": "ginger" },
          { "id": "turmeric", "name": "turmeric" },
          { "id": "thyme", "name": "thyme" },
          { "id": "marjoram", "name": "marjoram" },
          { "id": "rosemary", "name": "rosemary" } ] },
        { "source": "magician", "heading": "From the Magician:", "ingredients": [
          { "id": "lemon", "name": "lemon" },
          { "id": "flaxseed_oil", "name": "flaxseed oil" },
          { "id": "honey", "name": "honey" } ] }
      ],
      "card": ""
    }
  ]
}
```

**`assets/data/journal.json`**: two entries, `points: []` (open tasks with no points; `pointsFor` already returns 0 for an empty list):

```json
{ "id": "yaga_base", "text": "Find the herbal base at Baba Yaga's", "points": [] },
{ "id": "magician_essence", "text": "Find the essence at the Magician's", "points": [] }
```

**`assets/data/scenes/crossroads.json`**:

- `paths.path_yaga` / `paths.path_wizard`: `frames` becomes `assets/images/crossroads/path_yaga_{01..30}.webp` (and wizard), `fps` 6, `then` `/yaga` / `/wizard`, and a new `light`: list of `[x, y]` fractions of the backdrop running from the sign into the forest. `path_wrong` stays as it is today (no clip, no light path added by this spec).
- `signs[*]` items get `label_en` (the English text of the label), used as the fallback before the texts load: "To the Wizard" and "To Baba Yaga". These are the same words as in `dialogue.json`.
- `pumpkins` per layout (Req. 8): list of `{ "x", "y", "size" }`.
- `snouts.dragon`: `[x, y]` fractions where the smoke ring starts. Initial value is an estimate at the right edge of `faces.dragon` (about `[0.47, 0.43]`); the author can move it in JSON.

Example `light` entry (initial points are estimates that the author tunes in JSON):

```json
"path_yaga": {
  "frames": "assets/images/crossroads/path_yaga_{01..30}.webp",
  "fps": 6,
  "then": "/yaga",
  "light": [[0.66,0.70],[0.72,0.64],[0.80,0.58],[0.90,0.50],[1.0,0.44]]
}
```

### 2. `lib/data/scene_data.dart` additions

```dart
/// A clip (frame sequence) the crossroads can play.
class PathDef {
  const PathDef({required this.frames, required this.fps,
      required this.route, required this.light});
  final String framePattern;          // "...{01..30}.webp"
  final double fps;
  final String route;                 // "/yaga" or "/wizard"
  final List<Offset> light;           // fractions of the backdrop, 0..1
  List<String> get frames => expandFramePattern(framePattern);
}

/// "dir/name_{01..30}.webp" -> ["dir/name_01.webp", ..., "dir/name_30.webp"].
/// The width of the numbers is the width of the first bound ("01" -> 2).
List<String> expandFramePattern(String pattern);
```

`SceneDef` gets `paths: Map<String, PathDef>`, `pumpkins: Map<SceneLayout, List<PumpkinDef>>`, `snouts: Map<String, Offset>`. `SceneItem` gets `labelEn`. Positions, `fps`, route and light points are read only from this file (Req. 6.3).

### 3. `lib/data/recipe_data.dart` (new)

```dart
class RecipeIngredient { final String id; final String name; }
class RecipeGroup { final String source; final String heading; final List<RecipeIngredient> ingredients; }
class RecipeDef {
  final String id, title, separator, card;
  final List<RecipeGroup> groups;
  List<RecipeIngredient> get allIngredients;           // in file order
  factory RecipeDef.fromJson(Map<String, dynamic> json);
  Map<String, dynamic> toJson();                       // for the round-trip test
}

/// The lines the Recipe_Page writes, in order (Req. 1.6).
/// Each line is (kind, text): title, heading, items.
List<RecipeLine> recipeLines(RecipeDef def);

class RecipeData {                                      // loader, singleton
  static final instance = RecipeData._();
  Future<void> load();                                  // rootBundle, once, never throws
  RecipeDef? recipe(String id);
}
```

`recipeLines` is pure: `[title, heading(g1), items(g1), heading(g2), items(g2)]`, where `items` text is `ingredient names joined by separator`.

### 4. `lib/game/recipe_store.dart` (new)

```dart
class RecipeStore extends ChangeNotifier {
  RecipeStore();
  RecipeStore.forTesting({bool persist = false});
  static final RecipeStore instance = RecipeStore();
  static const String prefsKey = 'recipe_progress';

  bool isKnown(String recipeId);
  bool isTicked(String recipeId, String ingredientId);
  Set<String> tickedOf(String recipeId);

  void markKnown(String recipeId);                     // idempotent, keeps ticks (4.2)
  void setTicked(String recipeId, String ingredientId, bool ticked);

  Future<void> load();                                 // restore from shared_preferences
  // saved as JSON {"known":["vodyanoy_elixir"],"ticked":{"vodyanoy_elixir":["lemon"]}}
}
```

Saving and restoring is best effort (try/catch like `JournalState`). `progress_reset.dart` also removes `RecipeStore.prefsKey` so debug builds start clean. Ticking is not wired to gameplay in this spec; the store and the Tonight page support it (Req. 2.8), and the game will call `setTicked` later.

### 5. `lib/game/path_choice.dart` (new, pure Dart)

The single place that decides what a tap does. It makes the "exactly one" rule testable without widgets.

```dart
enum PathPhase { locked, waiting, lifting, clip, leaving, done }

class PathChoice {
  PathPhase get phase;
  String? get chosen;                 // 'path_yaga' | 'path_wizard' | null
  int get lightPathsStarted;          // test counters
  int get clipsStarted;
  int get routesStarted;

  void unlock();                      // locked -> waiting (apprentice bubble closed)
  /// A tap on a sign or on the centre sign. Returns what the screen must do.
  PathTapResult tap(String id);
  void lightReachedForest();          // lifting -> clip   (starts the clip once)
  void clipFinished();                // clip -> leaving   (starts the route once)
  void routeOpened();                 // leaving -> done
}

enum PathTapResult { ignored, startedLightPath, openedCentre }
```

Rules:

- `locked`: every tap returns `ignored` (Req. 1.17, 6.6).
- `waiting`: `path_yaga` / `path_wizard` set `chosen`, move to `lifting` and return `startedLightPath`. `path_wrong` returns `openedCentre` and the phase becomes `done` (the screen does what it does today, see below).
- Any other phase: `ignored` (Req. 5.12, 5.13).
- `lightReachedForest` only works from `lifting`; `clipFinished` only from `clip`. Repeated calls are no-ops, so each counter stays at 0 or 1.

Centre sign: when the screen gets `openedCentre`, it navigates to the title with the stack cleared (unchanged behaviour). Because the phase is already `done`, a second tap is ignored while the navigation runs.

The screen maps `chosen` to the `PathDef` from the scene file: it starts the Light_Path animation, then the clip, then fades to `def.route`. The route is opened with `Navigator.pushNamed(context, def.route)` after the fade; `Routes.yaga`/`Routes.wizard` have the same strings.

### 6. `lib/widgets/book_painter.dart` (moved out of `book_overlay.dart`)

`BookGeometry` and `OpenBookPainter` become public with identical code. `BookGeometry.of(w, h, {double spine = 0.37})` gains an optional spine fraction (default is today's value, so the overlay is unchanged). `book_overlay.dart` imports it. No new image asset (Req. 1.4).

### 7. `lib/widgets/recipe_page.dart` (new)

```dart
class RecipePage extends StatefulWidget {
  const RecipePage({super.key, required this.recipe, required this.store,
      required this.rect, required this.onWritten});
  final RecipeDef recipe;
  final RecipeStore store;      // checkboxes read their saved state (Req. 4.3)
  final Rect rect;              // centred over the stump, in screen coordinates
  final VoidCallback onWritten; // called once, after the last line is typed
}
```

- Opens by growing from the closed-book image (`book_closed.webp`, placeholder if missing) into the painted spread; the screen plays `BookOpenSparkles` over the same rect.
- Draws `OpenBookPainter(BookGeometry.of(w, h, spine: 0.5))` inside a `ClipRRect`; text lives on the right page.
- Writes lines from `recipeLines(def)` one after another with `TypewriterText` (the next starts in `onFinished` of the previous).
- Group lines are laid out as a `Wrap` of `[checkbox][name]` items with the separator between them. Names are typed one after the other, so the text that appears equals the author's line `aloe gel · ginger · ...`. Each checkbox shows `store.isTicked(...)` and is empty on first write (Req. 1.7).
- All words come from the `RecipeDef`. The widget has no string literals (Req. 2.4).
- Calls `onWritten` once; the screen then calls `RecipeStore.markKnown` (Req. 2.5).

### 8. `lib/widgets/recipe_section.dart` (new) and `JournalPage`

`RecipeSection` is the Tonight-page view of a known recipe: the title, then each group heading with its ingredients as a vertical list with checkboxes. `JournalPage` shows it below the journal entries when `RecipeStore.instance.isKnown('vodyanoy_elixir')`, and nothing when it is not known (Req. 2.10). It listens to both `JournalState` and `RecipeStore`. `BookOverlay.open` adds `RecipeStore.instance.load()` and `RecipeData.instance.load()` to its `Future.wait`, so the section works from any screen (Req. 2.7). The checkbox is shared with `RecipePage` through a tiny `RecipeCheckbox` widget (empty or ticked, drawn like the journal's ring and check mark).

### 9. Camera focus in `CrossroadsScreen`

- New `AnimationController _focus` (1800 ms, `Curves.easeInOut`, 0 = whole crossroads, 1 = at the stump). `_focus.forward()` is the exact reverse of the pull-back: scale is `1 + 0.9 * t`, same alignment `(0, 0.15)`.
- The backdrop, the code overlays and `GuestStage` are wrapped in one `_Camera` transform (`Transform.scale` with the same alignment), so signs, glows, the candle and the pumpkins stay glued to the painting while focused. The tablecloth close-up image is not used for focus.
- Helper `Offset _viewPoint(Offset p, Size size)` applies the current camera transform to a point. `_faceAnchor` and `_waitAnchor` run their result through it, so bubble tails keep pointing at Dragon, Keeper and Vodyanoy while the camera is close.
- The stump position on screen (centre of the recipe page and start point of the flying book) comes from `stump_props.<layout>.candle`, mapped with `CoverMapper` and `_viewPoint`.

### 10. Story code in `CrossroadsScreen`

After the existing `JournalState.instance.open('guest_vodyanoy', ...)` the story continues (the `_storyActive = false` at the end of `_runStory` moves to the end of Scene 6):

```dart
// Scene 6: the recipe
_paths.lock();                                   // already locked while _storyActive
await _say('keeper_road', 'keeper_elixir_intro', anchor: _faceAnchor(size, 'keeper'));
await _focus.forward().orCancel;                 // glide in
await _pause('after_focus');
_showRecipe = true;                              // RecipePage + BookOpenSparkles
await _recipeWritten.future;                     // page typed everything
RecipeStore.instance.markKnown('vodyanoy_elixir');
_avoidRecipe = true;                             // bubbles keep off the page
await _say('keeper_road', 'keeper_book_remembers', anchor: ...);
await _say('dragon_road', 'dragon_magician_part',
    anchor: ..., onStart: _puffSmokeRing);
_showRecipe = false;                             // page closes
await _flyBookToButton();                        // BookFlyAnimation -> Book button
await _focus.reverse().orCancel;                 // camera back
JournalState.instance.open('yaga_base', announce: true);
JournalState.instance.open('magician_essence', announce: true);
await _say('vodyanoy', 'vodyanoy_hurry', anchor: _waitAnchor(...));
await _say('player', 'player_where_first');
setState(() => _storyActive = false);
_paths.unlock();                                 // waiting: signs sway, preload clips
```

- One bubble at a time: every `_say` awaits the previous one, so voices never overlap (dialogue.md). The Keeper's bubble (1.8) and the Dragon's bubble (1.9) are the only ones while the page is open, and `_avoidRects` returns the recipe page rect so they sit beside it.
- `_flyBookToButton` finds the Book button centre with a `GlobalKey` on a wrapper around `BookButton` in the `TopBar` (`RenderBox.localToGlobal`, converted to the stack's coordinates; the stack fills the screen). It then shows `BookFlyAnimation(startAnchor: stump, target: bookCentre, onCompleted: ...)` and completes a `Completer` in `onCompleted`.
- The smoke ring is a small `SmokeRing` painter (an expanding, fading ring of 3 to 5 circles, rising about 40 px) started at the `snouts.dragon` point. It ignores pointer events.
- Replays: nothing in this flow checks stored state, so Scene 6 plays in full every time (Req. 4.1). Only the journal (`open` returns false) and the store (`markKnown`) are idempotent.
- `dispose` completes pending completers, as it already does for bubbles, so leaving the screen mid-story does not hang.

### 11. Path choice in `CrossroadsScreen`

- **Waiting state** (`phase == waiting`): signs sway (`Transform.rotate`, about ±1.2 degrees around the post's foot, driven by the existing `_pulse` controller) and glow softly (a `BoxShadow` or radial glow behind the plank, opacity from `_pulse`). No arrows, no extra text. A `SwayingSignpost` wrapper adds this around the existing `Signpost`, which keeps its code-drawn painter.
- On entering `waiting`, `preloadFrames(context, frames)` runs in the background for both clips (6 frames at a time, as the helper already does). It runs once (guarded by a flag) and never blocks input.
- **Tap on a sign** → `PathChoice.tap` returns `startedLightPath`:
  1. The tapped sign lifts a little (`_lift` controller, 300 ms, translate up about 8 px).
  2. `LightPathPainter` draws a stream along `PathDef.light` (mapped with `CoverMapper`) for about 1.2 s: a polyline with a glowing head and a fading tail (a few strokes, no particles). When it completes: `PathChoice.lightReachedForest()`.
  3. **Clip**: `PathClipPlayer` takes over. It first loads the frames and keeps only the ones that decode (`decodableFrames`), so a missing frame is skipped (Req. 5.15). It crossfades in over 300 ms, shows frames at `fps` 6 with a ticker, and crossfades out over 300 ms at the end. The clip fills the screen with `BoxFit.cover` like the backdrop.
  4. While the clip plays all Code_Overlays and all Ambient_Life are hidden/stopped (Req. 5.11, 8.8); the clip already contains Vodyanoy, the candle, the pumpkins and the signs.
  5. After the last frame: `PathChoice.clipFinished()`, then the fade to the route, `evictFrames` for both clips (Req. 5.14), `Navigator.pushNamed(context, def.route)`, `PathChoice.routeOpened()`.
  6. If every frame is missing, the clip is skipped and the route opens right after the Light_Path (still one route).
- **Centre sign** (`path_wrong`): `PathChoice.tap` returns `openedCentre` only while `waiting` and the story is over; the screen then runs today's `pushNamedAndRemoveUntil(Routes.title, ...)`. Taps while locked, lifting, in a clip or leaving are ignored.

```dart
/// Frames that can be decoded, in order. A frame that fails is skipped.
Future<List<String>> decodableFrames(
    BuildContext context, List<String> frames,
    {Future<bool> Function(String path)? probe});
```

`probe` is injectable so a test can mark any subset of frames as missing.

### 12. Text-key fix (Req. 7)

```dart
class DialogueService {
  /// Notifies when the texts have been loaded (or failed to load).
  final ValueNotifier<bool> ready = ValueNotifier(false);

  /// The text for [key]. Never returns the key itself: a miss returns
  /// [fallback] (the English text the caller holds from a data file), or ''.
  String get(String key, {String? fallback});
}
```

- `load()` sets `ready.value = true` at the end (also after a failure; the cache is then `{}` and callers use their fallback).
- `get`: cache hit → value; miss or not loaded → `fallback ?? ''`. The miss is still logged with `debugPrint`. The returned string is never the key.
- `main()` awaits `DialogueService.instance.load()` before `runApp`, so hot restart and the first frame already have the texts. `TitleScreen` keeps calling `load()` (a no-op when loaded).
- New widget `DialogueLabel` (`lib/widgets/dialogue_label.dart`): `ValueListenableBuilder<bool>(ready)` that rebuilds with `get(key, fallback: ...)`, so a label built before the load shows English and then updates (Req. 7.4, 7.5). The crossroads signposts use it with `SceneItem.labelEn` as the fallback. `Signpost` already wraps its label in the translating `Text`.
- Req. 7.6: the other places that call `DialogueService.instance.get` (title play button, intro skip, placeholders, sound toggle tooltip, globe tooltip and snackbar) switch to `get(key, fallback: ...)` inside `DialogueLabel` or a `ValueListenableBuilder` where they build a label. Since these screens run after `main()` has loaded the texts, the fallback only matters in tests or when the file fails to load; there they show the English word held in the call site's data. Where no data-file text is at hand, the label stays empty rather than showing a key (see Error Handling).
- `StoryData.line(key)` also stops returning the key on a miss: it returns `''` and logs. Story keys are not shown in the UI today, but a missing story key must not leak as text either.

### 13. Ambient life (last task)

All in `lib/widgets/ambient_life.dart` plus pure helpers in `lib/game/ambient_rules.dart`. Wrapped in `IgnorePointer` (Req. 8.11).

- **Jack-o'-lanterns**: one `AmbientPumpkin` (reuses `_PumpkinPainter` made public as `PumpkinPainter` with a `face` parameter: `normal`, `winkLeft`, `grin`) at each `pumpkins` anchor for the current layout. The light flickers with a small sine of `_pulse` plus a per-pumpkin phase.
- **Winks**: a `Timer` picks a random pumpkin and shows a changed face for ~400 ms. The next delay is `nextWinkDelay(random)`, a random value in 6 to 10 seconds (Req. 8.4).
- **Bats**: 2 to 3 `Bat` silhouettes (a small painter with flapping wings, two shapes) fly across on random paths inside the upper third of the screen, one at a time with pauses.
- **Ghost**: one semi-transparent ghost drifts between the far trees and fades in and out (opacity from a slow controller).
- **Candle**: the code-drawn candle wax colour in `stump_props.dart` changes from white to a creamy ivory (`0xFFF3E7C9`) (Req. 8.7).
- **Keep-out**: the layer builds its random positions in the free band of the screen. `ambientKeepOut(...)` returns the face rectangles of the Dragon and Keeper (`faces`), the Vodyanoy face and the current bubble rects; bats and ghost choose paths that do not enter them (they re-roll a path that does). The rects are tiny compared to the sky band, so a path always exists; if none is found, the item is skipped for that cycle.
- **Pause rule**: `bool ambientRunning({required bool clipPlaying, required bool bookOpen}) => !clipPlaying && !bookOpen`. The screen reads `BookOverlay.isOpen` through a `ValueNotifier<bool>` that `BookOverlay` updates (a small addition: `isOpenNotifier`), and `PathChoice.phase`. When not running, the timers and controllers are stopped and the layer is removed; on resume the timers restart (Req. 8.8 to 8.10).
- No images, no particle system; at most 3 bats + 1 ghost + the pumpkins.

### 14. Tests

| File | Kind | Covers |
|---|---|---|
| `test/game/path_choice_prop_test.dart` | property | Properties 1, 2, 3 |
| `test/game/journal_tasks_prop_test.dart` | property | Property 4 |
| `test/game/recipe_store_prop_test.dart` | property | Properties 5, 6 |
| `test/data/recipe_data_prop_test.dart` | property + example | Property 7 and the real `recipes.json` (nine ingredients, groups, order, empty `card`) |
| `test/data/dialogue_fallback_prop_test.dart` | property | Property 8 |
| `test/data/scene_paths_prop_test.dart` | property + example | Properties 9, 10 and the real `crossroads.json` (patterns, fps, routes, light points, files exist) |
| `test/game/ambient_rules_prop_test.dart` | property | Property 11 |
| `test/game/bubble_layout_prop_test.dart` (extend) | property | Property 12 |
| `test/widgets/recipe_scene_test.dart` | widget (Req. 9.1, 9.2) | Plays Scene 6, opens `BookOverlay` on Tonight, finds "Vodyanoy's Morning Elixir" and nine unticked checkboxes; replays Scene 6 and checks `yaga_base` and `magician_essence` appear once each |
| `test/widgets/path_choice_test.dart` | widget (Req. 9.3) | Taps each sign, checks the `path_yaga_*` / `path_wizard_*` frames are shown and the route is `Routes.yaga` / `Routes.wizard` (a `NavigatorObserver` records pushes) |
| `test/widgets/signpost_label_test.dart` | widget (Req. 9.5) | Builds a `Signpost` through `DialogueLabel` before the texts are loaded, expects the English label, then loads and expects the loaded text; no `Text` on screen contains `crossroads.` |

Widget tests follow `first_guest_test.dart`: silent voice backend, `SharedPreferences.setMockInitialValues({})`, `SceneDef` passed in, no network. The widget tests that tap signs start the screen with a `pathChoiceStartsUnlocked` test hook (the `@visibleForTesting` `scene` parameter pattern already used) so they do not have to play the whole story; the story test plays it end to end once.

## Data Models

```text
RecipeDef { id, title, separator, card, groups: [RecipeGroup] }
RecipeGroup { source: 'yaga'|'magician', heading, ingredients: [RecipeIngredient] }
RecipeIngredient { id, name }
RecipeLine { kind: title|heading|items, text }

RecipeStore state { known: Set<recipeId>, ticked: Map<recipeId, Set<ingredientId>> }
  persisted JSON under 'recipe_progress'

PathDef { framePattern, fps, route, light: [Offset 0..1] }
PathChoice state { phase, chosen, counters }

SceneDef additions { paths: {id: PathDef}, pumpkins: {layout: [PumpkinDef]}, snouts: {name: Offset} }
```

## Error Handling

| Situation | Behaviour |
|---|---|
| `recipes.json` missing or malformed | `RecipeData.load` logs and leaves it empty. Scene 6 skips the recipe page (the speech and the journal tasks still play). The Tonight page shows no recipe section. |
| `book_closed.webp` missing | `PlaceholderWidget` labelled "Book", as `BookFlyAnimation` does today. |
| Path clip frame missing or fails to decode | Frame skipped (`decodableFrames`). If none decode, no clip; the route opens after the Light_Path. |
| Scene file has no `paths`/`light` for a sign | The tap lifts the sign, skips the light/clip and opens the route directly (still exactly one route). |
| Book button not laid out when the book should fly | Fall back to the top-right corner of the stack (where the button sits). |
| `DialogueService` not loaded / key missing | `get` returns the caller's English `fallback`, else `''`; never the key. |
| `StoryData` not loaded / key missing | `line` returns `''` (and logs). |
| `shared_preferences` fails | Best effort, like `JournalState`: the game goes on in memory. |
| Screen leaves mid-story | `_go` stops the story; completers are completed in `dispose`; controllers are disposed; image cache eviction still runs for clips that were preloaded. |
| Taps during Light_Path, clip or fade | Ignored by `PathChoice`. |
| Missing author text | Not applicable here: all texts are given. If one is ever missing, the data file holds `TODO: text from author` and the app shows it as is. |

## Testing Strategy

- **Property tests** (Dart, the project's `propTest`/`Gen` helper, 100 iterations, seeds reported on failure) for the pure logic: `PathChoice`, `RecipeStore`, `recipeLines`, `DialogueService.get`, `expandFramePattern`, `decodableFrames`, journal opening, ambient rules, bubble avoid rects.
- **Unit/example tests** for the data files (`recipes.json`, `journal.json`, `crossroads_story.json` keys, `crossroads.json` paths, the confirmed `dialogue.json` keys).
- **Widget tests** for the three flows required by Req. 9.1 to 9.5.
- No UI-pixel or animation-curve tests (easing, glow, sway, sparkles are checked by eye).
- Each property test is tagged `Feature: recipe-and-path-choice, Property N: ...`.
- Gate: `flutter analyze` (no errors, warnings or infos) and `flutter test` (all, existing and new). Neither a commit nor a push is made.

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Exactly one light path, one clip and one route

For any sequence of events made of taps on `sign_yaga`, `sign_wizard` and `path_wrong`, double taps, taps during the light path, taps during the clip, and the completion events (`lightReachedForest`, `clipFinished`, `routeOpened`) in any order and with any repetition, after the controller is unlocked and the sequence has run to its end with the completions delivered, `lightPathsStarted`, `clipsStarted` and `routesStarted` are each at most 1, and they are each exactly 1 whenever at least one sign tap came while the controller was waiting.

**Validates: Requirements 5.12, 5.13, 9.4**

### Property 2: Taps are ignored until the story unlocks the choice

For any sequence of taps (on either sign or on the centre sign) delivered while the controller is locked, every tap returns `ignored`, the phase stays `locked`, and all counters stay 0. After `unlock()` the first sign tap is accepted.

**Validates: Requirements 1.17, 6.6, 9.4**

### Property 3: The chosen sign decides the clip and the route

For any scene data with two paths and for any first accepted sign tap, `chosen` equals the tapped sign's path id, the clip frames come from that path's pattern (`path_yaga_*` for `path_yaga`, `path_wizard_*` for `path_wizard`), and the route opened is that path's `route` (`/yaga` or `/wizard`). Later taps on the other sign never change `chosen`.

**Validates: Requirements 5.4, 5.5, 5.7, 5.8, 6.1**

### Property 4: Journal tasks are added once

For any number of Scene 6 plays n ≥ 1 and any interleaving with other journal calls, calling `open('yaga_base', announce: true)` and `open('magician_essence', announce: true)` on each play leaves each id in the journal exactly once, and the total number of "+" awards (the `lastAward` serial) raised by these two tasks is exactly 2, all on the first play.

**Validates: Requirements 3.2, 3.3, 3.5**

### Property 5: Recipe progress survives a restart

For any known flag and any subset of the nine ingredient ids marked as ticked, saving the `RecipeStore` and restoring it into a fresh store (mock `shared_preferences`) gives the same known flag and the same ticked set.

**Validates: Requirements 2.9, 4.3**

### Property 6: Replay never loses what the player ticked

For any set of ticked ingredient ids, calling `markKnown('vodyanoy_elixir')` any number of times (the replay) leaves the recipe known and leaves the ticked set unchanged. Ticking and unticking any id affects only that id.

**Validates: Requirements 2.5, 4.2, 2.8**

### Property 7: The recipe page lines come from the data

For any valid `RecipeDef` (any title, separator, headings and non-empty ingredient lists), `recipeLines` returns the title, then for each group in order its heading and its names joined by the separator; the number of ingredient names across the item lines equals the number of ingredients (nine for `vodyanoy_elixir`); and `RecipeDef.fromJson(def.toJson())` equals `def`.

**Validates: Requirements 1.6, 1.7, 2.2, 2.3, 2.4**

### Property 8: A label never shows a key

For any key that starts with `crossroads.`, any cache state of `DialogueService` (not loaded, loaded but empty, loaded with a random subset of keys) and any fallback string that does not contain `crossroads.`, `get(key, fallback: f)` returns the cached value when the key is present, otherwise `f`; and the result never equals the key and never contains `crossroads.`. Without a fallback the result is the cached value or `''`.

**Validates: Requirements 7.1, 7.2, 7.3, 7.4, 7.6, 9.5**

### Property 9: Frame patterns expand to the numbered files

For any directory, name, extension and range `{a..b}` with `1 ≤ a ≤ b ≤ 99`, `expandFramePattern` returns `b - a + 1` paths in ascending order, each number padded to the width of the first bound, and each path replaces the whole `{a..b}` placeholder. For the two real patterns it returns 30 paths each, and every one of them exists as an asset.

**Validates: Requirements 6.1, 6.3, 6.4**

### Property 10: A missing frame never stops the clip

For any set of frames and any subset of them that fails to decode, `decodableFrames` returns exactly the frames that decode, in their original order, and a `PathChoice` run whose clip uses that list still reaches exactly one route (also when the list is empty).

**Validates: Requirements 5.15, 5.13**

### Property 11: Ambient life timing and pausing

For any random source, `nextWinkDelay` returns a duration between 6 and 10 seconds inclusive, and for any pair of flags `ambientRunning(clipPlaying, bookOpen)` is true exactly when both are false. For any `pumpkins` list in the scene file, every anchor and size lies in 0..1.

**Validates: Requirements 8.2, 8.4, 8.8, 8.9, 8.10**

### Property 12: Bubbles keep off the recipe page

For any screen size and any recipe page rectangle placed over the stump, `layoutBubbles` with that rectangle in `avoid` returns bubble rectangles that do not intersect it whenever a free position exists, and bubbles still never overlap each other or the speaker's face.

**Validates: Requirements 1.15**
