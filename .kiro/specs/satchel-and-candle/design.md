# Design: satchel-and-candle

> Updated by `book-journal-artifacts`: names below are the old ones. Now `assets/data/artifacts.json`, `lib/game/artifacts_state.dart` (`ArtifactsState`), `lib/widgets/artifacts_page.dart` (`ArtifactsPage`). The flame is drawn at 26% of the candle size with a halo.

| Area | File |
|---|---|
| Item list + gather line | `assets/data/artifacts.json` (was `satchel_items.json`) |
| Hint / banner texts | `assets/data/crossroads_story.json` (`candle_hint`, `spell_banner`) |
| Satchel logic (pure Dart) | `lib/game/satchel_state.dart` |
| Satchel page, fly-in animation | `lib/widgets/satchel_page.dart` |
| Book tabs | `lib/widgets/book_overlay.dart` |
| Academy Continue rule | `lib/screens/academy_screen.dart` |
| Flame, sparkle, melting candle | `lib/widgets/flame.dart`, `sparkle_burst.dart`, `candle_timer.dart` |
| Candle step | `lib/screens/intro_screen.dart` (`IntroStep.candle`) |
| Lower-half plaques | `lib/widgets/spell_plaques.dart` |

## Satchel

`SatchelState` loads the items once. `collect(id)` is idempotent and returns true only the first time, so an item can never be duplicated. `canContinue` is true when every item marked `gather` is collected. `gatherMode` is true during the Academy's first visit and turned off by Continue.

The Academy listens to `SatchelState`: Continue shows when `canContinue` becomes true. The book overlay marks the Academy completed on close only if `canContinue`. A returning visit calls `collectAllGathered()`.

## Gathering

`SatchelPage` keeps one fixed slot per gatherable item next to the satchel (no jumping). A tap starts one 1.2 s controller: the first 58% moves the item along a quadratic arc and shrinks it; at 58% it is collected and a `SparkleBurst` plays on the satchel.

## Candle

`SpellGame.light()` must be called before ticks or taps have any effect. The intro runs `_lightCandle()` (hands rise with `easeOutCubic`, hint pulses, tap lights the flame at the wick position measured on `hands_candle.webp`, hands lower), then `_runSpell()` calls `light()` and starts the ticker.

`CandleTimer` draws `candle.webp` in two halves: the holder stays, the wax half is squashed toward the holder by the remaining fraction. The flame sits on the moved wick tip.

## Plaques

Lower half: top = max(50% of the height, top bar). Wide screens: 4 plaques left, 3 right, a gap for the candle in the middle. Portrait phone (ratio below 0.65): one column and the candle at the right edge. The area scrolls if a very short screen cannot fit it.
