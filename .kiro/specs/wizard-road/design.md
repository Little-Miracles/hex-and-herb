# Design Document: wizard-road
## Change of 12 November (evening): fixed gates
- `RoundLogic` has no `Random` and no `forcedOutcome`. It takes `gateMap` (`Map<Gate, GateDestination>`, default `kDefaultGateMap`), `hintAfterMisses` and the `YagaTrip`. `rightGate` is the gate mapped to `wizard`; a hold on another gate sets `outcome` (`GateOutcome.yaga` the first time the Moon Gate is held on the trip, else `crossroads`), takes 1 point and adds a miss to the trip. `chooseOutcome` and `outcomeDraws` are gone.
- `YagaTrip` also counts `misses`; `reset()` clears the hut flag and the misses.
- `wizard_road.json`: `gates` (three `EnumRule`s plus a cross check with `isValidGateMap`), `starSpace.hintAfterMisses`, texts `gates_clue`, `exit_question`, `exit_yes`, `exit_stay`. `WizardRoadConfig.gateMap` reads it.
- `StarLayout.compute` takes `clueHeight` and returns `clue`; the gates move down a little to make room. `GateStage` draws the clue (`GateStage.clueKey`) and passes `hinted` to the Star `GateWindow`, which paints the breathing rim.
- `ExitQuestion` and `ExitDoorButton` (`lib/widgets/exit_question.dart`) are shared with the hut. `TopBar` has an optional `exitButton` left of the score counter.
- Tests: `round_logic_prop_test.dart` (P1 the fixed mapping for any order of holds, P2 the Star gate is the same in every Round), `yaga_trip_prop_test.dart`, `wizard_road_gates_test.dart` (clue, mapping, hint and kept misses), `wizard_road_outcomes_test.dart` (Moon to the hut, Comet to the crossroads), `hut_exit_flow_test.dart` (laboratory door).

## Change of 12 November: the new order of the road

Supersedes the stage machine, the tower stage, the footprints and camera slide and the right gate wherever they differ.

**Stages** (`WizardStage` in `lib/game/wizard_road_order.dart`, re-exported by the screen): `veil, footprints, starSpace, castle, door, lab` for the normal visit; `wrongRun, yagaOutcome, leaving` are side branches. `kWizardStageOrder` lists the normal visit; `nextWizardStage`, `castleVisibleIn` and `doorTappable(stage, wordsRight)` are pure.

**Veil.** `CastleVeil` / `CastleVeilPainter` (`lib/widgets/castle_veil.dart`): an ellipse (`tower.veil`: anchor, width, height as fractions of the picture side, `swirlSec`, `sparkles`). An opaque body up to 86% of the radius, eight orbiting cloud blobs and spiral arms of twinkling stars; no blur. `pull` (0..1) swells it up to 5 times, `blow` (0..1) spreads it out and fades it. A test paints it and checks that every point of the castle has alpha 255 on a laptop and on both phone shapes.

**Flow in `WizardRoadScreen`.** `_runVeil` (picture and veil fade in) → `_runFootprints` (points are picture fractions mapped with `CoverMapper`) → `_pullIntoStarSpace` (`tower.pullMs`; the road fades out under the swelling veil, the star space fades in) → gates → `_onRightGate` (existing glow; then `tower.revealMs`: road and veil come in under the light, the light fades by `_reveal`, the veil blows away, the star space goes) → `_runCastle` (Wizard's bubble with `faceW` / `faceH` from `tower.face`, then `TowerSpellChoice` cards) → `_runRightWords` (`WindowFlash`, puff of `GlowMist`, stage `door`) → `BlinkingDoor` (`tower.door`: x, y, size, pulseSec) → `_onDoorTap` (the gate colour swells again, lab preload, `pushReplacementNamed`).

**Shared door code.** `DoorGlow` and `BlinkingDoor` live in `lib/widgets/blinking_door.dart`; `HutGlade` uses `DoorGlow` so the two doors cannot drift apart.

**Config.** `tower.mist` is replaced by `tower.veil`; new: `tower.face`, `tower.door`, `tower.pullMs`, `tower.revealMs` (replaces `cameraSlideMs`). Footprint points are now picture fractions along the road. The greeting text reads "Read the spell".

**Open point.** The Wizard is part of the backdrop picture, so "he hides" is a puff of mist over the balcony. A second backdrop without him would be cleaner.


## Overview

After the player taps "To the Wizard" and the `path_wizard` clip ends, `Routes.wizard` opens a new `WizardRoadScreen` (replacing `WizardPlaceholderScreen`). One screen runs a small stage machine. It copies the shape of `YagaRoadScreen`: a config object loaded once, a chain of `await`s guarded by `mounted`, one `Stack` with the Top_Bar last.

```
tower (fade-in, Wizard bubble, 4 spell cards)
  |-- wrong card -> wobble 600 ms, pick again (no points)
  '-- right card -> window flash -> Tower_Mist -> Apprentice bubble
        -> glowing footprints to the left -> camera slide
        -> starSpace (3 gate windows, candle 10 s, hold to 100%)
             |-- timeout        -> gates flicker out, new Round (new Right_Window)
             |-- early release  -> "Hold until 100%!" bubble, Round goes on
             |-- right gate 100% -> gate light swells in its colour -> pushReplacement WizardLabScreen
             '-- wrong gate 100% -> crack, dark, black flash, -1 point (once)
                    |-- 50% (always, once the Trip has been at Baba Yaga's): pop(WizardExit.wrongGate)  -> crossroads, helper line, Wizard sign glows
                    '-- 50% (only if the Trip has not been at Baba Yaga's yet): yagaOutcome (hut, Baba Yaga slides in, line, swing, BAM, Yaga_Kick)
                              -> pop(WizardExit.yagaKick) -> crossroads, helper line, Wizard sign glows
```

`WizardLabScreen` is a second screen (one screen per file): the laboratory picture with drag-to-look-around, the Wizard stepping out of a glowing mist, two speech bubbles and the decorative Lab_Life.

All positions, timings, counts, sizes, colours, names of pictures and sounds, and every player-facing text live in `assets/data/scenes/wizard_road.json`. The UI-free rules live in `lib/game/` (`RoundLogic` and a few small plan classes), so they can be property-tested. The Yaga road stays as it is; the changes to existing files are small and listed in "Changes to existing code".

### What I read before designing (real names and APIs)

| Existing piece | Fact used by this design |
|---|---|
| `main.dart` | `Routes.wizard` is a `routes:` entry that builds `WizardPlaceholderScreen`. `Routes.yaga` and `Routes.yagaHut` are built in `onGenerateRoute` with `FadeRoute` (500 ms fade) and `YagaRoadArgs`. A `routes:` entry wins over `onGenerateRoute`, so the wizard entry must be removed from `routes:`. |
| `YagaRoadScreen` | Stage enum, `_wait(ms)` / `_after(ms, fn)` timers kept in a `Set<Timer>` and cancelled in `dispose`, `_go = mounted && _alive`, `_say(textKey, lineKey, {speaker, anchor})` (a `_BubbleReq` list rendered by one `BubbleStage`), `RoadFlash` overlays, `TopBar(bookButton: BookButton())` last, test hooks `@visibleForTesting config/random/sfx/ledger/frameProbe`, and a loading state then `Navigator.pop` when the config fails. |
| `YagaRoadConfig` | Private reader `_R` that **throws on the first** problem, `Pt` (public, fraction pair), `lastGood` static, `load()`. Its text resolver is `YagaRoadTexts.resolve(key, config:)` with the marker `TODO: text from author`. |
| `RopeStage` | Hint text + `CandleTimer` block at `top: height * hintTop (0.78)`, centred, hint style = `bubbleTextStyle()` at 14 to 17 px with a teal glow, max width 80%. Pointer handling with `Listener` (no gesture arena). `hitRects` passed to `BubbleStage(avoid:)`. Candle size from `ImageAnchors.wick('candle')` aspect and `heightPx`. |
| `CandleTimer(fraction, flicker, lit, size)` | Stateless; the caller owns the clock. |
| `SpellPrompt`, `SpellCards`, `SpellChoice` | `SpellPrompt` is the frosted-glass card (rim colour, `pulse`, `glow`, tap area >= 44). `SpellChoice` has four fixed Yaga ids, fades wrong cards and **takes a point** for a wrong card. The tower needs wobble and no points, so it gets its own small choice class and card list, and reuses only `SpellPrompt`. |
| `WizardView` | Backdrop `wizard_road_bg.webp` (1024x1024, cover, centre), anchors via `CoverMapper(size).toScreen`, balcony life in the private `_BalconyLifePainter(t, balcony, unit)`. The tower needs exactly that life, with no lightning. |
| `glow_prints.dart` | Public `paintGlowBoot`, `GlowPrint(at: screen fraction, heightFraction, rotation)`, `GlowPrintsPainter(prints:)`. The Yaga walk draws prints in order by `setState`. |
| `RoadFlash(opacity, duration, color)` | Full-screen black fade overlay (the wrong-gate flash); ignores taps. |
| `GateLightSwell(progress, origin, color, peak, softEdge, sparkles)` | The light of the chosen gate swells from the gate and fills the screen in the gate's colour (opacity never above 0.7, never white or grey). `GateLightPainter.strengthAt` is the pure strength curve. |
| `BalconyBats(cfg, t, balcony, unit)` | Replaces the code-drawn `BalconyLifePainter`: small `bat_fly_side.webp` bats circling near the top of the tower, mirrored by direction, wings flapping; `balconyBatPose` is the pure pose. Config: `BalconyBatsCfg` (`tower.bats`). |
| `RoadSfx(audio, seconds, play, stop, stopVoice)` | `play(name)` gated on the toggle, `stopAll()`, auto-stop when the toggle goes off. One shared `AudioPlayer` underneath: a new sound cuts the old one, two sounds never overlap. |
| `VoiceService` / `dialogue.json` | `voices` already has `wizard` (`voice_wizard`) and `yaga` (`laugh_witch_cackle`). `lineSounds` maps a line key to one human sound. The apprentice (`player`) has no voice entry. |
| `BubbleStage` / `BubbleEntry` / `SpeakerAnchor` | `BubbleEntry(id, text, anchor, onDone, speaker, lineKey)`, runtime `SpeakerAnchor(onImage: false, x, y, side, color)` in screen fractions, `avoid:` rect callback. Text goes through the translator; pages last at least 5 s. |
| `PathChoice` | `holdForHelpers()` and `openShortcut({yagaOnly})`; in shortcut mode only the Baba Yaga sign opens the route (`openedShortcut`). |
| `CrossroadsScreen` | `_openRoute` awaits the pushed route and treats a `RoadExit` result as "sent back"; `_runReturn(exit)` shows helper bubbles through `_sayText`, then `openShortcut`, then `_glowId = 'glow_yaga'`. `pathglow` already has an item `glow_wizard`. |
| `YagaHutScreen` | Wide picture (1536x719) with `BoxFit.cover` and an `Alignment(2 * pos - 1, 0)` for the view, `ValueNotifier<double> _pos`, horizontal drag, a 4000 ms glide from 0 to 0.5 (speed 0.125 per second), a hint text that fades after `hintMs`. |
| `hut_inside_effects.dart` | Public `coverPoint(screen, imageAspect, alignment, Pt)` maps a point of a wide picture to the screen. |
| `JournalState.deduct(n)` | Never below 0, returns the points really taken, shows the `-N` award only when > 0. Implements `PointsLedger` (declared in `rope_round.dart`). |
| `ghost_fly` frames, bat pictures | `kGhostFrames` (30 frames) and, in `assets/images/wizard_road/`, `bat_hang.webp` (91x160, upside down), `bat_fly.webp` (208x140, front) and `bat_fly_side.webp` (161x140, faces left). |
| `TitleScreen` | Two debug icons (`debug_jump_rules`, `debug_jump_yaga_road`) inside `if (kDebugMode)`. |
| Tests | `propTest(name, body, iterations, seed)` and `Gen` in `test/helpers/prop_test.dart` (the failure message prints the iteration and the seed). `MemoryLedger`, `road_rig.dart`. No PBT package is added. |

Asset facts (measured): `wizard_road_bg.webp` 1024x1024 (in `assets/images/yaga_road/`), `wizard_greet.webp` 330x720, `yaga_angry.webp` 388x720 (no longer used by the kick), `yaga_swing_01` to `_37` 553x600 (cut-out, 12 fps), `jack_01` to `_70` 250x200 (cut-out, 12 fps), `pumpkin_hop.webp` (spare, unused), `bam.mp3` 0.9 s, `wizard_lab_inside.webp` **1694x719 (wide)**, `yaga_hut_inside.webp` 1536x719 (wide). The folder `assets/images/wizard_road/` exists but is **not yet listed in `pubspec.yaml`**. Sounds that exist in `assets/audio/` (seconds): `veil_shimmer` 2.64, `academy_chimes` **34.04**, `voice_wizard` 1.04, `creak` 1.65, `laugh_witch_cackle` 3.53, `spell_wrong` 0.73, `wind_howl` 4.05, `footsteps` 5.04, `apprentice_oh` 0.55, `hut_stomp` 5.04. No picture is missing: the star space and both mists are code-drawn, so there is nothing for the author to supply and no placeholder to list.

## Architecture

```mermaid
flowchart TD
  CR[CrossroadsScreen] -- pushNamed Routes.wizard --> WR[WizardRoadScreen]
  WR -- config --> CFG[WizardRoadConfig data/wizard_road_config.dart]
  WR -- rules --> RL[RoundLogic game/round_logic.dart]
  WR -- cards --> TC[TowerSpellChoice game/tower_spell_choice.dart]
  WR -- layout --> SL[StarLayout game/star_layout.dart]
  WR -- kick --> KP[KickTimeline game/kick_plan.dart]
  WR -- sounds --> SFX[RoadSfx existing]
  WR -- bubbles --> BS[BubbleStage + VoiceService existing]
  RL --> LED[PointsLedger = JournalState]
  WR -- pushReplacementNamed Routes.wizardLab --> WL[WizardLabScreen]
  WL -- plans --> LP[LabLifePlan / LabIntroTimeline / LabPan game/lab_plans.dart]
  WR -- pop WizardExit --> CR
  CR -- pushNamed Routes.wizard args startAtStarSpace --> WR
```

### Navigation and results

- `Routes.wizard` stays; a new `Routes.wizardLab = '/wizard-lab'` is added.
- Both are built in `onGenerateRoute` with the existing `FadeRoute`. The `Routes.wizard` entry is **removed from `routes:`** (otherwise it would shadow `onGenerateRoute`).
- `WizardRoadArgs { bool startAtStarSpace }` travels in `RouteSettings.arguments`. No args = start at the tower.
- Leaving back to the crossroads is `Navigator.pop(context, WizardExit.wrongGate | WizardExit.yagaKick)` (a plain enum declared in `wizard_road_screen.dart`, next to `RoadExit` in the Yaga file). `CrossroadsScreen._openRoute` already awaits the pushed route; it gets a second branch for `WizardExit`.
- The right gate uses `pushReplacementNamed(Routes.wizardLab)`, like the Yaga door. Back from the lab goes to the crossroads, as the old placeholder did.

### Stage machine

`enum WizardStage { tower, footprints, starSpace, opening, wrongRun, yagaOutcome, leaving }` lives in the screen state. `startAtStarSpace` (debug jump and the glowing Wizard sign) begins at `starSpace` and skips the clip, the tower and the footprints. The stack for every stage (bottom to top):

1. black `ColoredBox`
2. tower layer (backdrop, balcony life, mist, window flash, spell cards) or star-space layer (sky, gates, hint, candle), or the Yaga-outcome layer
3. `BubbleStage` (with `avoid:` = gate hit rects, hint block, candle)
4. `GateLightSwell` (right gate, the gate's colour) and `RoadFlash` (black wrong flash), all in `IgnorePointer`
5. loading state when the config is not ready
6. `TopBar(bookButton: BookButton())` (always last)

During the camera slide both the tower layer and the star-space layer exist at once (see "Camera slide").

## Components and Interfaces

### New files

| File | Purpose |
|---|---|
| `assets/data/scenes/wizard_road.json` | All positions, timings, counts, sizes, colours, file names, texts, helper lines |
| `lib/data/wizard_road_config.dart` | `WizardRoadConfig` (immutable) + collecting parser `parse`/`fromJson`, printer `toJson`/`toJsonString`, `==`, `lastGood`, `load()`; `ConfigIssue(field, kind)`; the field-rule table `kWizardRules` |
| `lib/data/wizard_road_texts.dart` | `WizardRoadTexts.resolve(key, {config})`: exact text or `TODO: text from author` |
| `lib/game/round_logic.dart` | `Gate`, `GatePhase`, `HoldEvent`, `GateOutcome`, `RoundLogic`, `gateBrightness`, `holdGlowRadius` |
| `lib/game/tower_spell_choice.dart` | `TowerCard`, `TowerTap`, `TowerSpellChoice` |
| `lib/game/star_layout.dart` | `StarLayout.compute(...)`: rectangles of gates, words, hint block and candle |
| `lib/game/lab_plans.dart` | `LabLifePlan` (counts, timings, seeded), `LabIntroTimeline` (mist and Wizard opacity), `LabPan` (auto-pan position) |
| `lib/game/kick_plan.dart` | `KickTimeline` (swing, BAM with the jolt, tumble, 3 to 4 flashes), `swingFrameAt`, `popScale`, `burstRayLengths`, `joltOffset` |
| `lib/game/yaga_trip.dart` | `YagaTrip`: remembers that the hut was seen on this Trip; reset at the laboratory and at the title screen |
| `lib/widgets/bam_burst.dart` | `BamBurst`: the comic star burst with the word, jitter and sparks |
| `lib/game/wizard_return_plan.dart` | `WizardReturnPlan.make(random, exit, config)`: helper and line for the crossroads |
| `lib/screens/wizard_road_screen.dart` | `WizardRoadScreen`, `WizardRoadArgs`, `WizardExit` |
| `lib/screens/wizard_lab_screen.dart` | `WizardLabScreen` |
| `lib/widgets/tower_cards.dart` | `TowerCards`: the four cards (reuse `SpellPrompt`), wobble |
| `lib/widgets/glow_mist.dart` | `GlowMist`: code-drawn violet-blue mist (used for the Tower_Mist and the Lab_Mist) and `WindowFlash` |
| `lib/widgets/star_space.dart` | `StarSpace`: sky gradient, twinkling stars, constellations, drift (one painter, one clock) |
| `lib/widgets/gate_stage.dart` | `GateStage`: three `GateWindow`s, pointer handling, appear/flicker animations, hold glow, hint bubble requests |
| `lib/widgets/gate_window.dart` | `GateWindow`: arch, glowing frame, shimmering light, percent counter, word |
| `lib/widgets/hint_and_candle.dart` | `HintAndCandle`: the bottom block (hint text + `CandleTimer`), same place and style as in `RopeStage` |
| `lib/widgets/lab_life.dart` | `LabLife`: candles, blue flames, steam, moonbeam, jack-o'-lantern glow, ghosts, two hanging bats, hopping jack-o'-lantern clips with floor glow and shadow, sparkles |
| `lib/widgets/yaga_kick_view.dart` | `YagaKickView`: hut picture, Baba Yaga sliding in, swing frames, BAM burst, jolt, tumble |
| `test/...` | See Testing Strategy |

### Changes to existing code (all small, behaviour-preserving)

| File | Change |
|---|---|
| `main.dart` | Add `Routes.wizardLab`; build `Routes.wizard` and `Routes.wizardLab` in `onGenerateRoute` with `FadeRoute`; remove the `Routes.wizard` entry from `routes:`; remove the placeholder import |
| `screens/wizard_placeholder_screen.dart` | **Deleted** |
| `widgets/wizard_view.dart` | The balcony life is the `BalconyBats` widget (`widgets/balcony_bats.dart`); `WizardView` and the tower use it. (Before the 11 Nov polish it was the painter `BalconyLifePainter`.) |
| `game/path_choice.dart` | `openShortcut({bool yagaOnly = false, String target = PathChoice.yaga})`. In shortcut mode the sign named by `target` returns `openedShortcut`. With the default target every old behaviour is unchanged |
| `screens/crossroads_screen.dart` | `_openRoute` accepts `Object? args`; a `WizardExit` result calls the new `_runWizardReturn(exit)`; `openedShortcut` on `path_wizard` opens `Routes.wizard` with `WizardRoadArgs(startAtStarSpace: true)`; `_sayText` is reused as it is |
| `screens/title_screen.dart` | Two more debug icons inside the same `if (kDebugMode)`: `debug_jump_wizard_road` and `debug_jump_wizard_lab` |
| `assets/data/dialogue.json`, `data/dialogue_fallbacks.dart` | Remove `wizard.coming_soon` (`placeholder.back_button` stays). Add `lineSounds`: `wizard_road_vanished` and `wizard_lab_apprentice`, both `apprentice_oh`. `voices` is unchanged (`wizard` and `yaga` exist) |
| `pubspec.yaml` | Add `assets/images/wizard_road/` |
| `rope_stage.dart`, `yaga_road_screen.dart`, `yaga_hut_screen.dart`, `candle_timer.dart`, `story_bubble.dart`, `audio_service.dart`, `voice_service.dart`, `road_sfx.dart`, `spell_prompt.dart` | **Not changed** |

The two debug jumps follow `_debugJumpToYagaRoad`: `AudioService.instance.allowPlayback()` then `Navigator.pushNamed(context, Routes.wizard, arguments: const WizardRoadArgs(startAtStarSpace: true))` and `Navigator.pushNamed(context, Routes.wizardLab)`.

### `RoundLogic` (UI-free game rules)

```dart
import 'dart:math';
import 'rope_round.dart' show PointsLedger;

enum Gate { moon, star, comet }                 // config order = screen order
enum GatePhase { idle, running, opened, wrongOutcome }
enum HoldEvent { none, stepped, completedRight, completedWrong }
enum GateOutcome { crossroads, yaga }

class RoundLogic {
  RoundLogic({
    required this.ledger,
    required this.holdTimeMs,        // 2000, from the config
    required this.percentStep,       // 10, from the config
    Random? random,
    @visibleForTesting GateOutcome? forcedOutcome,
  });
  final PointsLedger ledger;
  final int holdTimeMs;
  final int percentStep;

  GatePhase get phase;
  Gate? get rightGate;        // non-null while phase == running
  Gate? get held;
  int get percent;            // 0..100, always a multiple of percentStep
  int get stepMs;             // holdTimeMs * percentStep ~/ 100  (200)
  int get roundsStarted;      // every startRound(), including after a timeout
  int get roundsCompleted;    // holds that reached 100 (right or wrong)
  int get timeouts;
  int get wrongHolds;
  int get outcomeDraws;       // times the 50/50 draw was really made
  int get lastDeducted;       // points really taken by the last wrong hold

  void startRound();                 // idle/running -> running; new independent rightGate
  bool press(Gate g);                // only running and nothing held -> held = g, ms = 0
  HoldEvent tick(int dtMs);          // adds dtMs to the hold; see rules
  bool release();                    // finger up before 100 -> percent 0
  bool cancelHold();                 // pointer left the window, same as release
  void timeout();                    // running only: cancel hold, startRound()
  GateOutcome chooseOutcome();       // only after a wrong hold; drawn once
}
```

Rules:

- `startRound()` sets `rightGate = Gate.values[random.nextInt(3)]`, so each gate has probability 1/3 and the pick never looks at the previous Round. It sets `held = null`, the hold time to 0, `phase = running`, `roundsStarted++`. It does nothing in `opened` and `wrongOutcome`.
- `press(g)`: only when `phase == running` and `held == null`. Presses on another gate while one is held, and any press in another phase, return false and change nothing (R5.6, R10.6).
- `tick(dtMs)`: only when `phase == running` and `held != null`; otherwise `HoldEvent.none`. It adds `max(0, dtMs)` to the hold time `ms`. `percent = min(100, (ms ~/ stepMs) * percentStep)`. It returns `stepped` when the percent changed, `none` otherwise. When `ms >= holdTimeMs` the percent is 100 and the Round ends:
  - held gate is the `rightGate` -> `phase = opened`, `roundsCompleted++`, `completedRight`;
  - otherwise -> `phase = wrongOutcome`, `roundsCompleted++`, `wrongHolds++`, `lastDeducted = ledger.deduct(1)` (exactly once; `JournalState.deduct` keeps 0 at 0), `completedWrong`.
  The phase leaves `running` at that moment, so a second completion is impossible.
- `release()` / `cancelHold()`: only when `held != null` and `phase == running`; set `held = null`, hold time 0, so `percent == 0`. They never touch points or the Round.
- `timeout()`: only when `phase == running`; cancels any hold (`held = null`, `percent == 0`), `timeouts++`, then `startRound()`. Points and `roundsCompleted` stay unchanged (R6.4).
- `chooseOutcome()`: only when `phase == wrongOutcome`. The first call draws `random.nextBool()` (`crossroads` / `yaga`, or `forcedOutcome`), stores it and `outcomeDraws = 1`; later calls return the stored value without drawing. A new wrong hold needs a new `RoundLogic`, because the screen is left after each outcome. So there is exactly one draw per wrong window (R10.5). Called in any other phase it returns `GateOutcome.crossroads` and changes nothing.

Two small pure functions live in the same file so the widgets contain no numbers:

```dart
/// Light of the held gate: base at 0%, peak at 100%, never decreasing.
double gateBrightness(int percent, {required double base, required double peak});
/// Radius of the soft glow under the finger, growing with the percent.
double holdGlowRadius(int percent, {required double minR, required double maxR});
```

`RoundLogic` has no timer. The screen feeds it the elapsed milliseconds of one `Ticker`, so the step length does not depend on the frame rate (R5.3: 100% at 2.0 s, each step 0.2 s).

### `TowerSpellChoice` (pure)

```dart
enum TowerCard { right, wrongHide, wrongRain, wrongClay }
enum TowerTap { right, wrongWobble, ignored }

class TowerSpellChoice {
  TowerSpellChoice({Random? random});            // order = shuffled copy of TowerCard.values
  final List<TowerCard> order;
  TowerCard? get wobbling;                        // the card that is wobbling now
  bool get done;                                  // the right card was tapped
  int get rightTaps;                              // 0 or 1, ever
  TowerTap tap(TowerCard c);                      // ignored while wobbling or done
  void wobbleEnded();                             // the 600 ms timer calls this
}
```

A wrong tap sets `wobbling = c` and returns `wrongWobble` (the screen plays `spell_wrong` once and animates the card). Every tap while `wobbling != null` or `done` is `ignored`, so there is no second `spell_wrong` (R2.9). `wobbleEnded()` clears `wobbling`. The right tap sets `done` and `rightTaps = 1`; later taps are `ignored` (R3.1). The class has **no** `PointsLedger`, so a card can never change the points (R2.8, R2.9).

### `StarLayout` (pure geometry)

```dart
class StarLayoutResult {
  final List<Rect> gates;   // the three arches
  final List<Rect> hits;    // hold areas: the gate rect grown to at least 44 x 44
  final List<Rect> words;   // the label under each gate
  final Rect hint;          // hint text block
  final Rect candle;
}
class StarLayout {
  static StarLayoutResult compute({
    required Size screen,
    required double topInset,          // safe area + TopBar.barHeight
    required StarLayoutCfg cfg,        // for the layout chosen by sceneLayoutFor(w / h)
    required double wordHeight,
    required double hintHeight,
    required double candleWidth,
    required double candleHeight,
  });
}
```

Algorithm (uses only config numbers): the band for gates and words is from `topInset + gap` to `hintTop * screen.height - gap`. Each gate is `cfg.gateHeight * screen.height` tall and `aspect` times that wide, centred at `(xs[i] * W, y * H)`. One uniform scale `s <= 1` is applied around every gate centre so that gate + word fit the band and every gate and word lies inside the screen margin. Scaling about the centres never creates an overlap that the unscaled config does not have, and the config values are chosen so the unscaled layout has none. The hold area is the gate rect grown to at least 44 x 44 (never past a neighbour). The hint block is centred, at most 80% wide, starting at `hintTop * H`; the candle sits under it, as in `RopeStage`. Because `StarLayout` is pure, "nothing overlaps and nothing is cut off from 360x640 to 1280x800" is a property test instead of a manual check (R4.10).

### `LabLifePlan`, `LabIntroTimeline`, `LabPan` (pure)

```dart
class LabLifePlan {
  // Counts and ranges come from the config; the plan draws seeded random values inside them.
  static LabLifePlan make(Random r, LabLifeCfg cfg);
  int get animatedItems;                 // candles + flames + steam + sparkles + glows + ghosts + bats + hoppers + air sparkles
  List<GhostPlan> ghosts;                // 2..3: pauseMs 2000..10000, crossMs 8000..20000, wavy path seed
  BatSchedule bats;                      // one drop every 8000..15000 ms, flight 3000..6000 ms, one bat at a time
  HopSchedule hoppers;                   // one hop at a time: hop 400..800 ms, pause 2000..6000 ms
  List<int> jackStartFrames;             // random first frame of each jack clip (ping-pong loop 1..70..1)
  List<SteamPlan> steam;                 // rise 3000..6000 ms
  List<AirSparklePlan> airSparkles;      // 10..20, drift 3000..8000 ms
  int get beamSparkles;                  // 5..12
  // flame cycle 500..2000 ms per candle, pumpkin glow cycle 2000..4000 ms per pumpkin
}

class LabIntroTimeline {                 // all times in ms from the screen opening
  LabIntroTimeline({required int mistInMs, required int wizardFadeMs, required int mistThinMs});
  double wizardOpacity(int t);           // 0 before the mist is up, linear to 1 over wizardFadeMs
  double mistOpacity(int t);             // up within mistInMs, held while the Wizard fades, then thins to 0
  int get bubbleStartMs;                 // = the moment wizardOpacity first reaches 1
  int get endMs;                         // the moment mistOpacity reaches 0
}

class LabPan {                           // automatic look-around on portrait screens
  LabPan({required double a, required double b, required double speedPerSec, required int pauseMs});
  double positionAt(int ms);             // triangle wave between a and b with a pause at each end
}
```

`LabPan` is a pure function of time. The widget starts it only when the aspect ratio is below 1.0 and the greeting is over, and stops it for good at the first drag (see "Lab pan").

### `KickTimeline` (pure)

```dart
class KickSegment { final int startMs, endMs; }
class KickTimeline {
  static KickTimeline make(Random r, YagaKickCfg cfg);
  KickSegment swing;           // frames 1..37 at 12 fps; the last frame appears at its end (3000 ms)
  KickSegment bam;             // the hit: pop-in (popMs) then flicker; bamMs 400..900
  KickSegment jolt;            // starts with the hit, <= 400 ms, inside bam
  KickSegment tumble;          // the whole picture rotates and leaves to the right
  List<KickSegment> flashes;   // 3..4 quick white flashes inside bam, apart from each other
  int get totalMs;             // tumble.endMs
}
int swingFrameAt(int ms, int fps, int count);   // 0-based, once, stays on the last frame
double popScale(int msSinceHit, int popMs);     // 0 -> 1.2 -> 1
List<double> burstRayLengths(int seed, int count); // 0.55..1.0, neighbours differ
Offset joltOffset(int msSinceJoltStart, int joltMs, double amplitudePx, int seed);
// |dx|, |dy| <= amplitudePx, and exactly Offset.zero when ms < 0 or ms >= joltMs
```

The swing, the BAM and the tumble are consecutive; the jolt starts with the hit and stays inside the BAM segment, so the order of R12.5 holds by construction.

### `WizardReturnPlan` (pure)

```dart
class WizardReturnPlan {
  final String? helper;   // 'dragon_road' or 'keeper_road'; null when there is no line
  final String? line;
  static WizardReturnPlan make(Random r, WizardExit exit, WizardRoadConfig cfg);
}
```

It draws the helper with equal chance from `const ['dragon_road', 'keeper_road']` and the line with equal chance from `cfg.helperLines` of that exit (`wrongGate` -> 3 lines, `yagaKick` -> 2 lines). With no line it returns `(null, null)` and the crossroads makes the sign glow at once (R11.5). It uses the same `pickOne` helper as the Yaga return.

### Sound plan

`RoadSfx` (existing) is created with `cfg.sounds` (sound name -> seconds). `AudioService` has one player: sounds never overlap, a new sound cuts the old one. The order below makes sure nothing important is cut, and the places where a cut is accepted are named.

| Moment | Sounds |
|---|---|
| Tower, Wizard speaks | `VoiceService` plays `voice_wizard` once when the bubble starts typing (`speaker: 'wizard'`); it is stopped when the bubble closes or is skipped (R2.4) |
| Right card | `veil_shimmer` with the window flash. The Apprentice bubble starts about 1.1 s later and `apprentice_oh` **cuts the shimmer** (R3.4 forbids a delay; accepted) |
| Footprints | `footsteps` when the first print appears, `stopAll()` when the last print has appeared |
| Star space starts | `academy_chimes` once. The file is 34 s long, so a timer cuts it after `starSpace.chimesPlayMs` (starting value 8000), or earlier by the next sound |
| Timeout | `wind_howl` |
| Right gate 100% | `veil_shimmer` with the swelling coloured light |
| Wrong gate 100% | `spell_wrong` |
| Yaga outcome | `creak` when the hut picture is shown; Baba Yaga's bubble: `VoiceService` plays `laugh_witch_cackle` (`speaker: 'yaga'`); the thump plays `hut_stomp` and a timer cuts it after `thumpMs` (400) |
| Lab | `voice_wizard` for the Wizard's bubble, then `apprentice_oh` (line sound of `wizard_lab_apprentice`) |

Every sound is gated by the sound toggle inside `RoadSfx`/`VoiceService`; with sound off the stage timers keep the same order and pacing, because the story waits through its own timers and never on a sound (R2.10, R3.9, R5.12, R6.5, R7.9, R10.7, R12.13). `dispose` calls `stopAll()` (R13.8).

### `WizardRoadConfig` (`assets/data/scenes/wizard_road.json`)

All positions are fractions 0..1 of the square tower picture (key `tower.*`), of the wide lab picture (key `lab.*`) or of the screen (key `starSpace.*`, `yagaKick.*` where noted). Durations are milliseconds (`...Ms`) or seconds (`...Sec`), sizes are fractions of a height as named. The values below are starting values taken from the pictures and from the requirements; the author tunes them in the file.

```json
{
  "scene": "wizard_road",
  "note": "Positions are fractions (0..1). Durations in ms or seconds as named. Sizes are fractions of a height.",
  "tower": {
    "backdrop": "assets/images/yaga_road/wizard_road_bg.webp",
    "fadeInMs": 1000,
    "balcony": [0.62, 0.27],
    "bubbleSide": "left",
    "cardsDelayMs": 300,
    "wobbleMs": 600, "wobblePx": 10,
    "window": { "anchor": [0.62, 0.27], "size": 0.16, "flashMs": 550 },
    "mist": { "anchor": [0.62, 0.27], "size": 0.22, "fadeInMs": 500, "swirlSec": 9, "image": "" },
    "footprints": {
      "intervalMs": 450, "heightFraction": 0.07,
      "points": {
        "phonePortrait":  [[0.78,0.88],[0.68,0.84],[0.58,0.80],[0.48,0.77],[0.38,0.74],[0.28,0.72],[0.18,0.70],[0.08,0.68]],
        "tabletPortrait": [[0.78,0.88],[0.68,0.84],[0.58,0.80],[0.48,0.77],[0.38,0.74],[0.28,0.72],[0.18,0.70],[0.08,0.68]],
        "landscape":      [[0.70,0.86],[0.62,0.82],[0.54,0.79],[0.46,0.76],[0.38,0.74],[0.30,0.72],[0.20,0.70],[0.10,0.68]],
        "phoneLandscape": [[0.70,0.86],[0.62,0.82],[0.54,0.79],[0.46,0.76],[0.38,0.74],[0.30,0.72],[0.20,0.70],[0.10,0.68]]
      }
    },
    "cameraSlideMs": 900
  },
  "starSpace": {
    "sky": { "top": "0xFF050818", "bottom": "0xFF0B1B3A", "stars": 70, "twinkleMinSec": 1.2, "twinkleMaxSec": 3.5,
             "driftSecPerLoop": 120, "seed": 7,
             "constellations": [
               [[0.10,0.20],[0.18,0.12],[0.27,0.18],[0.33,0.10]],
               [[0.70,0.14],[0.78,0.22],[0.86,0.16],[0.92,0.26],[0.84,0.32]],
               [[0.45,0.30],[0.52,0.24],[0.60,0.30]] ] },
    "chimesPlayMs": 8000,
    "appear": { "gapMs": 300, "fadeMs": 400 },
    "flickerOutMs": 700, "reshuffleGapMs": 300,
    "hintTop": 0.78, "candleSeconds": 10, "candle": { "heightPx": 40, "gapPx": 6 },
    "gates": [
      { "word": "gate_moon",  "color": "0xFF8E5BFF" },
      { "word": "gate_star",  "color": "0xFF2EC4B6" },
      { "word": "gate_comet", "color": "0xFF2A4BD7" }
    ],
    "layouts": {
      "phonePortrait":  { "xs": [0.20,0.50,0.80], "y": 0.46, "heightFraction": 0.22, "aspect": 0.62, "margin": 0.02 },
      "tabletPortrait": { "xs": [0.20,0.50,0.80], "y": 0.46, "heightFraction": 0.26, "aspect": 0.62, "margin": 0.02 },
      "landscape":      { "xs": [0.25,0.50,0.75], "y": 0.46, "heightFraction": 0.40, "aspect": 0.62, "margin": 0.02 },
      "phoneLandscape": { "xs": [0.25,0.50,0.75], "y": 0.48, "heightFraction": 0.46, "aspect": 0.62, "margin": 0.02 }
    }
  },
  "hold": {
    "holdTimeSec": 2.0, "percentStep": 10,
    "brightnessBase": 0.35, "brightnessPeak": 1.0,
    "glowMinRadius": 0.04, "glowMaxRadius": 0.16, "glowFadeOutMs": 400,
    "hintBubbleColor": "0xFF5B8CFF", "hintBubbleSide": "above"
  },
  "open": { "glowMs": 500, "fadeMs": 700, "glowPeak": 0.65, "glowSoftEdge": 0.35, "glowSparkles": 14, "openWideMs": 500, "preloadMaxMs": 4000 },
  "wrong": { "crackMs": 600, "darkMs": 400, "blackFlashMs": 300, "outcomeFadeMs": 500 },
  "lab": {
    "backdrop": "assets/images/wizard_road/wizard_lab_inside.webp",
    "imageSize": [1694, 719],
    "openFadeMs": 800,
    "hintMs": 3000,
    "pan": { "startX": 0.5, "windowX": 0.15, "cauldronX": 0.85, "speedPerSec": 0.125, "pauseMs": 1500, "startAfterGreeting": true },
    "intro": { "mistInMs": 400, "wizardFadeMs": 1000, "mistThinMs": 1500 },
    "mist": { "anchor": [0.50, 0.80], "size": 0.30 },
    "wizard": { "image": "assets/images/wizard_road/wizard_greet.webp", "anchor": [0.50, 0.90], "heightFraction": 0.62,
                "bubbleSide": { "phonePortrait": "right", "tabletPortrait": "right", "landscape": "right", "phoneLandscape": "right" } },
    "life": {
      "candles": [[0.10,0.40],[0.22,0.35],[0.38,0.30],[0.62,0.30],[0.78,0.35],[0.90,0.40]],
      "flameCycleMinSec": 0.5, "flameCycleMaxSec": 2.0,
      "cauldron": [0.83, 0.62], "blueFlames": 3, "steamPuffs": 8, "steamRiseMinSec": 3, "steamRiseMaxSec": 6,
      "beam": { "anchor": [0.15, 0.20], "sparkles": 8 },
      "pumpkins": [[0.30,0.80],[0.55,0.86],[0.70,0.82],[0.92,0.84]], "pumpkinCycleMinSec": 2, "pumpkinCycleMaxSec": 4,
      "ghosts": { "count": 3, "height": 0.16, "pauseMinSec": 2, "pauseMaxSec": 10, "crossMinSec": 8, "crossMaxSec": 20 },
      "bat": { "hangImage": "assets/images/wizard_road/bat_hang.webp", "flyImage": "assets/images/wizard_road/bat_fly.webp", "flySideImage": "assets/images/wizard_road/bat_fly_side.webp", "height": 0.08, "flyHeight": 0.07, "flapHz": 6, "flapMin": 0.8, "dropAt": 0.06, "landAt": 0.94, "frontBelow": 0.3, "anchors": [[0.41,0.06],[0.59,0.06]], "swayDeg": 4, "swaySec": 3.5, "everyMinSec": 8, "everyMaxSec": 15, "crossMinSec": 3, "crossMaxSec": 6, "loop": { "dx": 0.16, "dy": 0.08, "rx": 0.09, "ry": 0.05 } },
      "hoppers": { "height": 0.07, "aspect": 1.25, "spots": [[0.20,0.93],[0.31,0.97],[0.80,0.93]], "frames": { "dir": "assets/images/wizard_road", "prefix": "jack", "count": 70, "fps": 12 }, "glowRadius": 0.07, "keepOutMargin": 0.04, "hopHeight": 0.06, "hopMinMs": 500, "hopMaxMs": 800, "pauseMinSec": 2, "pauseMaxSec": 6 },
      "airSparkles": { "count": 14, "driftMinSec": 3, "driftMaxSec": 8 }
    }
  },
  "yagaKick": {
    "backdrop": "assets/images/yaga_road/yaga_hut_inside.webp", "imageSize": [1536, 719], "fadeMs": 600,
    "baba": { "frames": { "dir": "assets/images/wizard_road", "prefix": "yaga_swing", "count": 37, "fps": 12 },
              "frameSize": [553, 600], "heightFraction": 0.70, "startX": -0.10, "stopX": 0.45, "y": 0.95, "footY": 0.89,
              "slideMs": 400, "faceAnchor": [0.66, 0.30], "bamAnchor": [0.75, 0.52],
              "bubbleSide": "right", "bubbleColor": "0xFFE05555" },
    "joltMs": 300, "joltPx": 12,
    "bamMs": 600, "popMs": 250, "flashes": 4, "flashMs": 60, "rays": 16, "sparks": 18, "burstSize": 0.30,
    "tumbleMs": 1000
  },
  "helperLines": {
    "wrongGate": [
      "The stars winked at you and threw you out! Try again.",
      "Wrong gate, little one! The Wizard's tower plays tricks.",
      "Back so soon? The comets are still laughing!" ],
    "yagaKick": [
      "Ha! Baba Yaga's spoon is faster than any spell!",
      "You knocked on the wrong door. The Wizard is THAT way!" ]
  },
  "sounds": { "veil_shimmer": 2.64, "academy_chimes": 34.04, "voice_wizard": 1.04, "creak": 1.65,
              "laugh_witch_cackle": 3.53, "spell_wrong": 0.73, "wind_howl": 4.05, "footsteps": 5.04,
              "apprentice_oh": 0.55, "hut_stomp": 5.04, "bam": 0.9 },
  "texts": {
    "wizard_greeting": "Who's there at my door? Say the magic words, and I'll know if you're a friend!",
    "spell_right": "Moon and stars, light the way — a friend has come to stay!",
    "spell_wrong_1": "Moon and stars, hide the way — a stranger came to play!",
    "spell_wrong_2": "Sun and clouds, rain all day — a friend has gone away!",
    "spell_wrong_3": "Moon and stars, fall and sway — turn the tower into clay!",
    "apprentice_vanished": "He vanished! And the path… turns left!",
    "gate_moon": "Moon Gate", "gate_star": "Star Gate", "gate_comet": "Comet Gate",
    "star_hint": "Three gates, but only one leads to the Wizard. Press and HOLD a gate until it reaches 100%!",
    "hold_hint": "Hold until 100%!",
    "drag_hint": "‹ drag to look around ›",
    "lab_wizard": "Welcome to my laboratory, little apprentice! Mind the potions.",
    "lab_apprentice": "Wow… stars, potions, and a skeleton reading a book!",
    "kick_baba": "Who let you in?! This is my hut, not the Wizard's tower! Out you go!",
    "bonk": "BAM!"
  }
}
```

Notes on the file:

- The lab and tower anchors are **starting guesses**; I have not looked at the lab picture's contents. The author sets the real candle, pumpkin, cauldron and window-beam spots in the JSON, which is the whole point of keeping them there.
- The lab picture (1694x719) and the hut picture (1536x719) are wide, so their anchors are fractions of the **picture** and are mapped with `coverPoint(screen, imageAspect, alignment, Pt)`, with `imageAspect = imageSize[0] / imageSize[1]` from the file (no aspect is hard-coded in code).
- The footprint points are fractions of the **screen**, per layout, because the prints must walk toward the left edge of what the player sees; on a cropped portrait screen the picture's own left edge is off screen.
- The hold-glow radii are fractions of the screen height.
- The gate layout values were chosen so that at 360x640 each gate is about 88 px wide and 141 px tall, and the three gates plus words sit between the top bar and `hintTop`. `StarLayout` then shrinks them further on screens where the band is shorter.
- `texts` are copied word for word from the requirements (including the dash and the `…` and `‹ ›` characters). The helper lines are lists and may be empty.

### Parser and printer

`WizardRoadConfig.parse(String source)` and `WizardRoadConfig.fromJson(Map)` return a `WizardRoadParseResult { WizardRoadConfig? config; List<ConfigIssue> issues; }` and **never throw**. This is different from the Yaga parser (it throws at the first problem) because R14.2 needs *every* offending field named.

```dart
enum ConfigIssueKind { missing, invalid, notJson }
class ConfigIssue { final String field; final ConfigIssueKind kind; }   // 'starSpace.layouts.phonePortrait.xs[1]'

class WizardRoadParseResult {
  final WizardRoadConfig? config;       // null when issues is not empty
  final List<ConfigIssue> issues;
}
```

- A collecting reader replaces `_R`: each accessor (`frac`, `pos`, `whole`, `str`, `pt`, `pts`, `obj`, `list`, `color`) records a `ConfigIssue` and returns a harmless default instead of throwing, so parsing goes on and finds all problems.
- **One rule table.** `kWizardRules` maps a normalised field path (list indices written `[]`) to its rule (type and range), for example `'hold.holdTimeSec': NumRule(lo: 0.5, hi: 5)`, `'hold.percentStep': IntRule(1, 50, divides100: true)`, `'tower.window.flashMs': IntRule(400, 700)`, `'open.flashMs': IntRule(600, 600)`. The reader looks the rule up by path, and the test generator reads the same table to draw in-range values and out-of-range values. So the ranges are written once.
- **Cross-field rules** run after the fields are read and add issues on the second field: `life.ghosts.count` 2..3, `life.hoppers.count` 2..3, `life.airSparkles.count` 10..20, `life.beam.sparkles` 5..12, the `min <= max` of each range pair, `animatedItems <= 60` (R9.11), `yagaKick.stars` 5..8, `tiltMs + thumpMs + joltMs + bonkMs + tumbleMs <= 3000`, `joltMs <= 400`, `joltPx` in 1..40 (R12.7 takes the amplitude from the config; the Yaga value 12 is only a starting value), `holdTimeSec * 1000` divisible by `100 / percentStep` so each step is a whole number of milliseconds, `appear.gapMs * 2 + appear.fadeMs <= 1000`, exactly three gates with three layouts of three `xs` each, `percentStep` dividing 100, and `bubbleSide` in `left|right|above`.
- **Texts.** For each key in `kWizardTextKeys` a missing key is filled with `TODO: text from author` and is **not** an issue (R14.7); a present value is kept exactly as stored (no trim, no case change). A non-string text value is an `invalid` issue. Extra keys are kept.
- **Not JSON.** `parse` catches `FormatException` and returns one issue `('<root>', notJson)`.
- **Last good config.** `load()` reads the asset once and calls `parse`. On success it stores the object in `static WizardRoadConfig? lastGood`; on any issue `lastGood` is **not** replaced (R14.1 to R14.3).
- **Printer.** `toJson()` returns the same map structure; `toJsonString()` wraps `jsonEncode`. `==` and `hashCode` compare `jsonEncode(toJson())`, the same way the Yaga config does, so lists keep their order and doubles survive the round trip unchanged. The texts map written out contains the filled `TODO` markers, so printing then parsing returns an equal object.

`WizardRoadTexts.resolve(key, {config})` returns the config text, or the visible marker `TODO: text from author` when the key is missing or blank. It never invents text.

## Data Models

### Tower stage details

**Fade-in.** `Image.asset(tower.backdrop, fit: BoxFit.cover)` inside a `FadeTransition` driven by one `AnimationController(duration: fadeInMs)`. Nothing else is in the tree until the controller completes (R2.1). The anchors use `CoverMapper(size).toScreen(x, y)`, so the balcony, the window flash and the mist stay on the same spot of the picture at every screen shape. `BalconyLifePainter` is drawn over the picture (lantern flicker and two bats) from one looping controller; no lightning or darkening layer is built.

**Wizard bubble.** A runtime `SpeakerAnchor(onImage: false, x, y, side: tower.bubbleSide, color: 0xFF5B8CFF)` at the balcony point (screen fractions from `CoverMapper`), `speaker: 'wizard'`, no `lineKey`. `VoiceService` plays `voice_wizard` once when typing starts. The screen awaits `onDone` (done, tapped or closed with the cross), then calls `VoiceService.instance.stop('wizard')` / `RoadSfx.stopAll()` (R2.4).

**Cards.** 300 ms (`cardsDelayMs`, below the 500 ms of R2.4) after the bubble is done, `TowerCards` shows the four cards in a `SafeArea` / `Align` below the top bar. The column is wrapped in `FittedBox(scaleDown)` exactly like `SpellCards`, so four cards never overlap and never leave the screen, and each text is shown in full (`SpellPrompt` wraps, no ellipsis). Each card is a `SpellPrompt(pulse: false)` with a tap area of at least 44 x 44 (`SpellPrompt` already enforces `minWidth/minHeight 44`). The order is `TowerSpellChoice.order`, a fresh shuffle every time the tower starts. A wobbling card runs a `TweenSequence` of left and right offsets (`wobblePx`) for `wobbleMs`; at the end the screen calls `wobbleEnded()`. Wrong taps play `spell_wrong` once.

**Right card.** `tap` returns `right` -> the cards stop reacting (R3.1) -> `veil_shimmer` plays -> `WindowFlash` shows a bright blue-white radial burst at `tower.window.anchor` for `flashMs` (400 to 700) -> `GlowMist` appears at `tower.mist.anchor` with `fadeInMs`, and **stays** for the rest of the tower stage, swirling with one looping controller. The four cards are removed when the mist appears (R3.3). Then the Apprentice bubble: `speaker: 'player'`, `lineKey: 'wizard_road_vanished'` (the line sound `apprentice_oh` plays once), text `apprentice_vanished`, at the usual bottom-centre `player` anchor of `StoryData`. It stays at least 5 seconds unless tapped (the `BubbleStage` page minimum).

**Mist.** `GlowMist(progress, opacity)` is a `CustomPaint` of 6 to 8 soft radial gradients (violet-blue core, light rim) that orbit slowly around the centre; no image, no shader, about 8 draw calls. `tower.mist.size` is a fraction of the picture side (`CoverMapper.side`), so the cloud scales with the picture and covers the Wizard on every layout. If the optional `tower.mist.image` is a non-empty path, the screen draws that picture at the same position and size on top of the code mist, and an image that fails to load becomes a `PlaceholderWidget` at that position and size while the sequence goes on with the same order and timings (R3.10). With the default empty value only the code-drawn mist is used.

### Footprints and camera slide

When the Apprentice bubble is done, `footsteps` starts and the screen adds one footprint every `intervalMs` from `tower.footprints.points[layout]`, drawn by the existing `GlowPrintsPainter` (so it is the same glowing boot as in the intro and the Yaga walk). While this runs the stage has no tap handler: taps change nothing (R3.7). With the last print, `stopAll()` is called. The camera slide then runs one `AnimationController(cameraSlideMs)`: the tower layer is translated by `-width * t` and the star-space layer starts at `+width * (1 - t)` and fades in. The star-space stage is entered exactly once (a bool guard `_starSpaceEntered`).

### Star space and gates

**Sky.** `StarSpace` is one `CustomPaint` with one looping clock: a vertical gradient (`sky.top` -> `sky.bottom`), `sky.stars` small stars whose positions come from `Random(sky.seed)` (the same sky on every visit, no per-frame allocation) and whose twinkle period is drawn per star between `twinkleMinSec` and `twinkleMaxSec`, thin faint lines joining the dots of each constellation from the config, and a slow horizontal drift (`driftSecPerLoop`, wrapping). No picture file is loaded. With 70 stars and three short polylines the painter is about 100 draw calls. On a slow machine the animation may drop frames, but the sky, the gates and the candle stay drawn and usable; nothing is frozen or blank (R4.12). Everything on top of it is wrapped in separate `RepaintBoundary`s so a twinkle does not repaint the gates.

**Appear.** `academy_chimes` plays once. Gate k starts to fade in at `k * appear.gapMs` (0, 300, 600 ms) for `appear.fadeMs` (400), so the last gate is fully shown at 1000 ms. When the third gate has appeared, a new Round starts: `RoundLogic.startRound()` and the candle (`candleSeconds`, 10) starts with the same `HintAndCandle` look as `RopeStage`.

**`GateWindow`.** An arch `Path` (rect with a half-circle top) filled with a vertical gradient in the gate colour, a glowing frame (blurred stroke twice, wide and thin), and a shimmer: a soft moving highlight whose offset follows `sin(clock)` and a slow wavering of the inner light opacity. Brightness is `gateBrightness(percent, base, peak)`, so the light rises with every step and never drops while the hold continues (R5.4). The word (`gate_moon` / `gate_star` / `gate_comet` through `Text` from `tr_text.dart`) sits under the arch; the percent counter ("40%") is drawn inside the window by the plain Flutter `Text`, because it is a number and not a sentence to translate.

**Hold.** `GateStage` handles pointers with a `Listener` per hold area (no gesture arena, like `RopeStage`), so a press is always received:

- `onPointerDown` on gate i: `round.press(gate)`; on true it records the pointer id and position, starts a `Ticker` that feeds `round.tick(elapsedDelta)`, and shows `HoldGlow` under the pointer.
- Each ticker callback calls `tick(dtMs)`. `stepped` repaints the counter and the light; `completedRight` / `completedWrong` stop the ticker and hand over to the screen. The ticker uses the elapsed time of the `Ticker`, so the hold takes 2.0 s even at 30 frames per second.
- `onPointerMove` of the held pointer: if the position leaves the hold area, `round.cancelHold()` (R5.8). The glow fades out over `glowFadeOutMs` (below the 0.5 s of R5.7).
- `onPointerUp` / `onPointerCancel` before 100%: `round.release()`, glow fades out, and the stage asks for the Hold_Hint_Bubble.
- A press on a second gate while one is held reaches `press()`, which returns false: nothing changes (R5.6). A new press is accepted on the next frame (R5.9) because `release()` already cleared `held`.
- `HoldGlow` is a soft radial gradient at the pointer, radius `holdGlowRadius(percent, ...) * screenHeight`.

**Hint bubble.** After an early release the screen adds a `BubbleEntry` with the text `hold_hint`, no `speaker`, a runtime `SpeakerAnchor(onImage: false, x, y, side: hold.hintBubbleSide, color: 0xFF5B8CFF)` at the released gate (no voice, like the "Pull me!" bubbles). The bubble has the usual ✕ and does not stop the timer. It is removed when a new hold starts. The `avoid:` callback passes the gate hit rects, the hint block and the candle rect, so the bubble never covers them. The `BubbleStage` page minimum of 5 seconds also applies, which suits a small hint.

**Timeout.** `HintAndCandle`'s controller (`candleSeconds`) completing calls `round.timeout()` (the hold is cancelled in `RoundLogic`, so the rest of that pointer sequence is ignored because `held` is null). The screen plays `wind_howl`, runs the flicker-out animation (`flickerOutMs`, the three gates blink with a decaying random opacity, input closed), waits `reshuffleGapMs`, then fades in three new gates, restarts the candle from full and goes on. The new Right_Window was already drawn inside `timeout()`. Points and `roundsCompleted` do not change.

### Right gate

`completedRight`: the candle stops, input is closed, the window opens wide (`openWideMs`: the arch scales up about 1.4x, its light keeps the gate's own colour), `veil_shimmer` plays, and a `GateLightSwell` grows from the gate's centre in the gate's colour (`starSpace.gates[i].color`) over `open.glowMs` (500) with `open.glowSoftEdge`, `open.glowSparkles` sparkles and a strength of at most `open.glowPeak` (0.7 at most, never white or grey). The star space and the gates stay in the tree (stage `opening`), so no black or grey frame appears; the light stays at full size while the lab fades in through it: `pushReplacementNamed(Routes.wizardLab)` with a `FadeRoute` whose duration is `open.fadeMs` (700). The lab picture and the Wizard sprite were precached while the player held gates (`precacheImage` from the star space on); if they are not decoded by then, a small spinner (no black sheet) waits for at most `preloadMaxMs`, then the lab opens anyway and shows its own placeholders.

### Wrong gate

`completedWrong` (points already taken once by `RoundLogic`): `spell_wrong` plays; the held gate shows a crack of light for `crackMs` (a few thin jagged lines painted over the arch, growing with one controller), then the window goes dark for `darkMs`, then a black `RoadFlash` of `blackFlashMs` (300). `PointsRise` shows `-1` through the existing `lastAward` of `JournalState` (nothing at 0 points, because `deduct` returns 0 and sets no award). The other gates and presses are ignored during the whole outcome (R10.6). Then `chooseOutcome()`:

- `crossroads`: `Navigator.pop(context, WizardExit.wrongGate)`. The route fade (500 ms) is the visible fade, below 1 s (R11.1).
- `yaga`: the screen enters `yagaOutcome`.

### Yaga outcome

`YagaKickView` is the whole outcome layer. It is driven by one `AnimationController` and `KickTimeline.make(random, cfg.yagaKick)`:

1. **Hut.** `Image.asset(backdrop, fit: BoxFit.cover, alignment: Alignment.center)` fades in over `fadeMs`; `creak` plays once. A failed picture becomes a `PlaceholderWidget` for the hut and the sequence goes on (R12.12).
2. **Slide-in.** The frames `yaga_swing_01` to `_37` (`baba.frames`, 553x600, 12 fps, facing right, decoded in the background while the hut fades in, evicted in `dispose`) are shown with `gaplessPlayback`. On frame 01 she slides from `baba.startX` to `baba.stopX` in `slideMs` (about 400 ms, ease out, no bounce). Size is `heightFraction` of the picture height, scaled uniformly; `footY` is the feet line inside the frame, so the feet stand on `y`. A failed frame becomes a `PlaceholderWidget` at the same spot and size.
3. **Line.** A bubble of Baba Yaga (`speaker: 'yaga'`, `kick_baba`, red rim `0xFFE05555`) is typed beside her face on the right (`faceAnchor`, a point of the frame, never her head or body); `VoiceService` plays `laugh_witch_cackle` once. Taps during the slide are ignored: the bubble is only added after the slide, and the view has no tap handler of its own.
4. **Yaga_Kick**, once (a bool guard), in this order: the swing (frames 01 to 37 at 12 fps, once; frame 37 stays), then at the hit (`onHit`: `bam` plays) the `BamBurst` pops at the spoon head (`bamAnchor`, a point of the frame) with `popScale` (0 to 1.2 to 1 in `popMs`); for `bamMs` (600) it flickers and crackles: `flashes` quick white flashes of the whole screen, rays that jitter a little in length and angle every 45 ms, `sparks` small sparks flying off the tips; the screen jolts (`joltOffset`, `joltMs`, `joltPx`, exactly zero after) from the hit; then the tumble (the whole picture, burst included, rotates and slides to the right until it is outside the screen, `tumbleMs`). The burst is a `CustomPaint` star with `rays` triangular rays of different lengths (`burstRayLengths`): dark outer edge, red-orange outline, yellow fill, white inner star, and the word (`bonk` text key, "BAM!") in thick bold letters. The `hut_stomp` thump is no longer used here.
5. **Out.** After the tumble the screen pops with `WizardExit.yagaKick`; the route fade brings the crossroads in.

### Lab screen

`WizardLabScreen` mirrors `YagaHutScreen`.

**Picture and pan.** `Image.asset(lab.backdrop, fit: BoxFit.cover, alignment: Alignment(2 * pos - 1, 0))` with `pos` in a `ValueNotifier<double>`. Cover fills the height with no bars; `range = max(0, height * imageAspect - width)` is the hidden width. Horizontal drag moves `pos` (clamped to 0..1, so it stays between the picture edges) and the position stays where the player lets go. On an image-load error the screen shows one `PlaceholderWidget(label: 'wizard_lab_inside.webp')` filling the area, keeps the Top_Bar and stays (R7.3). When the picture decodes there is no placeholder anywhere (R7.2).

**Lab pan.** `LabPan(a: windowX, b: cauldronX, speedPerSec: 0.125, pauseMs)` is started only when `width / height < 1.0` and `range` is large enough, **after the greeting has ended** (see the decision below), and is stopped for good by the first `onHorizontalDragStart` (`_glide.stop()`-style, like the hut). The speed 0.125 per second is the speed of the Yaga hut glide (0.5 in 4000 ms), now written as data in `lab.pan.speedPerSec`.

**Hint.** `drag_hint` fades in at once and out after `hintMs`, in the same top-centre place as in the hut, through the translating `Text`.

**Intro.** One `AnimationController` with the duration `LabIntroTimeline.endMs`: the Lab_Mist (`GlowMist`, `lab.mist`) swirls up on the rug within `mistInMs` (400 ms, below the 500 ms of R8.1); `wizard_greet.webp` fades from 0 to 1 over `wizardFadeMs` (1000 ms) standing on `lab.wizard.anchor` (bottom-centre, size `heightFraction` of the **picture** height, uniform scale, glued to the picture with `coverPoint`); when the Wizard is fully visible the mist thins away over `mistThinMs` (1500 ms) and the bubbles begin. A failed Wizard sprite becomes a coloured `PlaceholderWidget` at the same position and size, and the sequence goes on.

**Bubbles.** Strictly one after the other, with `await` on each `onDone`:

1. Wizard: `speaker: 'wizard'`, text `lab_wizard`, a runtime `SpeakerAnchor(onImage: false, ..., side: lab.wizard.bubbleSide[layout], color: 0xFF5B8CFF)` placed at the Wizard's head, recomputed from the current pan position. `VoiceService` plays `voice_wizard` once; `avoid:` returns the Wizard's sprite rect so the bubble never covers him (R8.7).
2. After it is done or skipped: the Wizard's voice is stopped, then the Apprentice: `speaker: 'player'`, `lineKey: 'wizard_lab_apprentice'` (`apprentice_oh` once), text `lab_apprentice`, at the bottom centre with the tail down.

`VoiceService` already cuts the previous voice before it starts a new one, and the screen starts the second bubble only after the first has completed, so at most one voice plays at any moment (R8.6). If a voice file fails or the sound is off, the text still types and the sequence goes on (R8.8).

**Lab_Life.** `LabLife` is one widget with **one** `AnimationController` clock (a long loop) and a handful of `CustomPaint` layers, all inside `IgnorePointer` (so every tap and drag reaches the screen and the Top_Bar, R9.9). All positions are picture fractions mapped by `coverPoint` with the current pan alignment, so every item stays on its spot of the picture on all four layouts and moves with the pan (R9.10). `LabLifePlan.make` draws the per-item cycle lengths from the config ranges. Items:

- candle flames: warm radial glow plus a small flame, intensity `0.75 + 0.25 * sin(...)` with a cycle of 0.5 to 2 s each;
- under the cauldron: `blueFlames` small blue flames; above it: `steamPuffs` green puffs that rise and curl for 3 to 6 s and fade out before they vanish;
- the moonbeam: a soft angled light shape at `life.beam.anchor` that shimmers, with 5 to 12 small sparkles inside it;
- every jack-o'-lantern in `life.pumpkins`: a soft orange glow pulsing with a 2 to 4 s cycle;
- 2 to 3 small white ghosts: the intro `ghost_fly` frames (`kGhostFrames`) swapped on the shared clock, drifting on wavy paths, each with its own pause (2 to 10 s) and crossing time (8 to 20 s). If the frames do not decode, the ghost is skipped silently (R9.12);
- two bats hanging head down by the top edge of `bat_hang.webp` (not rotated: the picture is already upside down) at `bat.anchors`, swaying about the hook by `swayDeg` with a `swaySec` cycle. In flight (`batPose`, between `dropAt` and `landAt` of the flight) the picture is swapped to `bat_fly_side.webp` (it faces left; mirrored when the bat flies right) or, while the sideways speed is below `frontBelow` of its top speed (the bat turns towards the viewer), to `bat_fly.webp`; the wing height is scaled between `flapMin` and 1 at `flapHz` flaps per second; on landing it swaps back to `bat_hang.webp` at the anchor. `BatSchedule` plans one drop every 8 to 15 s; the bat turns upright, flaps (scale) along a short loop under the ceiling away from the middle of the room (`bat.loop`, in picture heights) for 3 to 6 s and turns back to hang. A flight is skipped when a bubble is open at the moment it would start (`LabLife.quiet`), so a bat never crosses a bubble; the loops stay at the side of the chandelier, so a bat never crosses the Wizard's face. Skipped silently if the picture fails;
- 2 to 3 jack-o'-lanterns (`hoppers.spots`, about 7% of the picture height) played from the frames `jack_01` to `jack_70` at 12 fps as a ping-pong loop (`pingPongIndex`), each from a random start frame (`jackStartFrames`), decoded in the background and evicted when the lab closes. Each has a soft orange floor glow pulsing with the candle and a shadow that shrinks in the air. `HopSchedule` plans one hop at a time (0.4 to 0.8 s) with 2 to 6 s pauses; `HopPose` gives the squash before the jump, the stretch in the air and the squash on landing. The spots are checked against `LabCfg.wizardArea` (his feet, body and `keepOutMargin`) when the config is read, so a pumpkin is never inside the Wizard's area;
- 10 to 20 magical sparkles that drift for 3 to 8 s and fade in and out.

The parser keeps the sum of all animated items at 60 or fewer (R9.11). When the lab route is covered or popped, the screen's `TickerMode` stops the clock, and `dispose` releases it (R9.13). Memory use is small: one 1694x719 picture, one Wizard sprite, 30 ghost frames that are already decoded for the intro and are evicted in `dispose`.

**Leaving.** There is no new Back control (R7.7 allows only the Top_Bar). The player leaves through the browser or system back, as in the Yaga hut; nothing navigates by itself (R7.8).

### Crossroads re-entry

`CrossroadsScreen._openRoute` becomes:

```dart
final result = await back;
final yagaExit = result is RoadExit ? result : null;
final wizardExit = result is WizardExit ? result : null;
...rebuild PathChoice as today...
if (yagaExit != null) { await _runReturn(yagaExit); }
else if (wizardExit != null) { await _runWizardReturn(wizardExit); }
else { _unlock(); }
```

`_runWizardReturn(exit)`:

1. `_paths = PathChoice()..unlock()..holdForHelpers()` (ambient life stays on, no story replay, taps are ignored while a bubble talks, R11.6).
2. `plan = WizardReturnPlan.make(_random, exit, WizardRoadConfig.lastGood)`. With a helper and a line: `await _sayText(plan.helper, plan.line)`. The speakers `dragon_road` and `keeper_road` already carry voice, colour and face. With no config or no line: no bubble (R11.5).
3. `_paths.openShortcut(target: PathChoice.wizard)`, `_glowId = 'glow_wizard'`, `_glow.forward(from: 0)` and **no reverse**, so the glow stays until the tap or until the crossroads is left (R11.3).
4. A tap on the Wizard sign returns `PathTapResult.openedShortcut`; `_onSignTap` checks the id: for `path_wizard` it calls `_openRoute(null, id, args: const WizardRoadArgs(startAtStarSpace: true))` with no light path and no clip; for `path_yaga` it keeps the old call with `YagaRoadArgs`.

`PathChoice` change:

```dart
String _shortcutTarget = yaga;
void openShortcut({bool yagaOnly = false, String target = yaga});
// tap(): in waiting with the shortcut open:
//   id == _shortcutTarget -> leaving, routesStarted++, openedShortcut
//   else if _yagaOnly -> ignored
//   else the old behaviour (light path for the other sign, centre pumpkin)
```

With the default target nothing changes for the Yaga return. For the Wizard return the Baba Yaga sign and the centre pumpkin keep working as before, which keeps R11.7 ("every other case unchanged"). While the helper talks the phase is `helping` and every tap is `ignored`, so the glow is off and the Wizard sign does nothing (R11.6).

### Layout and anchors

`sceneLayoutFor(w / h)` picks the layout for the footprints, the gate layout and the lab Wizard bubble side. Tower items sit on the picture through `CoverMapper`; lab and hut items sit on their wide pictures through `coverPoint`; star-space items are placed by screen fractions and sizes derived from the screen height, with fixed pixel sizes only for the controls (hold area, candle, top bar), which are never below 44 px. Nothing is stretched: every picture is scaled by one factor (`BoxFit.cover` or a uniform scale). The Top_Bar is `TopBar(bookButton: BookButton())`, the last child of the stack, inside the safe area (R13.3, R13.4). No game control sits at the bottom except the hint text and the player's bubble.

## Open decisions for the author

1. **Lab auto-pan timing (R7.5 vs R8):** the lab shows the Wizard on the rug in the middle of a wide picture. On a portrait phone the screen shows about 40% of the picture width. If the pan starts at once, the Wizard and his bubble drift away while he talks. The design therefore starts the automatic pan after the two bubbles are done (`lab.pan.startAfterGreeting: true`). Say if the pan must run from the first second; then the bubble follows the Wizard and may leave the screen.
2. **`academy_chimes` is 34 seconds long** and plays once as the star space opens. The single audio channel has no fade. The design cuts it after `starSpace.chimesPlayMs` (8 s) or when the next sound starts. Tell me if you want it to run on or be cut earlier.
3. **R3.10 (missing mist image):** the Tower_Mist is code-drawn, so there is no image to miss. The design adds an optional `tower.mist.image` (empty by default) so the placeholder path of R3.10 exists if you later draw a mist picture.
4. **Sound cut at the Apprentice line:** `veil_shimmer` (2.6 s) is cut by `apprentice_oh` about 1.1 s after the right card, because R3.4 does not allow a delay before the bubble.
5. **R12.5 hit sound:** the thump of the old kick is gone; `bam.mp3` (0.9 s, a wooden bonk and a springy boing) plays once when frame 37 appears.
6. **Hint bubble length:** "Hold until 100%!" uses the shared `BubbleStage`, so it stays at least 5 s unless closed with the cross or when the next hold starts.
7. **Which way the swing faces:** `yaga_swing_*` faces right, as `flipX` used to assume; the flip switch is gone. The spoon head in frame 37 looks to be nearer to `[0.92, 0.39]` than to the configured `bamAnchor` `[0.75, 0.52]`; the author can change it in the JSON.
8. **Wizard sign while a helper talks:** all signs ignore taps, as on the Yaga return.
9. **Leaving the lab:** the Top_Bar has no Back button, and R7.7 forbids another control, so the player leaves with the browser or system back, as in the Yaga hut.
10. **Lab and tower anchors** in the JSON are starting guesses; the candle, pumpkin, cauldron and moonbeam spots must be set by the author from the real picture.

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

Reflection: the criteria on `RoundLogic` were merged into a few state-machine invariants (hold, release/cancel, timeout, terminal phases, points) instead of one property per criterion. The three "plan" classes of the lab share one shape of property (every drawn value is inside its configured range). The config criteria (1.3, 1.8, 14.1 to 14.7) became four properties: round trip, offending fields named, not JSON, text fidelity. Criteria about looks, sounds, timings of animations and layout in the widget tree are covered by example widget tests and are listed in the Testing Strategy, not here.

### Property 1: The Right_Window is uniform over Rounds

*For any* seed, a `RoundLogic` that starts 3,000 Rounds picks each of the three gates between 28% and 39% of the time, and every gate is the Right_Window at least once in every window of 100 consecutive Rounds. This is checked over at least 20 different seeds.

**Validates: Requirements 4.8, 15.5**

### Property 2: Each Round has exactly one Right_Window, chosen independently

*For any* seed and *for any* sequence of `startRound`, `press`, `tick`, `release`, `cancelHold` and `timeout` events, whenever the phase is `running`, `rightGate` is non-null and is exactly one of the three gates. *For any* seed, over 3,000 Rounds that are started by `timeout()` as well as by `startRound()`, the share of Rounds whose Right_Window equals the previous Round's Right_Window is between 28% and 39%, so the choice never depends on the previous Round.

**Validates: Requirements 4.8, 4.9, 6.3**

### Property 3: Hold progress follows time in steps

*For any* configured `holdTimeMs` and `percentStep` that divides 100, *for any* gate and *for any* sequence of non-negative `dtMs` values fed to `tick` after a successful `press`, the percent after each call equals `min(100, floor(totalMs / stepMs) * percentStep)`, is a multiple of `percentStep` between 0 and 100, never decreases while the hold continues, and reaches 100 exactly when `totalMs >= holdTimeMs`. A `press` on another gate while one is held returns false and leaves `held` and the percent unchanged. A press on a free gate while the Round is running starts a hold at 0.

**Validates: Requirements 5.2, 5.3, 5.5, 5.6**

### Property 4: Release and cancel reset the hold and nothing else

*For any* state of a running Round with a hold below 100, `release()` and `cancelHold()` both produce the same state: `held == null`, percent 0, phase still `running`, same `rightGate`, same score, same `roundsStarted` and `roundsCompleted`. After either, a `press` on any gate succeeds and starts at 0.

**Validates: Requirements 5.7, 5.8, 5.9**

### Property 5: Timeout reshuffles and never costs points

*For any* running Round, with or without a hold, `timeout()` leaves `held == null` and percent 0, keeps the phase `running`, draws a Right_Window (non-null), increments `roundsStarted` and `timeouts`, and leaves the score and `roundsCompleted` unchanged.

**Validates: Requirements 5.11, 6.3, 6.4, 6.6**

### Property 6: A finished Round is closed

*For any* seed and *for any* sequence of `press`, `tick`, `release`, `cancelHold` and `timeout` events issued after a hold reached 100, the phase stays `opened` (right gate) or `wrongOutcome` (wrong gate), `held` and the percent are unchanged, no further deduction happens, and `roundsCompleted` stays 1. A right gate never changes the score.

**Validates: Requirements 5.10, 10.6**

### Property 7: A wrong hold costs exactly one point and never goes below zero

*For any* starting score `s >= 0`, a wrong hold that reaches 100 takes `min(1, s)` points exactly once (`lastDeducted == min(1, s)`). *For any* series of 1 to 50 wrong windows, each on its own `RoundLogic` sharing one ledger, the score is at least 0 after every step and the final score equals `max(0, s - n)`.

**Validates: Requirements 10.2, 10.3, 10.4**

### Property 8: The wrong outcome is drawn once and is fair

*For any* wrong hold, `chooseOutcome()` called any number of times returns the same value and `outcomeDraws` is 1. Over 400 seeded draws (one per `RoundLogic`), each of `crossroads` and `yaga` occurs in 40% to 60% of the draws.

**Validates: Requirements 10.5**

### Property 9: Light and glow only grow with the percent

*For any* `base < peak` and *for any* percents `p <= q` in 0..100, `gateBrightness(p) <= gateBrightness(q)`, `gateBrightness(0) == base`, `gateBrightness(100) == peak`, and the same holds for `holdGlowRadius` between `minR` and `maxR`.

**Validates: Requirements 5.4**

### Property 10: The tower spell choice

*For any* seed, `TowerSpellChoice.order` is a permutation of the four cards with exactly one right card. *For any* sequence of taps and `wobbleEnded` events: a wrong tap while nothing wobbles returns `wrongWobble` and sets `wobbling`; every tap while a card wobbles, or after the right card was tapped, returns `ignored`; `wobbleEnded` clears the wobble; the right card returns `right` at most once; and no tap can change points (the class has no ledger).

**Validates: Requirements 2.6, 2.8, 2.9, 3.1**

### Property 11: The star layout always fits

*For any* screen size with an aspect ratio from 9:19.5 to 19.5:9 and a height from 320 to 1200 logical pixels (including 360x640 and 1280x800), `StarLayout.compute` returns three gate rects, three word rects, a hint rect and a candle rect that are all inside the screen, below the top inset, pairwise non-overlapping, with every hold area at least 44 x 44.

**Validates: Requirements 4.10, 5.1**

### Property 12: Configuration round trip

*For any* valid `WizardRoadConfig` (generated by drawing every field inside its rule from `kWizardRules`, with texts made of arbitrary printable characters including dashes, `…`, quotes and `‹ ›`), `parse(config.toJsonString())` returns no issues and a config equal to the original in every field, with the same list items in the same order. A successful parse replaces `lastGood`.

**Validates: Requirements 1.8, 14.1, 14.4, 14.5, 14.6**

### Property 13: Every offending field is named

*For any* valid configuration JSON and *for any* non-empty subset of its required fields that is removed or replaced by an out-of-range or wrong-typed value, `parse` returns no config, and its issues name exactly those fields, each as `missing` for a removed field and `invalid` for a bad value. The static `lastGood` is the same object before and after.

**Validates: Requirements 1.3, 14.2**

### Property 14: Unreadable content is reported as such

*For any* string that is not well-formed JSON, `parse` returns no config and exactly one issue of kind `notJson`, and `lastGood` is unchanged.

**Validates: Requirements 14.3**

### Property 15: Text fidelity and the TODO marker

*For any* valid configuration and *for any* subset of text keys that is removed, `parse` still returns a config; each removed key reads exactly `TODO: text from author`; every other text is returned character for character (no trimming, shortening or rewording); and `WizardRoadTexts.resolve` returns the same strings.

**Validates: Requirements 14.6, 14.7**

### Property 16: The crossroads helper and line

*For any* seed and *for any* exit (`wrongGate` or `yagaKick`) with lines in the config, `WizardReturnPlan.make` returns a helper that is `dragon_road` or `keeper_road` and a line that belongs to the lines of that exit; over 600 seeded draws both helpers and every line occur. *For any* config with no lines for the exit it returns no helper and no line.

**Validates: Requirements 11.2, 11.5, 12.9**

### Property 17: The Wizard sign shortcut

*For any* sequence of taps on `path_yaga`, `path_wizard` and `path_wrong` while `PathChoice` is `helping`, no route is started and `routesStarted == 0`. After `openShortcut(target: wizard)`, the first tap on `path_wizard` returns `openedShortcut` and starts exactly one route and later taps are `ignored`; a tap on `path_yaga` then behaves as in the unchanged flow. With the default target every result is the same as before this feature.

**Validates: Requirements 11.4, 11.6, 11.7, 12.10**

### Property 18: The Yaga_Kick timeline
*For any* seed and any valid `yagaKick` config, `KickTimeline.make` returns the swing, the BAM and the tumble one after the other; the swing ends when the last frame appears (`(count - 1) / fps`), the jolt starts with the hit and stays inside the BAM, there are 3 to 4 flashes inside the BAM, sorted and apart, and `totalMs` is the end of the tumble. `popScale` goes 0, up to 1.2, down to 1, and `burstRayLengths` gives lengths of 0.55 to 1.0 that differ from their neighbours.
**Validates: Requirements 12.5**
### Property 19: The jolt stays inside its amplitude and ends at zero

*For any* `joltMs <= 400`, amplitude, seed and time `ms`, `joltOffset` has both components within the amplitude, and is exactly `Offset.zero` when `ms < 0` or `ms >= joltMs`.

**Validates: Requirements 12.7**

### Property 20: The lab life stays inside its ranges and its budget

*For any* seed and valid lab config, `LabLifePlan.make` returns flame cycles of 0.5 to 2 s, steam rises of 3 to 6 s, 5 to 12 beam sparkles, pumpkin glow cycles of 2 to 4 s, 2 to 3 ghosts with pauses of 2 to 10 s and crossings of 8 to 20 s, two bats dropping one at a time 8 to 15 s apart and flying 3 to 6 s, 2 to 3 pumpkins hopping one at a time with hops of 0.4 to 0.8 s and pauses of 2 to 6 s, a random start frame for every jack clip, a ping-pong loop without a jump, a pose that squashes, stretches and lands, and 10 to 20 air sparkles drifting 3 to 8 s; and `animatedItems` is at most 60.

**Validates: Requirements 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.11**

### Property 21: The lab introduction timeline

*For any* valid `mistInMs`, `wizardFadeMs` and `mistThinMs`, `wizardOpacity` is 0 before the mist is up, non-decreasing, and 1 from the end of the fade; `mistOpacity` is positive within `mistInMs`, non-increasing after `bubbleStartMs`, and 0 at `endMs`; and `bubbleStartMs` is the first moment at which `wizardOpacity` is 1.

**Validates: Requirements 8.1, 8.2, 8.3, 8.4**

### Property 22: The lab pan stays between its stops

*For any* stops `a`, `b` in 0..1, any `speedPerSec > 0`, any `pauseMs >= 0` and any time `ms`, `LabPan.positionAt(ms)` lies between `a` and `b`, changes continuously, and never moves faster than `speedPerSec`. *For any* sequence of drag deltas the clamped view position stays in 0..1 and keeps its value after the drag ends.

**Validates: Requirements 7.4, 7.5**

### Property 23: Anchors stay on the picture

*For any* screen size, any picture aspect ratio and any alignment, the scale used by the cover mapping is one factor for both axes and covers the screen in both dimensions, and mapping a picture fraction to the screen and back returns the same fraction.

**Validates: Requirements 9.10, 13.1, 13.2**

### Property 24: Bats drop one at a time
*For any* seed and valid lab config, `BatSchedule` plans flights of 3 to 6 s, the first one 8 to 15 s after the start and each later one 8 to 15 s after the end of the one before, so two bats never fly together; `activeAt` agrees with the list.
**Validates: Requirements 9.6**
### Property 25: Pumpkins hop one at a time
*For any* seed and valid lab config, `HopSchedule` plans hops of 0.4 to 0.8 s, each 2 to 6 s after the end of the one before (the first 2 to 6 s after the start), never the same pumpkin twice in a row when there are several.
**Validates: Requirements 9.7**
### Property 26: The hop pose squashes, stretches and lands
*For any* `t` in 0..1, `HopPose.at` is squashed (height at most 1, no lift) in the first and last fifth, stretched in the air in the middle, and at rest outside 0..1.
**Validates: Requirements 9.7**
### Property 27: The jack clip loops without a jump
*For any* frame count and start step, `pingPongIndex` stays inside 0..count-1 and two neighbouring steps differ by at most one frame, also where the loop turns.
**Validates: Requirements 9.7**
### Property 28: The burst pops 0, 1.2, 1
*For any* `popMs`, `popScale` is 0 at the hit, rises to 1.2 and settles at 1 by `popMs`, and stays 1 after.
**Validates: Requirements 12.5**
### Property 29: The rays differ in length
*For any* seed and ray count, `burstRayLengths` gives lengths of 0.55 to 1.0, neighbours differ, most lengths are different, and the same seed gives the same star.
**Validates: Requirements 12.5**
### Property 30: Baba Yaga happens at most once per Trip
*For any* series of 1 to 12 wrong gates on one `YagaTrip`, the Yaga outcome appears at most once and every wrong gate after it goes to the crossroads; `reset` starts a new Trip. On fresh Trips the split stays about 50/50.
**Validates: Requirements 10.5, 10.5a**

## Error Handling

| Failure | Behaviour |
|---|---|
| `wizard_road.json` missing, not JSON, a required field missing or out of range | `WizardRoadScreen` shows the short loading state, then within 2 s calls `Navigator.pop` (back to the crossroads). Nothing half-built is shown. The saved score and journal are not touched, and `lastGood` is not replaced. Every issue is logged with `debugPrint` as `field: kind`. `WizardLabScreen` opened without a usable config (for example by the debug jump) shows a dark room with the Top_Bar only and does not crash. |
| A text key missing | The visible marker `TODO: text from author` is shown; the screen runs on. Text is never invented. |
| `wizard_road_bg`, `wizard_greet`, `wizard_lab_inside`, `yaga_hut_inside`, `yaga_swing_NN`, `jack_NN` fails to decode | `Image.asset(errorBuilder:)` shows a `PlaceholderWidget` labelled with the file name at the item's configured position and size (for the lab backdrop: one placeholder filling the area, Top_Bar kept, no navigation). The story goes on with the same order and timings. No yellow square. |
| `ghost_fly` frames do not decode | That ghost is skipped; the rest of the Lab_Life keeps running; the player sees no error. |
| A sound or a voice file fails | `AudioService` and `VoiceService` catch and log. The text still types, the timers go on, the sequence continues. |
| Sound off | `RoadSfx.play` is a no-op, `VoiceService.speak` is a no-op, the stage timers keep their order and pacing. Turning the sound off stops everything started within 200 ms (`RoadSfx` listener). |
| Lab pictures not decoded when the right gate opens | A loading indicator waits at most `preloadMaxMs`, then the lab opens anyway with its own placeholders. |
| Finger leaves the window or the pointer is cancelled | Treated as a release: percent 0, glow fades, hint bubble, Round and timer go on. |
| Timeout while a hold is running | `RoundLogic.timeout()` cancels the hold; later pointer events of that touch are ignored because `held` is null. |
| Points are 0 at a wrong gate | `deduct` returns 0, no `-N` animation, the Wrong_Outcome still runs. |
| Hint or percent text does not fit (long translation) | The hint block is limited to 80% of the width and wraps; the candle keeps its place under it; `StarLayout` computes the hint height from the real text. |
| Screen left in the middle (back button) | `dispose` cancels the timers, tickers and controllers, completes pending bubble futures, calls `RoadSfx.stopAll()` and `VoiceService.stop`, evicts the ghost frames the lab loaded, and every async continuation checks `mounted` first. |
| No translation (offline) | The existing `Text` / `BubbleStage` path stays English. |
| A second visit to Baba Yaga's on one Trip | `YagaTrip` (reset at the lab and at the title screen) makes `RoundLogic.chooseOutcome` return the crossroads outcome after the first hut. |
| Double entry into the star space or a second Yaga_Kick | Bool guards (`_starSpaceEntered`, `_kickStarted`) make later calls return at once. |

## Testing Strategy

**Why property tests apply:** `RoundLogic`, `TowerSpellChoice`, `StarLayout`, the lab and kick plans, `WizardReturnPlan`, the config parser and printer, the text resolver and `PathChoice` are pure Dart with large input spaces. The screens, painters, fades and sounds are UI and get example widget tests, not property tests.

**Library:** no new package (the workspace rules forbid one). The properties use the project's own `propTest` and `Gen` from `test/helpers/prop_test.dart` (seeded `Random`; a failing iteration prints the iteration index and the seed, which meets R15.10). Each property is **one** `propTest` with `iterations: 100` or more (Property 1 uses 20 seeds of 3,000 Rounds; Property 8 draws 400 outcomes; Property 16 draws 600). Each test starts with a comment `// Feature: wizard-road, Property N: <text>`.

| File | Covers |
|---|---|
| `test/game/round_logic_prop_test.dart` | P1 to P9 |
| `test/game/tower_spell_choice_prop_test.dart` | P10 |
| `test/game/star_layout_prop_test.dart` | P11 |
| `test/data/wizard_road_config_prop_test.dart` | P12 to P15 |
| `test/game/wizard_return_plan_prop_test.dart` | P16 |
| `test/game/path_choice_wizard_shortcut_prop_test.dart` | P17 (the existing `path_choice_prop_test.dart` and `path_choice_shortcut_prop_test.dart` stay unchanged and must stay green) |
| `test/game/kick_plan_prop_test.dart` | P18, P19 |
| `test/game/lab_plans_prop_test.dart` | P20, P21, P22 |
| `test/game/cover_mapping_prop_test.dart` | P23 |
| `test/helpers/wizard_config_gen.dart` | The valid-config generator and the field mutator, both driven by `kWizardRules`, so a range is written once |

**Generators.** `RoundLogic` event sequences are lists of `press(gate)`, `tick(dt)` with `dt` from 0 to 700 ms, `release`, `cancelHold`, `timeout`, `startRound`, drawn with `Gen`. Screen sizes for P11 and P23 are drawn from the supported aspect range. Valid configs for P12 to P15 start from the real `wizard_road.json` and redraw every numeric leaf inside its rule, every colour and every text.

**Widget tests (examples),** in the style of `test/widgets/yaga_road_ropes_test.dart` (own `MaterialApp` with `onGenerateRoute`, silent `VoiceBackend`, fake `RoadSfx`, injected seeded `Random`, injected `WizardRoadConfig`, `MemoryLedger`, `tester.binding.setSurfaceSize`). A new `test/helpers/wizard_rig.dart` mirrors `road_rig.dart` (load config, pump the screen at a size, record played sounds).

1. `test/widgets/wizard_road_tower_test.dart` (R15.1): tower fade-in, bubble, four cards in a shuffled order with the four exact texts; a wrong card wobbles for 600 ms, keeps all four on screen, plays `spell_wrong` once, and the score is unchanged; taps during the wobble do nothing; the right card leads to flash, mist, Apprentice bubble, footprints, camera slide and **exactly three** gate windows in the star space.
2. `test/widgets/wizard_road_gates_test.dart` (R15.2, R15.3): hold the Right_Window with `tester.startGesture` for 2.0 s -> the lab opens, shows an `Image` of `wizard_lab_inside.webp`, zero `PlaceholderWidget`. Hold any gate for 1.0 s (50%), release -> the percent is 0, the text "Hold until 100%!" is shown, the candle still counts, no outcome screen appears. Also: the percent counter shows steps of 10; a second finger on another gate does nothing; moving the pointer off the gate cancels; timeout reshuffles; sizes of hold areas at 1280x800 and 360x640.
3. `test/widgets/wizard_road_outcomes_test.dart` (R15.4): a `forcedOutcome: GateOutcome.yaga` on a wrong gate -> hut picture, Baba Yaga walks in, line, kick once, then the crossroads with the Wizard sign glowing and **no other screen of the flow on the navigation stack** (`Navigator` stack check). The crossroads outcome: one helper bubble with one of the three lines, the sign glows after the bubble, tapping it opens the star space directly (`startAtStarSpace`). A wrong gate at 0 points leaves 0 and still runs the outcome.
4. `test/widgets/wizard_lab_test.dart`: picture, mist then Wizard fade, two bubbles in order with the recording voice backend (`voice_wizard` once, then `apprentice_oh` once, never two at the same time), drag clamps at both edges, hint text, auto-pan only below aspect 1.0 and stopped by the first drag, Top_Bar only, no automatic navigation after 60 s, taps pass through the life layer, `wizard_lab_inside.webp` missing -> one placeholder and the screen stays, bubble rect never overlaps the sprite rect at the four layouts.
5. `test/widgets/wizard_no_placeholder_test.dart`: no file under `lib/` or `test/` contains `WizardPlaceholderScreen`; `pubspec.yaml` lists `assets/images/wizard_road/`; no Cyrillic (U+0400 to U+04FF) in `lib/`, `assets/data/`, `devpost/`, `.kiro/specs/wizard-road/`; the SDK constraint is `>=3.1.5 <4.0.0`; no package was added to `pubspec.yaml`; the two screens contain none of the file names or texts of the config as string literals.
6. `test/widgets/wizard_debug_jump_test.dart`: `debug_jump_wizard_road` opens the star space; `debug_jump_wizard_lab` opens the lab.
7. `test/widgets/wizard_config_failure_test.dart`: a failing config leads back to the previous route within 2 s without a scene and with the saved score unchanged.

**Smoke:** `flutter analyze` must report 0 issues and `flutter test` 0 failures (R15.11). The Yaga tests (`yaga_*`) and the path choice tests must stay green without edits, which proves R1.13 and R11.7.

**Not verifiable by tests, for the author's eyes:** how the Tower_Mist covers the Wizard in the picture, the look of the star sky and the gate light, the crack of the wrong window, the cartoon kick, the Lab_Life, the real positions of the lab anchors, and the 30 fps target in Chrome on the 2014 laptop. I have not run the app or read the lab picture, so these values in the JSON are untested starting points.
