# Design: storeroom-bubbles-polish

| Area | File |
|---|---|
| Storeroom data (items, needed set, texts) | `assets/data/storeroom.json` |
| Storeroom logic (pure Dart) | `lib/game/storeroom_state.dart` |
| Storeroom window + satchel card badge | `lib/widgets/storeroom_window.dart`, `lib/widgets/artifacts_page.dart` |
| Academy Continue rule | `lib/screens/academy_screen.dart`, `lib/widgets/book_overlay.dart` |
| Bubble timing + layout engine (pure Dart) | `lib/game/bubble_layout.dart` |
| Frosted bubbles | `lib/widgets/story_bubble.dart` (`BubbleStage`) |
| Speaker rims, keep-out sizes | `assets/data/scenes/intro_speakers.json` |
| Pauses | `assets/data/crossroads_story.json` (`pauses_ms`) |
| Wick anchors (data) + mapping | `assets/data/image_anchors.json`, `lib/data/image_anchors.dart`, `tool/measure_wick.py` |
| Flame, candle timer, lighting | `lib/widgets/flame.dart`, `candle_timer.dart`, `intro_screen.dart` |
| Plaques collapsing | `lib/widgets/spell_plaques.dart` |
| Scroll panel placement | `lib/widgets/spell_help.dart` |
| Yaga flight step | `lib/game/frame_cache.dart`, `intro_screen.dart` |
| Points | `lib/widgets/points_float.dart` |

## Storeroom

`StoreroomState` (ChangeNotifier, no widgets) loads `storeroom.json`: title, line, hint, `items` (`id`, `label`, `image`, `start_in_satchel`) and `needed` (ids for the step `crossroads`). It keeps the ids in the satchel.

- `toggle(id)` puts the item in or takes it out and returns `added`, `removed` or `unknown`. Adding then removing the same item restores the exact earlier set.
- `isCorrect` is true when the set in the satchel equals `needed`. `canContinue == isCorrect`.
- `lastAddedWrong` lets the window play the giggle only when a not-needed item goes in.
- When `isCorrect` turns true, `ArtifactsState.collectAllGathered()` runs (spell and candle become real satchel items).

The Academy listens to `StoreroomState` instead of `ArtifactsState.canContinue`. Continue visibility follows `canContinue` live. `BookOverlay` marks the Academy completed on close only if `canContinue`. A returning visit calls `StoreroomState.solve()` (sets the needed items) so Continue is visible at once.

## Window and card

On the Artifacts page, while `gatherMode`, the satchel card gets a badge (green check or red cross) and under it the hint when wrong. Tapping it opens `StoreroomWindow` through `showGeneralDialog` above the book. The window: title, line, a pool of the items not in the satchel, the satchel picture with its contents as small tappable thumbnails, the badge and hint. Tile positions are read from `GlobalKey`s; one 700 ms controller moves a flying copy along a quadratic arc and plays a `SparkleBurst` on landing. Taking an item out flies it back to the pool. The state changes at the landing point (as in the old gathering), so a double tap on the same item cannot toggle twice during a flight (one flight at a time). The giggle plays through `AudioService` (respects the sound toggle).

Out of the satchel the old container view (contents list) stays for `gatherMode == false`.

## Bubbles

Pure functions in `bubble_layout.dart`:

- `bubbleDisplayMs(String text)` = `max(5000, 2000 + 60 * letters)`.
- `layoutBubbles(screen, safeTop, specs, avoid)` where each spec has an id, anchor point (screen coordinates), preferred side (`left`, `right`, `above`, `player`), wanted size and a keep-out rect (the speaker's face). Bubbles are placed oldest first; each new one gets the preferred spot, tried in the order preferred side, other sides, above/below; a candidate is rejected if it leaves the screen (below the top bar), overlaps a placed bubble, the keep-out rects, or an `avoid` rect (plaques, candle). If nothing fits it is retried narrower (down to 220 px); if it still fails the oldest bubble becomes a chip. The result is deterministic, so it is property-tested: no two rects overlap, no rect covers any keep-out, all inside the screen.

`BubbleStage` is one widget that owns the list of live bubbles, calls `layoutBubbles` on every build and moves each bubble with `AnimatedPositioned` (250 ms) so older bubbles glide aside. Each bubble paints one `Path` (rounded body + tail to the anchor): `ClipPath` + `BackdropFilter(blur 10)` + translucent white fill, then the rim stroke in the speaker colour. The player's bubble has the tail pointing down and a small glowing book emblem (circle with the book icon and a soft gold shadow). Text is light silver (`HexColors`). Pages: `paginateText` as now, max 2 sentences by limiting lines to 3 in landscape and 4 on phones. A per-page timer (`bubbleDisplayMs`) goes on to the next page and closes after the last. Tap handling as before. The intro keeps `_say()` (one at a time through `await`) but passes bubbles to `BubbleStage` as a list, so hint bubbles during the spell can coexist later. The phone strip and `_Badge` are removed.

Speaker data: `intro_speakers.json` gets `face` (width and height as a fraction of screen height, centred on the anchor) and brighter rim colours. The player has no face rect.

## Pacing

`StoryData.pauseMs(key)` reads `pauses_ms`: `after_ripples`, `before_candle`, `after_spell`, `before_notice`, `after_notice` (all 1000). The intro uses `_pause(key)` which waits and checks `_go`.

## Wick anchors

`image_anchors.json` stores for `hands_candle` and `candle`: image pixel size and the wick tip as pixel position, measured by `tool/measure_wick.py` (topmost opaque row of the image). `ImageAnchors.place(anchor, box)` returns the wick offset inside a box using the `BoxFit.contain` rect of the image (scale = min(w/iw, h/ih), centred), so a differently shaped box still lands on the tip. `Flame` stays bottom-centre = wick tip; callers position it at the mapped point with no extra offsets.

`CandleTimer`: the wax is squashed about `waxBottom` by `f`, so the tip is at `waxBottom - (waxBottom - tipY) * f`, with `tipY` from the data.

Lighting: `_flash` (600 ms) drives both a small `SparkleBurst` at the wick and the flame scale `easeOut(t)` with the scale pivot at the flame base (wick tip).

## Plaques

Each plaque is wrapped in `_PlaqueSlot`. When `done` becomes true it plays the existing fly-up and fade (650 ms), then a `SizeTransition` collapses its height (300 ms) so the neighbours slide together; afterwards it builds as `SizedBox.shrink`. A new attempt (`restart`) rebuilds fresh slots. Columns collapse independently.

`scrollPanelRect(size, safeTop, candleReserve)` (pure): image side = `max(w, h)`, safe width = 0.4 × side. If `(w - safeWidth)/2 >= 260` the panel is at the left side, below the top bar, width up to 340. Otherwise it covers the plaque area: from 50% of the height down to above the candle, full width minus margins. It never starts above 50% of the height in that case.

## Baba Yaga flies by

New `IntroStep.yagaFly` between `hands` and `tablecloth`. `kYagaFlyFrames = numberedFrames(crossroads, 'yaga_fly', 42)` preloaded during the hands step (the cloth preload stays). The step shows `CoverFrames` at 6 fps (7 s, frames are full opaque sky), fades in and out over 300 ms with the existing fade controller, plays `laugh_witch_cackle` at the start, evicts the frames when done.

## Points

`PointsFloat` becomes a screen-wide overlay: text 44 px, golden with a dark outline and shadow, starts at centre-top (just below the top bar), rises about 70 px and fades over 2 s. It is moved from the book button into the top-level stack of the screens that show the book button (the Academy top bar and the intro) as one `Positioned.fill` widget.

## Tests

`test/game/storeroom_state_prop_test.dart`, `test/game/bubble_layout_prop_test.dart`, `test/data/image_anchors_test.dart`, `test/widgets/spell_help_layout_test.dart` use the existing `propTest` helper. Old tests stay.
