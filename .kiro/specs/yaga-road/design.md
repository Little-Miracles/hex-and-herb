# Design Document: yaga-road

## Change of 12 November: real fog, and steam over the cauldron

`FogPainter` (`lib/widgets/road_fog.dart`) draws one layer: a dark gradient body, then for every fog layer `billows` squashed circles with long soft radial gradients (even ones light, odd ones shaded), positions on a tile of 1.8 screen widths that wraps outside the screen, drift by whole cycles per 60 s loop in alternating directions. `openness = 1 - strength / startOpacity` stretches the billows away from the middle (front layers more) and carves a clearing (`dstOut`) near the road; the layer is composited with `1 - 0.3 * openness`, so the fog keeps most of its strength and the hut stays hidden until the trial. A final `dstIn` gradient clears the lower part. `foggedOpacity` never goes below 0 and never up with more steps. Config: see requirement R-F4; `FogLayerCfg` has `billows` and `size`. Tests: pixels at the start, mean alpha and clearing for steps 0 to 3, the property for any number of steps, the config ranges.

`paintCauldronSteam` (`lib/widgets/hut_inside_effects.dart`) draws `steamParticles` wisps: each a squashed, leaning radial gradient on a swaying path, widening as it rises, tinted from green to pale. `paintSteamPuffs` stays for the kitchen. Tests: wisp count, softness, tint, a real `HutInsideEffects` pump.


## Overview

After the player taps "To Baba Yaga" and the `path_yaga` clip ends, `Routes.yaga` opens a new `YagaRoadScreen` (replacing `YagaPlaceholderScreen`). One screen runs a small stage machine:

```
walk (fog, 3 steps, footprints) -> dark (candle out, hand prints, ghost)
  -> ropes (3 creatures, candle timer, drag to pull)
       |-- right pull -> glade (rings, hut_wait loop, spell bubble, hut_turn, door) -> YagaHutScreen
       |-- timeout    -> new round
       '-- wrong pull -> flash to black -> 50%: back to the crossroads (helper line)
                                         -> 50%: Wizard's road (menu / angry Wizard)
```

All positions, timings, counts, clip names, fps values, rope data and the three helper lines live in `assets/data/scenes/yaga_road.json`. The other new player-facing texts live in the same file under `texts` (word for word). Game rules (random right creature, points, wrong outcome, glade once) live in a UI-free class in `lib/game/`, so they can be property-tested.

Everything that already works stays. Changes to existing files are small and listed in "Changes to existing code".

### What I read before designing (real names and APIs)

| Existing piece | Fact used by this design |
|---|---|
| `main.dart` | `Routes.yaga = '/yaga'` is in the `routes:` map and builds `YagaPlaceholderScreen`. Only `main.dart`, `dialogue.json` (`yaga.coming_soon`) and `dialogue_fallbacks.dart` mention the placeholder. No test refers to it. Tests build their own `MaterialApp` with `onGenerateRoute`. |
| `CrossroadsScreen` | `_openRoute` does `Navigator.pushNamed(context, route)`, awaits it, then rebuilds `_paths = PathChoice()` and calls `_unlock()`. `_say(speaker, key)` shows bubbles with `StoryData` lines. `_glowPath(id)` uses the `pathglow` items `glow_yaga` / `glow_wizard`. `_ambientReady` needs `_paths.phase != locked`. |
| `PathChoice` (`game/path_choice.dart`) | Pure phases `locked, waiting, lifting, clip, leaving, done`; `tap(id)` returns `PathTapResult`. |
| `StoryData` / `intro_speakers.json` | Speaker anchors with colours: `player` (gold, bottom centre), `dragon_road`, `keeper_road`. |
| `BubbleStage` / `BubbleEntry` | `BubbleEntry(id, text, anchor, onDone, speaker, lineKey)`; text goes through `TranslationService.instance.t`; voice via `VoiceService.speak(speaker, audio, lineKey:)` on first frame; `avoid:` rectangles. Pages last at least 5 s. |
| `VoiceService` + `dialogue.json` | `voices` per speaker (`dragon_road`, `keeper_road`, `yaga` = `laugh_witch_cackle`). `lineSounds` maps a line key to one human sound. The apprentice has no `voices` entry. |
| `AudioService` | One shared `AudioPlayer`. Every `playOnce`/`loop`/`playThenLoop` disposes the previous player first, so two sounds can never overlap and a new sound cuts the old one. Gated by `allowPlayback()` and `AudioState.isSoundOn` at start only. No completion callback and no duration API. |
| `JournalState` | `score` only goes up, `lastAward` (`PointsAward(serial, points)`) drives `PointsFloat`/`PointsRise`, which prints `+N`. No way to subtract yet. |
| `CandleTimer(fraction, flicker, lit, size)` | Stateless; the caller owns the clock. |
| Intro `_FootprintsPainter` | Private, fixed to 8 step times; `_drawBoot` draws a glowing boot print with `HexColors.ghostGlow`. |
| `GhostFlight` | Fixed loop path; frames `kGhostFrames` (`ghost_fly_01..30`, `frame_cache.dart`). |
| `DropRipples(t, child)` | Rings from the fixed `kVanishPoint`, revealing `child`. |
| `CoverFrames`, `CoverImage`, `CoverMapper` | Square frames with `BoxFit.cover`; `CoverMapper.toScreen(x, y)` maps image fractions to screen. |
| `preloadFrames`, `evictFrames`, `numberedFrames`, `decodableFrames`, `PathClipPlayer` | Batch preload (6 at a time), evict, frame name helper, frame probe for tests. |
| `TopBar(bookButton:)`, `PlaceholderWidget(label, color)`, `Text` from `tr_text.dart` | Shared top bar, labelled placeholder, translating text. |
| `TitleScreen` | Debug-only bug-icon `_debugJumpToRules` (`kDebugMode`). |
| Tests | `propTest(name, body, iterations, seed)` and `Gen` in `test/helpers/prop_test.dart` (prints the failing seed). No PBT package is added. |

Asset facts (measured): `yaga_road_bg.webp` 1536x1536, `wizard_road_bg.webp` 1024x1024, `hut_wait_*` (30) and `hut_turn_*` (50) 1024x1024, `yaga_hut_inside.webp` **1536x719 (wide)**, `creature_bat/ghost.webp` ~240-380 x 420. All files are within the size budget. Sounds in `assets/audio/` (all present) have these durations: footsteps 5.0 s (footfalls at 0.2, 0.72, 1.24 s ...), candle_out 1.2, creak 1.6, wind_howl 4.0, apprentice_oh 0.55, apprentice_hm 0.63, creature_squeak 0.55, rope_climb 0.84, drop_ripple 3.0, laugh_witch_cackle 3.5, hut_stomp 5.0, spell_wrong 0.73, wrong_path_laugh 2.6, thunder 2.6, ghost_whoosh 2.2, laugh_ghost_echo 5.6.

## Architecture

```mermaid
flowchart TD
  CR[CrossroadsScreen] -- pushNamed Routes.yaga --> YR[YagaRoadScreen]
  YR -- logic --> RR[RopeRound game/rope_round.dart]
  YR -- data --> CFG[YagaRoadConfig data/yaga_road_config.dart]
  YR -- sounds --> SFX[RoadSfx game/road_sfx.dart]
  SFX --> AS[AudioService single player]
  YR -- bubbles --> BS[BubbleStage + VoiceService]
  RR --> LED[PointsLedger = JournalState]
  YR -- pushReplacement --> YH[YagaHutScreen]
  YR -- pop RoadExit --> CR
  CR -- pushNamed Routes.yaga args startAtRopes --> YR
```

### Navigation and results

- `Routes.yaga` stays. A new `Routes.yagaHut = '/yaga-hut'` is added.
- Both routes use a small `FadeRoute` (a `PageRouteBuilder`, 500 ms fade) built in `onGenerateRoute`, so "fade to ..." in the requirements is real. The `routes:` entry for `Routes.yaga` moves to `onGenerateRoute`; the other entries stay.
- `YagaRoadArgs { bool startAtRopes }` travels in `RouteSettings.arguments`. Default (no args) = start at `walk`.
- The road leaves the crossroads route underneath it. Going back is `Navigator.pop(context, RoadExit.wrongBack | RoadExit.wizardAnger)` (a plain enum). The crossroads already awaits the pushed route, so it receives the result in `_openRoute`.
- Going into the hut uses `pushReplacementNamed(Routes.yagaHut)`. Back from the hut returns to the crossroads exactly like the old placeholder did.

### Stage machine

`enum RoadStage { walk, dark, ropes, glade, wrongFlash, wizardRoad, leaving }` lives in the screen state. `startAtRopes` (debug jump, shortcut from the glowing sign, "Back to Baba Yaga") begins at `ropes` and skips footsteps, darkness, and the `path_yaga` clip. The screen stack for every stage (bottom to top):

1. `Image` of the stage background (cover, with placeholder fallback)
2. code-drawn layers: fog, footprints, hand prints, ghost (each in `IgnorePointer`)
3. ropes layer (receives pointers) and glade layers
4. `BubbleStage` (with `avoid:` = rope hit boxes, so bubbles never sit on a rope)
5. flash / darkness overlay (`IgnorePointer`)
6. `TopBar(bookButton: BookButton())` (always last, so fog and flashes never cover it)

Decorative layers sit below the ropes layer, or are wrapped in `IgnorePointer`, so a press on a creature always reaches it (R4.11).

## Components and Interfaces

### New files

| File | Purpose |
|---|---|
| `assets/data/scenes/yaga_road.json` | All positions, timings, counts, clips, rope data, texts, wrong lines |
| `lib/data/yaga_road_config.dart` | `YagaRoadConfig` (immutable) + `fromJson` / `toJson` / `==`; `YagaRoadConfigError(field, kind)`; `load()` |
| `lib/data/yaga_road_texts.dart` | `YagaRoadTexts.resolve(key)`: exact author text or `TODO: text from author` |
| `lib/game/rope_round.dart` | `Creature`, `RoundPhase`, `RopeRound`, `PointsLedger`, `WrongOutcome`, `WizardChoice` |
| `lib/game/rope_body.dart` | Pure rope physics: `climbSpeed`, `RopeBody` (position, grab, drag, release, update) |
| `lib/game/road_plans.dart` | Pure plans: `WalkPlan`, `HandPrintPlan`, `LightningPlan`, `foggedOpacity`, `pickHelper`, `pickLine` |
| `lib/game/road_sfx.dart` | `RoadSfx` (named sounds, sound gating, stop on mute, injectable backend) |
| `lib/screens/yaga_road_screen.dart` | `YagaRoadScreen` + `YagaRoadArgs` + `RoadExit` |
| `lib/screens/yaga_hut_screen.dart` | `YagaHutScreen` (replaces `yaga_placeholder_screen.dart`, which is deleted) |
| `lib/widgets/road_fog.dart` | `RoadFog` (code-drawn mist layers) |
| `lib/widgets/glow_prints.dart` | `paintGlowBoot`, `paintGlowHand`, `GlowPrintsPainter` |
| `lib/widgets/rope_stage.dart` | `RopeStage`: ropes, creatures, pointer handling |
| `lib/widgets/code_spider.dart` | `CodeSpider` (legs animate) |
| `lib/widgets/ghost_cross.dart` | `GhostCross` (edge to edge, uses `kGhostFrames`) |
| `lib/widgets/spell_prompt.dart` | `SpellPrompt` (tappable, pulsing frosted bubble) |
| `lib/widgets/hut_glade.dart` | `HutGlade` (`hut_wait` loop, crossfade to `hut_turn`, door glow) |
| `lib/widgets/wizard_view.dart` | `WizardView` (backdrop, balcony life, menu, lightning, whirl) |
| `lib/widgets/lightning_painter.dart` | Branching bolt painter |
| `lib/widgets/hut_inside_effects.dart` | Fire, steam, lantern painters (<= 30 particles) |
| `lib/widgets/road_flash.dart` | Full-screen black/white flash and darkness fade |
| `test/...` | See Testing Strategy |

### Changes to existing code (all small, behaviour-preserving)

| File | Change |
|---|---|
| `main.dart` | Add `Routes.yagaHut`; `Routes.yaga` built by `onGenerateRoute` with `FadeRoute`; remove the placeholder import and entry |
| `screens/intro_screen.dart` | Move the body of `_drawBoot` to the public `paintGlowBoot` in `glow_prints.dart`; `_FootprintsPainter` calls it. Same code, same output. (If the author prefers zero risk to the intro, the boot drawing is copied instead; nothing else changes.) |
| `widgets/intro_effects.dart` | `DropRipples` gets an optional `Offset centre` (fractions, default `kVanishPoint`). Intro call site is unchanged |
| `game/path_choice.dart` | New phase `helping`, new result `openedShortcut`, methods `holdForHelpers()` and `openShortcut({bool yagaOnly})`. Existing methods and results are untouched |
| `screens/crossroads_screen.dart` | `_openRoute` receives the `RoadExit`; new `_runReturn(RoadExit)`; new `_sayText(speaker, text, lineKey)` that wraps `_say`'s machinery for a text that is not in `StoryData` |
| `game/journal_state.dart` | Add `int deduct(int amount)` (see below); implements `PointsLedger` |
| `widgets/points_float.dart` | `PointsRise` shows `-N` (minus sign, same style) when `points < 0` |
| `screens/title_screen.dart` | Second debug icon `debug_jump_yaga_road` inside the same `if (kDebugMode)` |
| `data/dialogue_fallbacks.dart`, `assets/data/dialogue.json` | Remove `yaga.coming_soon` (`placeholder.back_button` stays, the Wizard placeholder uses it). Add `lineSounds` for the new line keys. Add `"wizard": { "start": "voice_wizard" }` to `voices` (same shape as `yaga`; `VoiceService` builds `assets/audio/voice_wizard.mp3` from the name) |
| `pubspec.yaml` | Add `assets/images/yaga_road/` |
| `devpost/build-log.md` | One new entry (R14); older entries unchanged |
| `widgets/candle_timer.dart`, `story_bubble.dart`, `audio_service.dart`, `voice_service.dart` | **Not changed** |

### `JournalState.deduct`

```dart
/// Takes up to [amount] points away; the score never goes below 0.
/// Returns the points really taken. Shows a "-N" award only when > 0.
int deduct(int amount) {
  final taken = amount.clamp(0, _score);
  if (taken == 0) return 0;
  _score -= taken;
  lastAward.value = PointsAward(++_serial, -taken);
  _changed(); // saves locally, like complete()
  return taken;
}
```

`PointsAward` keeps its fields; a negative `points` means a deduction. The only other reader of `lastAward` is `PointsFloat`, which only builds a `PointsRise`. The "once per wrong Pull" rule is enforced by `RopeRound`, not by this method.

### `RopeRound` (UI-free game rules)

```dart
enum Creature { spider, bat, ghost }
enum RoundPhase { idle, running, wrongPending, wizardMenu, wizardAngry, glade }
enum PullResult { none, ignored, right, wrong }
enum WrongOutcome { crossroads, wizardRoad }
enum WizardChoice { goOn, crossroads, backToYaga }

abstract class PointsLedger {
  int get score;
  int deduct(int amount); // returns points really taken
}

class RopeRound {
  RopeRound({required this.ledger, required this.pullDistance, Random? random});
  final PointsLedger ledger;
  final double pullDistance;          // same unit as the drag passed to drag()

  RoundPhase get phase;
  Creature? get rightCreature;        // non-null whenever phase == running
  Creature? get held;
  int get round;                      // 0 before the first startRound()
  int get gladeSignals;               // 0 or 1, ever
  int get wrongPulls;
  int get timeouts;

  void startRound();                  // uniform pick of rightCreature, held = null
  bool grab(Creature c);              // only while running and nothing held
  PullResult drag(Creature c, double distance); // distance is the downward drag
  bool release(Creature c);           // true = the creature scrambles back up
  void timeout();                     // running: release, new round, points unchanged
  WrongOutcome chooseWrongOutcome();  // only in wrongPending; 50/50
  void wizardChoose(WizardChoice c);  // only in wizardMenu
  void wizardAngerDone();             // wizardAngry -> idle (deduction already applied)
}
```

Rules:

- `startRound()` sets `rightCreature = Creature.values[random.nextInt(3)]`, `held = null`, `phase = running`, `round++`. It does nothing once `gladeSignals == 1`.
- `drag(c, d)`: if `phase != running` or `held != c` -> `ignored`. If `d < pullDistance` -> `none` (nothing changes, so a tap with tiny `d` is harmless). If `d >= pullDistance`: `held = null`; if `c == rightCreature` -> `phase = glade`, `gladeSignals = 1`, `right`; otherwise `phase = wrongPending`, `ledger.deduct(1)`, `wrongPulls++`, `wrong`. Because the phase leaves `running` at that moment, a second pull in the same round is `ignored` (R4.9, R7.5).
- `release(c)`: only when `held == c`; clears `held`; returns true so the UI plays `rope_climb`.
- `timeout()`: only when `phase == running`; clears `held`; `timeouts++`; calls `startRound()` again. Points unchanged (R4.10, R4.12).
- `chooseWrongOutcome()`: `random.nextBool()` -> `crossroads` or `wizardRoad`; for `wizardRoad` the phase becomes `wizardMenu`; for `crossroads` the phase becomes `idle`.
- `wizardChoose(goOn)`: phase `wizardAngry`, no deduction yet. `crossroads`: phase `idle`, no deduction. `backToYaga`: `startRound()`, no deduction. Calls in any other phase are ignored (R9.8).
- `wizardAngerDone()`: only in `wizardAngry`; calls `ledger.deduct(1)` once (when the Apprentice is thrown back, R10.5) and sets the phase to `idle`.
- The wrong-outcome deduction and the anger deduction are two different events (a player who gets the Wizard's road and then chooses "Go on" loses 2 in total, as the requirements say).

`JournalState implements PointsLedger` (`score` already exists). Tests use `MemoryLedger`.

### `RopeBody` (pure rope physics)

```dart
double climbSpeed(double t, {required double start, required double full, required double ramp});
// start at t=0, linear to full at t=ramp, then full. start < full.

class RopeBody {
  RopeBody({required this.length, required this.pullDistance, required this.minY});
  // Units: fractions of screen height. length = end of the rope.
  double get restY => length - pullDistance;  // where the creature hangs on appearance
  double y;           // current position of the creature's top
  bool held;
  void update(double dt, double speed); // not held: y = max(minY, y - speed*dt)
  void grab();
  void dragTo(double dy);   // held: y = clamp(grabY + dy, minY, length)
  void release();           // held = false; climb restarts from t = 0 (ramp starts again)
}
```

The creature appears at `restY`, so a full pull of `pullDistance` ends exactly at the end of the rope (`length`). The climbing creature stops at `minY` (a visible value from the config), so it can always be grabbed until the timer ends. Rope lengths are in `config.ropes[i].length`; the parser rejects three lengths that are not pairwise different.

### `rope_hint.dart` (help after wrong pulls in a row)
```dart
enum RopeHintLevel { none, soft, strong }
RopeHintLevel ropeHintLevel(int wrongInRow, {required int softAfter, required int strongAfter});
int? hintedRope(List<Creature> onRope, Creature? right, RopeHintLevel level); // the rope that holds the Right_Creature
class RopeHintTracker { static final instance; int wrongInRow; recordWrong(); recordRight(); reset(); level(...); }
```
`RopeHintTracker.instance` lives for the app run (memory only). `RopeStage` records a wrong or right pull when it forwards it, and reads the level when a round begins (`_beginRound`): the glow (`assistGlowKey`, a warm radial gradient behind the creature, pulsing for `strong`), the extra wiggle (when the creature appears) and the sparkle on its bubble (`assistSparkleKey`) belong to the hinted rope only. `TitleScreen.initState` resets the tracker. Numbers: `ropes.assist` in `yaga_road.json` (`AssistCfg`).

### `road_plans.dart` (pure, seedable)

```dart
class WalkPlan {            // 3 steps
  WalkPlan(int stepCount, int footprintPoints);
  List<int?> get footprintIndexPerStep; // step k -> point index k, or null if no point
  int get footprintsShown;              // min(stepCount, footprintPoints)
}
double foggedOpacity(double start, double reducePerStep, int steps);
// start * (1 - reducePerStep * steps), reducePerStep in [0.05, 0.10]

class HandPrintPlan {       // 4..6 prints
  static HandPrintPlan make(Random r, List<Offset> leftPoints, List<Offset> rightPoints, cfg);
  List<HandPrintEvent> events; // atMs, side (alternating), pointIndex
}
class LightningPlan {       // 2..3 strikes
  static LightningPlan make(Random r, LightningCfg cfg);
  List<Strike> strikes; // startMs, flashMs, shakeMs, shakeAmplitudePx(<=12), seed for the bolt shape
  int get thunderCount => strikes.length;
}
Creature? pickHelperIndex... // see below
T pickOne<T>(Random r, List<T> items); // used for the helper (Dragon or Keeper) and for the wrong line
```

Steps use the real footfall times of `footsteps.mp3` (0.2, 0.72, 1.24 s) from the config: the file plays once from the start of the walk and is cut after the third footfall (`footstepsStopMs`). A footprint appears at each configured step time even when the sound is off.

### `RoadSfx` (sounds of this feature)

```dart
typedef SfxPlay = Future<void> Function(String path, AudioState audio);
class RoadSfx {
  RoadSfx({required AudioState audio, required Map<String, double> seconds,
           SfxPlay? play, Future<void> Function()? stop});
  Future<void> play(String name);     // 'assets/audio/$name.mp3', no-op when sound is off
  Future<void> playAndWait(String name); // plays, then waits seconds[name]
  Future<void> stopAll();
  void dispose();                     // removes the AudioState listener
}
```

- Default `play` = `AudioService.instance.playOnce`; default stop = `AudioService.instance.stop`.
- `RoadSfx` listens to `AudioState`; when `isSoundOn` becomes false it calls `stopAll()` immediately (well inside 200 ms). `AudioService` itself only checks the toggle at start, so this listener is what makes R11.4 true. It also stops the looping voice through the existing `VoiceService.instance.stop`.
- `seconds` come from `config.sounds`. They replace the missing completion callback, so sequences ("creak, then wind_howl", "after laugh_witch_cackle") are driven by data. With sound off, `playAndWait` skips the wait for the sound but the story waits the same time through the stage timers so the order and pacing stay the same (R3.8, R6.5).
- **Single channel consequence:** `AudioService` has one player, so sounds never overlap, but a later sound cuts an earlier one. The design orders sounds so nothing important is cut (see "Sound plan").

### `YagaRoadConfig` (`assets/data/scenes/yaga_road.json`)

All positions are fractions 0..1, durations seconds, speeds in **screen heights per second**, fps whole numbers 1..60. Values below are starting values measured on the pictures; the author tunes them in the JSON.

```json
{
  "scene": "yaga_road",
  "note": "Positions are fractions (0..1) of the square backdrop unless it says screen. Durations in seconds. Speeds in screen heights per second.",
  "road": {
    "backdrop": "assets/images/yaga_road/yaga_road_bg.webp",
    "fadeInSec": 1.0,
    "focus": { "phonePortrait": [0.50, 0.78], "tabletPortrait": [0.50, 0.78],
               "landscape": [0.50, 0.78], "phoneLandscape": [0.50, 0.78] },
    "fog": {
      "coverTop": 0.5,
      "startOpacity": 0.92,
      "reducePerStep": 0.07,
      "layers": [ { "speed": 0.020, "sway": 0.03, "opacity": 1.0 },
                  { "speed": 0.035, "sway": 0.05, "opacity": 0.8 },
                  { "speed": 0.050, "sway": 0.02, "opacity": 0.6 } ]
    },
    "steps": { "count": 3, "timesMs": [200, 720, 1240], "footstepsStopMs": 1700,
               "cameraMs": 600, "cameraRise": 0.02, "cameraZoom": 0.015 },
    "footprints": [ [0.50, 0.90], [0.52, 0.80], [0.49, 0.72] ]
  },
  "dark": {
    "candleOutSec": 0.8,
    "windLeadMs": 1200,
    "handPrints": { "min": 4, "max": 6, "gapMinMs": 300, "gapMaxMs": 600,
                    "left":  [[0.12, 0.55], [0.16, 0.40], [0.10, 0.70]],
                    "right": [[0.88, 0.50], [0.84, 0.65], [0.90, 0.35]] },
    "ghost": { "seconds": 3.0, "fps": 14, "height": 0.40, "y": 0.45 }
  },
  "ropes": {
    "timerSeconds": 10,
    "ropes": [ { "x": 0.25, "length": 0.62 }, { "x": 0.50, "length": 0.74 }, { "x": 0.75, "length": 0.55 } ],
    "pullDistance": 0.16,
    "tapTolerance": 0.012,
    "climbStartSpeed": 0.02, "climbSpeed": 0.10, "climbRampSec": 1.5,
    "minY": 0.12,
    "lowerSec": 0.6, "appearDelaySec": 0.8, "scrambleSec": 0.8, "restartPauseSec": 1.2,
    "creatureHeight": 0.14,
    "bubbleSpeakerColor": "0xFFD0D0DC",
    "candle": { "x": 0.08, "y": 0.16, "size": 120 },
    "assist": { "softAfter": 2, "strongAfter": 4, "softGlow": 0.3, "strongGlow": 0.7,
                "pulseSec": 1.1, "wiggleMs": 600, "wiggleDeg": 7 }
  },
  "glade": {
    "ringsSec": 2.4, "crossfadeMs": 300,
    "wait": { "dir": "assets/images/yaga_road", "prefix": "hut_wait", "count": 30, "fps": 12 },
    "turn": { "dir": "assets/images/yaga_road", "prefix": "hut_turn", "count": 50, "fps": 12 },
    "door": { "x": 0.49, "y": 0.47, "size": 0.12, "pulseSec": 1.8 },
    "imageCacheMiB": 256
  },
  "wrong": { "flashMs": 400, "afterFlashMs": 400, "fadeBackMs": 700,
             "lines": [ "Ha! The forest spun you round. Try again!",
                        "Wrong rope, little one! The spiders are laughing.",
                        "Back already? The hut won't come to you by itself!" ] },
  "wizardRoad": {
    "backdrop": "assets/images/yaga_road/wizard_road_bg.webp",
    "fadeMs": 500,
    "balcony": [0.62, 0.27], "clouds": [0.66, 0.06],
    "lightning": { "min": 2, "max": 3, "flashMinMs": 150, "flashMaxMs": 300,
                   "gapMinMs": 300, "gapMaxMs": 600, "shakeMinMs": 200,
                   "shakeMaxMs": 400, "shakePx": 12, "darken": 0.55 },
    "whirlMs": 800, "fadeToCrossroadsMs": 700,
    "bats": { "image": "assets/images/wizard_road/bat_fly_side.webp", "count": 2, "height": 0.03,
              "flapHz": 6, "flapMin": 0.8, "centerDx": 0.02, "centerDy": -0.07,
              "radiusX": 0.07, "radiusY": 0.03, "radiusStep": 0.02 }
  },
  "hut": {
    "backdrop": "assets/images/yaga_road/yaga_hut_inside.webp",
    "openFadeMs": 700,
    "focusX": { "phonePortrait": 0.84, "tabletPortrait": 0.84, "landscape": 0.60, "phoneLandscape": 0.60 },
    "pan": { "enabled": true, "windowX": 0.60, "fireX": 0.84, "periodSec": 14 },
    "fire": [0.84, 0.77], "cauldron": [0.83, 0.62], "lantern": [0.93, 0.28],
    "fireParticles": 10, "steamParticles": 12, "lanternGlowSec": 2.5
  },
  "sounds": { "footsteps": 5.04, "candle_out": 1.23, "creak": 1.65, "wind_howl": 4.05,
              "apprentice_oh": 0.55, "apprentice_hm": 0.63, "creature_squeak": 0.55,
              "rope_climb": 0.84, "drop_ripple": 3.03, "laugh_witch_cackle": 3.53,
              "hut_stomp": 5.04, "spell_wrong": 0.73, "wrong_path_laugh": 2.64,
              "thunder": 2.64, "ghost_whoosh": 2.25, "laugh_ghost_echo": 5.62 },
  "texts": {
    "apprentice_dark": "Oh! Where did the light go? What's happening?",
    "creature_pull": "Pull me!",
    "apprentice_hut": "A hut on chicken legs… I know the words!",
    "spell": "Little hut, little hut, turn your back to the forest and your front to me!",
    "apprentice_inside": "So this is Baba Yaga's hut… It smells of herbs and smoke.",
    "apprentice_wizard": "Oops! This is the Wizard's castle… I was going to Baba Yaga!",
    "btn_go_on": "Go on to the Wizard",
    "btn_crossroads": "Back to the crossroads",
    "btn_back_yaga": "Back to Baba Yaga",
    "wizard_angry": "Who dares to come to my castle uninvited?!",
    "dragon_anger": "You hop from road to road like a grasshopper!",
    "keeper_anger": "You were going to Baba Yaga. Dawn is coming, and your book is still empty!"
  }
}
```

The `pullDistance` and `tapTolerance` fractions are of the screen height; the screen converts them to logical pixels with `value * size.height` using the same expression in code and in tests.

Parser rules (`YagaRoadConfig.fromJson`): every field above is required; fractions in 0..1; fps in 1..60 as an integer; durations > 0; three rope lengths pairwise different and `length - pullDistance >= minY`; `climbStartSpeed < climbSpeed`; `reducePerStep` in 0.05..0.10; hand print min 4..max 6, min <= max, left and right lists non-empty; lightning min 2..max 3; `fireParticles + steamParticles + 1 <= 30`; `shakePx <= 12`; ghost seconds in 2..4; fade durations in the ranges of the requirements (crossfade 300 ms, hut-open fade 500..1000, Wizard fade 300..800); `wrong.lines` has three non-empty entries (an empty list is allowed only as the "unreadable" fallback, see R8.7). On any failure it throws `YagaRoadConfigError(field, kind)` with `kind` = `missing` or `invalid`; `message` reads `field "x.y": missing` / `invalid`. `load()` reads the asset once, keeps the last good config in a static, and never overwrites it when parsing fails (R12.8). `toJson()` + `==` + `hashCode` give the round trip (R12.7).

`texts` use the exact author strings including punctuation and the `…` character. `YagaRoadTexts.resolve(key)` returns the config text, or the visible marker `TODO: text from author` when the key is missing. The line keys used for sounds (see below) are `road_apprentice_dark`, `road_apprentice_hut`, `road_apprentice_inside`, `road_apprentice_wizard`.

### Sound plan

`lineSounds` additions in `assets/data/dialogue.json` (same file and style as the existing ones):

```json
"road_apprentice_dark": "apprentice_oh",
"road_apprentice_hut": "apprentice_hm",
"road_apprentice_inside": "apprentice_oh",
"road_apprentice_wizard": "apprentice_hm"
```

The apprentice bubbles use the existing `player` speaker anchor and `speaker: 'player'` with `lineKey`, exactly like `player_where_first` at the crossroads, so `VoiceService` plays the one human sound once.

| Moment | Sounds, in order (one channel, nothing overlaps) |
|---|---|
| Walk | `footsteps` once at walk start, cut at `footstepsStopMs` (footfalls match the 3 steps) |
| Darkness | `candle_out` (at the same moment as the fade) -> black -> `creak` -> wait 1.65 s -> `wind_howl` -> after `windLeadMs` the apprentice bubble (its voice replaces the wind; the lead lets the wind be heard first) |
| Ghost | `ghost_whoosh` at start, wait 2.25 s, `laugh_ghost_echo` for the rest of the flight |
| Round | per creature: `creature_squeak` (0.55 s, shorter than `appearDelaySec` 0.8 s, so none cuts another); failed pull: `rope_climb`; timeout: `rope_climb`, then `wind_howl` |
| Right pull | `drop_ripple` (3.0 s) -> glade shown -> `laugh_witch_cackle` -> wait 3.53 s -> apprentice (`apprentice_hm`) -> spell prompt -> tap -> `hut_stomp` with the first frame |
| Wrong pull | `spell_wrong` at 0 ms, `wrong_path_laugh` right after it (0.73 s later) |
| Hut | tap door: `creak`; in the hut the apprentice line with `apprentice_oh` |
| Wizard | `apprentice_hm` line; on "Go on", the Wizard bubble starts typing and `VoiceService` plays `voice_wizard` once (`voices.wizard`); the strikes begin only after that bubble's `onDone`, so `thunder` never cuts the voice. Each strike `thunder` (cut by the next strike, which is fine since a strike starts a new thunder) |

`voice_wizard` is played by `VoiceService`, not by `RoadSfx`, so it needs no entry in `sounds` (that list only drives the waits of `RoadSfx.playAndWait`). The file exists: `assets/audio/voice_wizard.mp3`.

**Deviation to confirm:** R7.1 says `spell_wrong` and `wrong_path_laugh` both start within 200 ms. With one player they cannot play at the same time without overlapping, which the project rules forbid. The design plays `wrong_path_laugh` right after `spell_wrong` ends (0.73 s). The flash to black and the deduction still start within 200 ms.

## Data Models

### Screen flow details

**Walk.** Fade in `yaga_road_bg` (1000 ms), cover with `CoverImage`. The crop uses `alignment` from `road.focus[layout]` so the lower part with the road, path and big pumpkins fills the screen. Fog is `RoadFog`: 3 `CustomPaint` layers (soft radial gradients scrolled by a single `AnimationController`, no images), covering the upper `coverTop` (50%) of the screen at `startOpacity`, placed below the `TopBar` and inside `IgnorePointer`. On each step `foggedOpacity(start, reducePerStep, k)` is used for the target opacity, animated over `cameraMs`. After 3 steps it is `start * (1 - 3 * 0.10) >= 0.64 * start` at worst, so the fog is still visible. The camera is a `Transform` (uniform scale up to `1 + cameraZoom`, shift up by `cameraRise`) driven by the same controller; the picture is never stretched. Footprints use `GlowPrintsPainter` with `config.road.footprints` in order; a step beyond the available points adds nothing but the step still happens.

**Dark.** After step 3: `candle_out` and the fade to black (0.8 s). Then `creak`, `wind_howl`, apprentice bubble (`road_apprentice_dark`). After the bubble `onDone`, `HandPrintPlan` adds 4..6 prints one at a time (alternating left/right, own point each). Then `GhostCross` flies edge to edge in `ghost.seconds` (random side). Removed as soon as it leaves. During all this `preloadFrames(context, hutWaitFrames)` runs in the background. If it has not finished when the ghost is gone, a `CircularProgressIndicator` over black is shown until it has.

**Ropes.** `RopeStage` gets `config.ropes`, `round` data from `RopeRound`, a `Random`-free assignment: ropes are in the config order and the creatures are shuffled onto them by the screen with the same injected `Random` at the start of each round (so three different lengths are always used and the right creature is not tied to a rope). Each rope has a `RopeBody`. A `Ticker` calls `update(dt, climbSpeed(tSinceRelease))` for all bodies (one ticker, three objects; no per-frame allocations beyond painters). Creature k appears after `k * appearDelaySec`, lowers over `lowerSec`, plays `creature_squeak`, and shows a `BubbleEntry` with `creature_pull` and a runtime `SpeakerAnchor(onImage: false, x, y, side: 'above', color)` pointing at the creature's rest position. These bubbles use no `speaker`, so no voice plays (the squeak is played by `RoadSfx`).

Pointer handling uses a `Listener` on each hit box (rope x +- max(22 px, half the creature width), from the top edge to the creature's bottom; at least 44 px wide) and no gesture recogniser, so a press is always received and no gesture arena or slop can swallow it:

- `onPointerDown`: `round.grab(c)` if the creature has appeared; `body.grab()`.
- `onPointerMove`: `dy = event.position.dy - downY` (not accumulated); if `dy > 0`, `body.dragTo(dy / height)`; `round.drag(c, dy)`; when it returns `right` or `wrong`, the stage reacts and the timer stops.
- `onPointerUp/Cancel`: if `dy < tapTolerance * height` -> treat as a tap: `round.release(c)` without sound, the creature just resumes climbing; otherwise `round.release(c)` and `rope_climb` plays once, the creature scrambles back up over `scrambleSec`.

The candle: an `AnimationController(duration: timerSeconds)` and `CandleTimer(fraction: 1 - value, flicker: ..., size: candle.size)` placed under the top bar at the left. At completion -> `round.timeout()`, all creatures scramble (`rope_climb`), `wind_howl`, after `restartPauseSec` three fresh ropes. If the timer fires while a creature is held, `RopeRound.timeout()` clears `held`, and the rest of that pointer sequence is ignored because `held` is null.

The spider is `CodeSpider`: body ellipse + eight legs whose angles follow `sin(clock * 9 + i)`; the clock runs always, so legs move while climbing, hanging and dragged. Bat and ghost are `Image.asset(creature_*.webp)` hanging from the rope end by their top edge, scaled uniformly to `creatureHeight` of the screen height, with `errorBuilder` -> `PlaceholderWidget`.

**Right pull.** `DropRipples` (with the new `centre` = the pulled rope's x at the creature's y) opens the darkness ring by ring over `ringsSec`, revealing `HutGlade`. `drop_ripple` plays at the same moment; the first ring appears on the next frame (well inside 200 ms). The fog layer is removed from the tree at the end. `HutGlade` shows `CoverFrames(frames: hutWait, loop: true)`; `laugh_witch_cackle` plays, wait `seconds`, then the apprentice (`road_apprentice_hut`), then `SpellPrompt` (tappable, `ScaleTransition` pulse 1.0..1.04, no auto-close). `hut_turn` preload starts when the glade is shown.

First tap on `SpellPrompt`: `_turnStarted = true` (a bool guard; later taps return immediately). If `hutTurn` is not fully loaded, the loop and a small loading indicator stay until the preload future completes. Then the prompt hides, `hut_turn` is shown with a 300 ms `AnimatedOpacity` crossfade over the loop, and `hut_stomp` plays together with the first frame. `CoverFrames(loop: false)` stops on the last frame. The `Door` is an `InkResponse`-sized tap target (>= 44 px) at `glade.door` mapped with `CoverMapper`, with a radial glow whose opacity pulses with `pulseSec`. Tapping it plays `creak`, fades out over `openFadeMs` and calls `pushReplacementNamed(Routes.yagaHut)`.

On `dispose`: `evictFrames(hutWait + hutTurn)`, `RoadSfx.stopAll()`, `VoiceService.instance.stop`, and the temporary image cache size is restored. The frames are 1024x1024, so 80 decoded frames are far above the default 100 MiB image cache. The screen therefore raises `PaintingBinding.instance.imageCache.maximumSizeBytes` to `glade.imageCacheMiB` while it is open and restores the old value on dispose (setting it to 0 in the JSON turns this off). Risk: the old laptop may still run low on memory; the fallback is to lower `count`/`fps` in the JSON or ask the author for half-size frames.

**Wrong pull.** `RopeRound.drag` returns `wrong` and already deducted. The screen then: stops the candle, plays `spell_wrong` then `wrong_path_laugh`, runs `RoadFlash` to full black in `flashMs` (400 ms, < 500), and when finished (`afterFlashMs`) calls `chooseWrongOutcome()`.

- `crossroads`: `Navigator.pop(context, RoadExit.wrongBack)` (the route's fade is the visible fade, <= `fadeBackMs`).
- `wizardRoad`: `WizardView` fades in (`fadeMs`), the apprentice says `road_apprentice_wizard`, then after `onDone` the three buttons (`Text` from `tr_text.dart`, each a `BevelButton` with `minimumSize 44x44`, in a `Wrap` centred at the upper third so nothing sits at the bottom edge; on 360x640 they stack in a `Column`). A `_busy` flag ignores further taps on any button until the transition has finished.

**Wizard anger.** On `goOn`, `wizardChoose` starts the sequence (no deduction yet). The Wizard's bubble (`wizard_angry`, anchor at `wizardRoad.balcony` via `CoverMapper`, blue rim `0xFF5B8CFF`, `side: 'left'`, `speaker: 'wizard'`, so `VoiceService` plays `voice_wizard` once when the bubble starts typing; it obeys the sound toggle and, like every voice, cuts the previous one first, so voices never overlap) appears. The bubble is built from a runtime `SpeakerAnchor` (like the rope creatures), so no `intro_speakers.json` / `StoryData` entry is needed; the speaker id `wizard` only selects the voice and nothing else. After its `onDone`: `LightningPlan.make` gives 2..3 strikes. For each strike: darken the picture (`darken`), draw a `LightningPainter` bolt (recursive branching, seeded, from `wizardRoad.clouds`, bright white-blue, pure `Canvas.drawPath`, no shader), `thunder`, and a shake `Transform.translate` with a decaying offset of at most `shakePx` that returns to `Offset.zero` at the end. After the last strike, `whirlMs` of a spinning gradient plus white flash that scales the apprentice emblem away, then `wizardAngerDone()` when the whirl starts (the one deduction, `PointsRise` shows `-1`; at 0 points `deduct` returns 0 and nothing shows), then `pop(context, RoadExit.wizardAnger)` after `fadeToCrossroadsMs`. (The method list above says so; `wizardChoose` itself does not deduct.)

### Crossroads return

`_openRoute` becomes:

```dart
final exit = await Navigator.pushNamed<RoadExit>(context, route, arguments: args);
...rebuild PathChoice as today...
if (exit != null) await _runReturn(exit); else _unlock();
```

`_runReturn(exit)`:

1. `_paths = PathChoice()..unlock()..holdForHelpers()` so ambient life is on (`phase != locked`) and no sign reacts while talking.
2. `wrongBack`: `config = YagaRoadConfig.lastGood`; if it has lines, `helper = pickOne(random, ['dragon_road','keeper_road'])`, `line = pickOne(random, lines)`; `await _sayText(helper, line, lineKey: null)`. Without a config or lines, skip the bubble (R8.7).
   `wizardAnger`: `await _sayText('dragon_road', texts['dragon_anger'])` then `await _sayText('keeper_road', texts['keeper_anger'])`.
3. `_paths.openShortcut(yagaOnly: exit == wizardAnger)`, `_glowId = 'glow_yaga'`, `_glow.forward()` and not reversed, so the glow stays until the tap or until the crossroads is left.
4. Tap on the Baba Yaga sign -> `PathChoice.tap` returns `openedShortcut` -> `_openRoute` is called again with `arguments: YagaRoadArgs(startAtRopes: true)` and no light path or clip. With `yagaOnly`, taps on the Wizard sign and the centre pumpkin return `ignored`.

Existing behaviour: during `helping` all signs ignore taps (stronger than R8.4, which only names the Baba Yaga sign; the Wizard sign being dead for the few seconds of a bubble seems right, but tell me if you want it live). The speakers `dragon_road` and `keeper_road` already carry their voices, colours and faces.

`PathChoice` additions:

```dart
enum PathPhase { locked, waiting, lifting, clip, leaving, done, helping }
enum PathTapResult { ignored, startedLightPath, openedCentre, openedShortcut }

void holdForHelpers();               // locked/waiting -> helping
void openShortcut({bool yagaOnly}); // helping -> waiting, remembers yagaOnly
// tap(): in helping -> ignored. In waiting with shortcut open:
//   yaga -> leaving, routesStarted++, openedShortcut
//   wizard/centre -> ignored if yagaOnly, else the old behaviour
```

### Hut interior

`YagaHutScreen`: `Image.asset(hut.backdrop, fit: BoxFit.cover, alignment: Alignment(2 * focusX - 1, 0))` with `FadeTransition` from the route. Code-drawn layers positioned with a `CoverMapper`-style mapping for a non-square image (`cover scale = max(w/1536, h/719)`, offset from the alignment), anchors from `hut`: flicker fire under the cauldron (`fireParticles` flames, small `Path` ovals with sine height, plus a warm radial glow on the floor, reusing `flame.dart`'s style), green steam (`steamParticles` rising and fading in a loop), lantern glow (`lanternGlowSec` pulse). Total animated items <= 30, a single `AnimationController`. `Top bar` with the Book button; the apprentice bubble `road_apprentice_inside` with `apprentice_oh` plays once. No other UI, no auto navigation, no placeholder boxes (the image has an `errorBuilder` that shows a dark `ColoredBox` only, never a yellow square).

**Conflict with R6.2 to confirm:** the picture is 1536x719 (2.1:1). On a screen narrower than 1.0 a `cover` crop shows only 22% to 35% of its width, which cannot hold both the window (x 0.55-0.65) and the whole fireplace (x 0.68-1.0). The design keeps `cover` (no bars, no stretching) and uses a slow pan between `windowX` and `fireX` on portrait layouts (`pan.enabled`), so each of the two is fully visible in turn; landscape shows both. If the author prefers a still picture, set `pan.enabled` to false and `focusX` picks the fireplace. Alternative (needs the author's approval, because it adds bars): a dark gradient extension above and below the picture.

### Layout and anchors

`sceneLayoutFor(w/h)` picks the layout (`phonePortrait`, ..., `phoneLandscape`) for the per-layout `focus` and `hut.focusX`. Road items that are not on the backdrop (ropes, candle, buttons) are placed by screen fractions and sizes in dp so they stay >= 44 px; ropes are spread by `x` fractions of the screen width, so on a 360 px phone the three hit boxes (>= 44 px) do not overlap (x 0.25/0.5/0.75 = 90 px apart).

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

Reflection: criteria on the same pure class were merged (one invariant property per class), the two "exactly one right creature" and "points never negative" criteria are each stated once, and the wizard-button criteria are folded into the points and phase properties.

### Property 1: Exactly one right creature per running round

*For any* seed and *for any* sequence of `grab`, `drag`, `release`, `timeout` and `startRound` events, whenever the phase is `running`, `rightCreature` is non-null and is exactly one of the three `Creature` values.

**Validates: Requirements 4.2, 12.1**

### Property 2: Every creature gets chosen

*For any* fixed seed, 300 consecutive `startRound()` calls choose each of the three creatures at least once, and over 3,000 rounds each creature is chosen between 28% and 39% of the time.

**Validates: Requirements 4.2, 12.2, 12.6, 13.6**

### Property 3: Points never negative and deductions exact

*For any* starting score >= 0 and *for any* sequence of up to 1,000 events (pull, release, timeout, wrong outcome, wizard choice), the score is >= 0 after every event, and the final score equals `max(0, start - D)` where `D` is the number of wrong pulls plus the number of completed Wizard angers. Timeouts, releases, `crossroads` and `backToYaga` never change the score.

**Validates: Requirements 7.2, 7.3, 9.5, 9.6, 10.5, 12.3**

### Property 4: The glade opens at most once and only after a right pull

*For any* seed and *for any* sequence of up to 1,000 events, `gladeSignals` is 0 or 1; it is 1 if and only if some completed pull was on the right creature while the round was running; and once it is 1, no later event changes the phase from `glade` or the signal count.

**Validates: Requirements 5.12, 5.13, 12.4, 12.5, 13.5**

### Property 5: A pull completes if and only if the drag reaches the pull distance

*For any* creature, *for any* round, and *for any* drag distance `d`: if the creature is held and `d >= pullDistance` the pull completes (`right` or `wrong`), and if `d < pullDistance` (including tap-sized values below `tapTolerance`) the result is `none` and the phase, held creature, score, right creature and glade count are unchanged.

**Validates: Requirements 4.6, 4.7, 4.8, 4.9**

### Property 6: One wrong pull causes one deduction and one outcome

*For any* wrong pull followed by *any* number of further `drag`, `grab` or `timeout` events before `chooseWrongOutcome`, exactly `min(1, score)` points are taken, `wrongPulls` is 1, and `chooseWrongOutcome` returns one of `crossroads` or `wizardRoad` exactly once; over 400 seeded draws both outcomes occur and each is between 40% and 60%.

**Validates: Requirements 7.1, 7.4, 7.5**

### Property 7: Timeout restarts the round and never costs points

*For any* running round, held creature or none, `timeout()` leaves `held == null`, keeps the score, keeps `phase == running`, increments `round`, and gives a (new) right creature.

**Validates: Requirements 4.10, 4.12**

### Property 22: The rope hint appears only after enough wrong pulls and marks the right creature
*For any* thresholds `1 <= softAfter <= strongAfter` and any sequence of wrong and right pulls, `ropeHintLevel` is `none` below `softAfter` wrong pulls in a row, `soft` from `softAfter` and `strong` from `strongAfter`; `hintedRope` returns the index of the rope that holds the Right_Creature (and null for `none`); a right pull (or `reset`) sets the count back to 0.
**Validates: Requirements 4.13, 4.14, 4.15**

### Property 8: Rope bodies stay on their rope and climb with a smooth ramp

*For any* valid rope (`length`, `pullDistance`, `minY`), *for any* sequence of `update`, `grab`, `dragTo`, `release` calls with arbitrary non-negative `dt`, the position stays within `[minY, length]`; `climbSpeed(t)` is non-decreasing in `t`, equals `start` at 0 (with `start < full`), equals `full` for all `t >= ramp` and never exceeds `full`; a held body does not change by `update`.

**Validates: Requirements 4.5, 4.6**

### Property 9: Rope assignment uses three different lengths and three different creatures

*For any* valid config and *for any* seed, the per-round assignment of creatures to ropes is a permutation of the three creatures, and the three rope lengths are pairwise different.

**Validates: Requirements 4.1**

### Property 10: Config round trip

*For any* valid `YagaRoadConfig` (generated from random in-range values), `YagaRoadConfig.fromJson(jsonDecode(jsonEncode(config.toJson()))) == config`.

**Validates: Requirements 1.2, 12.7**

### Property 11: Invalid config names the field and the kind

*For any* valid config JSON from which one required field is removed, or in which one field is replaced by an out-of-range or wrong-typed value, `fromJson` throws a `YagaRoadConfigError` whose `field` is exactly that field's path and whose `kind` is `missing` for removal and `invalid` for a bad value; the last good config held by `load()` is the same object before and after.

**Validates: Requirements 1.7, 12.8**

### Property 12: Text fidelity

*For any* subset of keys removed from the texts map, `YagaRoadTexts.resolve(key)` returns exactly the author's string for every key still present and the marker `TODO: text from author` for every missing key, and never any other string.

**Validates: Requirements 1.6, 11.8, 11.9**

### Property 13: The walk always has three steps and footprints follow the available points

*For any* number `n` of footprint points from 0 to 10, `WalkPlan(3, n)` has exactly 3 steps, shows `min(3, n)` footprints, and step `k` uses point `k` when `k < n` and none otherwise.

**Validates: Requirements 2.5, 2.6, 2.9**

### Property 14: Fog thins but stays visible

*For any* start opacity in (0, 1] and *for any* `reducePerStep` in [0.05, 0.10], `foggedOpacity(start, r, k)` is strictly decreasing for `k = 0..3`, each step lowers it by `r * start`, and after 3 steps it is still greater than 0.

**Validates: Requirements 2.7**

### Property 15: Hand print plan

*For any* seed and valid config, `HandPrintPlan.make` produces 4 to 6 events, consecutive events are 300 to 600 ms apart, sides strictly alternate, and every event uses a point of its own side's list (no point reused while unused points remain on that side).

**Validates: Requirements 3.4**

### Property 16: Lightning plan

*For any* seed and valid config, `LightningPlan.make` produces 2 or 3 strikes, each flash lasts 150 to 300 ms, the gap between strikes is 300 to 600 ms, each shake lasts 200 to 400 ms with amplitude at most 12 px and zero offset at its end, and `thunderCount` equals the number of strikes.

**Validates: Requirements 10.2, 10.3**

### Property 17: Sound gating

*For any* sequence of `play(name)` and sound-toggle events against a fake backend, no backend `play` happens while the toggle is off, every toggle from on to off triggers `stop` once, and a `play` while on reaches the backend with the path `assets/audio/<name>.mp3`.

**Validates: Requirements 2.11, 11.3, 11.4**

### Property 18: Helper and line are drawn from the allowed sets

*For any* seed, `pickOne` over the helpers returns only `dragon_road` or `keeper_road`, and over the lines returns only one of the three configured lines; over 600 seeded draws each of the two helpers and each of the three lines appears at least once.

**Validates: Requirements 8.2, 8.3**

### Property 19: Shortcut gating at the crossroads

*For any* sequence of taps on `path_yaga`, `path_wizard` and `path_wrong` while the phase is `helping`, no route is started and `routesStarted == 0`. After `openShortcut`, a tap on `path_yaga` returns `openedShortcut` and starts exactly one route, further taps are `ignored`; with `yagaOnly`, taps on `path_wizard` and `path_wrong` never start a route.

**Validates: Requirements 8.4, 8.5, 8.6, 10.8, 10.9**

### Property 20: The spell tap starts the turn once

*For any* number `m >= 1` of taps on the spell prompt, in any interleaving with the `hut_turn` preload completing, the `hut_turn` clip and `hut_stomp` start exactly once, never before the preload completes, and are not restarted by later taps.

**Validates: Requirements 5.6, 5.7, 5.8**

### Property 21: Wizard buttons act once

*For any* sequence of taps on the three Wizard buttons, only the first tap has an effect: `goOn` leads to one anger sequence and one deduction at its end, `crossroads` and `backToYaga` never change the score.

**Validates: Requirements 9.5, 9.6, 9.7, 9.8**

## Error Handling

| Failure | Behaviour |
|---|---|
| `yaga_road.json` missing, not JSON, or a required field missing/invalid | `YagaRoadScreen` shows a short loading state, then within 2 s calls `Navigator.pop` (back to the crossroads). Nothing half-built is shown. The saved score and journal are not touched. The error is logged with `debugPrint` including the field name. |
| `lastGood` config is empty when the crossroads wants the helper line | The helper bubble is skipped and the sign glows at once (R8.7). |
| Backdrop, creature, `hut_*`, `wizard_road_bg`, `yaga_hut_inside` fails to load | `Image.asset(errorBuilder:)` shows `PlaceholderWidget(label: file name)` at the item's configured position and size; the game goes on. `hut_wait` frames use `decodableFrames` (a failing frame is skipped); with zero decodable frames the glade shows the placeholder and the spell still works (the turn clip becomes the placeholder holding the door anchor). |
| `hut_turn` not loaded at the first spell tap | Loop and loading indicator stay; the turn starts when loading finishes. The preload future is awaited with the same guard, so a second tap does nothing. |
| A sound fails | `AudioService` already catches and logs; the story waits the configured seconds and goes on. |
| Sound off | `RoadSfx.play` is a no-op; `VoiceService.speak` is already a no-op; stage timers keep the same order and pacing. |
| Text missing | The visible `TODO: text from author` marker is shown, never invented text. |
| Screen left in the middle (back button) | `dispose` cancels timers and tickers, completes pending bubble futures, calls `RoadSfx.stopAll()`, evicts the glade frames, restores the image cache size. Every async continuation checks `mounted`. |
| Fewer than 3 footprint points | `WalkPlan` still gives 3 steps; only the available prints show. |
| No translation (offline) | The existing `Text`/`BubbleStage` path stays English. |
| `deduct` at 0 points | Returns 0, no animation, no negative number. |

## Testing Strategy

**Why property tests apply:** the round rules, rope physics, plans, config parser, text resolver, sound gating and `PathChoice` are pure Dart with large input spaces. Screens, painters and fades are UI and get example widget tests, not property tests.

**Library:** no new package. The properties use the project's own `propTest` / `Gen` helpers in `test/helpers/prop_test.dart` (seeded `Random`; a failure message prints the iteration and the seed, which meets R13.8). Each property is **one** `propTest` with `iterations: 100` or more (Properties 2 and 6 use their stated counts; Properties 3 and 4 use sequences of up to 1,000 events, 100 iterations; R13.5 asks for sequences of 1..50 events and uses a second smaller test of 100 iterations). Each test has a comment `// Feature: yaga-road, Property N: <text>`.

| File | Covers |
|---|---|
| `test/game/rope_round_prop_test.dart` | P1-P7 |
| `test/game/rope_body_prop_test.dart` | P8, P9 |
| `test/data/yaga_road_config_prop_test.dart` | P10, P11, P12 |
| `test/game/road_plans_prop_test.dart` | P13-P16, P18 |
| `test/game/road_sfx_prop_test.dart` | P17 |
| `test/game/path_choice_shortcut_prop_test.dart` | P19 (existing `path_choice_prop_test.dart` stays) |
| `test/widgets/spell_prompt_prop_test.dart` | P20, P21 (state-machine level, using the pure guard objects of `HutGlade` and `WizardView`) |

**Widget tests (examples),** following the style of `test/widgets/path_choice_test.dart` (own `MaterialApp` with `onGenerateRoute`, silent `VoiceBackend`, fake `RoadSfx`, injected `Random`, injected `YagaRoadConfig`, `frameProbe`):

1. `test/widgets/yaga_road_ropes_test.dart` (R13.1, 13.2): start at ropes with a fixed seed; drag the right creature by `config.pullDistance * height` -> glade opens; by that minus 1 px -> stays closed; tap each creature (press/release < 200 ms, no movement) -> score, round and screen unchanged; wrong pull -> score -1 (and not below 0 when started at 0), no glade, next screen is the crossroads or the Wizard view.
2. `test/widgets/yaga_road_wizard_test.dart` (R13.3): start in the Wizard view; "Go on to the Wizard" -> score -1 and the crossroads shows both helper lines; "Back to the crossroads" -> crossroads, score unchanged; "Back to Baba Yaga" -> ropes, score unchanged. Also checks each button is >= 44x44 at 1280x800 and 360x640. With the fake `VoiceBackend`: the Wizard bubble calls `speak('wizard')` once and the backend plays `assets/audio/voice_wizard.mp3` once; with sound off nothing plays; the `thunder` of the first strike starts only after the voice call (no overlap). A small data test checks that `voices.wizard.start` is `voice_wizard` and that the file exists in the asset bundle.
3. `test/widgets/yaga_hut_test.dart` (R13.4): tap the door -> `YagaHutScreen`, `Image` with asset `yaga_hut_inside.webp`, no `PlaceholderWidget`, no "coming soon", no auto navigation after the bubble.
4. `test/widgets/yaga_road_walk_test.dart`: 3 steps, 3 footprints, fog still present after step 3, fog ignores taps, Top bar above the fog, no controls at the bottom.
5. `test/widgets/yaga_road_return_test.dart`: crossroads after `RoadExit.wrongBack`: one helper bubble with one allowed line, Baba Yaga sign glows only after the bubble, tap opens `Routes.yaga` with `startAtRopes`; after `wizardAnger` the Wizard sign does nothing.
6. `test/widgets/yaga_no_placeholder_test.dart`: no source file under `lib/` and `test/` contains `YagaPlaceholderScreen` (reads files with `dart:io`), `pubspec.yaml` lists `assets/images/yaga_road/`, no Cyrillic in `lib/`, `assets/data/`, `devpost/`.
7. Debug jump: `debug_jump_yaga_road` exists in debug (tests run in debug) and opens the ropes stage.

**Smoke:** `flutter analyze` (0 errors) and `flutter test` (0 failing). Layout checks at 1280x800 and 360x640 are done with `tester.binding.setSurfaceSize`. No commit, no push, no new package, no Dart feature newer than 3.1 (records and pattern matching are 3.0 and already used in `GhostFlight.pose`).

**Not verifiable by tests, for the author's eyes:** the look of fog, the hand print glow, the lightning, hut animations, and the feel of the drag on a real phone.

## Open decisions for the author

1. **R7.1 sound timing:** `wrong_path_laugh` plays right after `spell_wrong` (0.73 s later), because the single audio channel forbids overlap.
2. **R6.2 hut crop:** with a 1536x719 picture, a cover crop on portrait cannot show the window and the fireplace together; the design pans between them. Keep the pan, or allow dark bars?
3. **Wizard voice: RESOLVED.** The author added `assets/audio/voice_wizard.mp3`. The Wizard bubble uses speaker `wizard`; `voices.wizard = { "start": "voice_wizard" }` in `dialogue.json`.
4. **Signs while a helper talks:** all three signs ignore taps (R8.4 names only the Baba Yaga sign).
5. **Memory on the old laptop:** 80 glade frames at 1024x1024 are heavy; the design raises the image cache to 256 MiB while the screen is open. Half-size frames would be safer.
6. **Intro footprint code:** moving `_drawBoot` into `glow_prints.dart` touches the intro file by a few lines; say so if you want a copy instead.
