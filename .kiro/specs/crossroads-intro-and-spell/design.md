# Design: crossroads-intro-and-spell

## Files

| Area | File |
|---|---|
| Story texts (author's, verbatim) | `assets/data/crossroads_story.json` |
| Bubble anchors per speaker | `assets/data/scenes/intro_speakers.json` |
| Final crossroads positions (4 layouts) | `assets/data/scenes/crossroads.json` |
| Loaders | `lib/data/story_data.dart`, `lib/data/scene_data.dart` |
| Spell logic (pure Dart) | `lib/game/spell_game.dart` |
| Attempt number, book flag | `lib/game/spell_progress.dart` |
| Preload / evict helpers, frame lists | `lib/game/frame_cache.dart` |
| Intro state machine | `lib/screens/intro_screen.dart` |
| Final screen | `lib/screens/crossroads_screen.dart` |
| Widgets | `cover_frames`, `intro_effects` (ghost, ripples, veil), `story_bubble`, `candle_timer`, `spell_plaques`, `spell_line_text`, `crossroads_props` |

## Intro as a script

`IntroScreen._run()` is one async script; each step `await`s an animation, a bubble or a preload. `_go` (mounted and not skipped) guards every continuation, so Skip simply flips `_skipped` and navigates.

## Spell game

`SpellGame` holds lines, decoy pool, progress, attempt, candle (ms) and the shuffled `shown` list. `tap(i)` returns `correct`, `wrong` or `ignored`. A plaque is "done" when `order <= progress`, so a wrong tap that steps progress back brings the last line back. `frameIndex = clamp(progress * 8 + 1, 1, 40)`. The screen eases the shown frame toward the target at 8 fps (faster after the candle goes out). The candle is driven by a `Ticker` and a `ValueNotifier`, so only the candle repaints each frame.

## Rendering

- Backdrops are 1:1 and painted with `BoxFit.cover`; anchors map through `CoverMapper` (same cover transform).
- Ripples: a black layer plus a `ClipPath` circle revealing `wake_01`; rings are painted on top.
- Veil: 12 `ClipRect` strips of the old and new picture, each with its own translate, scale-X pleat and white shimmer overlay.
- Hands: `Transform.translate` (rise with `easeOutCubic`, fall with `easeIn`) and `Transform.rotate`.
- Final: `CrossroadsScreen(zoomOut: true)` is pushed with a zero-length transition. It starts on `tablecloth_37`, cross-fades into the backdrop scaled 1.9 → 1.0, then fades the signposts in.

## Memory (old laptop)

Frames are 1024 px, about 4 MB decoded. The image cache limit is raised to 400 MB for the length of the intro and restored on exit. Each step preloads the next one (ghost + wake during the dark; players during the red-moon hold; party during the veil; hands + tablecloth during the cards loop) and evicts frames it no longer needs.

## Book

The spell lives in the Artifacts tab (`ArtifactsPage`, satchel container, heading "The Crossroads Spell"); the Tonight tab shows only the greeting. See `satchel-and-candle`.

## Candle and plaques (updated)

`SpellGame` has `light()`: until it is called, `tick` does nothing and taps are ignored. `IntroStep.candle` comes before `spell`. `CandleTimer` draws `candle.webp` with the wax half squashed toward the holder as it melts, plus the code-drawn `Flame`. `SpellPlaques` lays out in the lower half: two columns around the candle on wide screens, one column with the candle at the right edge on a portrait phone.
