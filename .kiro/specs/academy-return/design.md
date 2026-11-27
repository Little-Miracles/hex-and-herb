# Design: academy-return

- `lib/screens/academy_return_screen.dart`: phases loading, clip, book, cards. Owns the bubbles (`BubbleStage`, speakers `ghost_librarian` / `ghost_reader`), the idle hand (`IdleHintLayer`, target = the waiting book), the action row (Print, Play again, under the top bar) and the flow.
- `lib/widgets/academy/shelf_game.dart`: the places, plates, the dragged book and the spine; one `Listener` for the drag; a 60 s clock for the bob (every bob period divides 60). `ShelfGame.centreOf` keeps a place inside a narrow screen, where the cover crop hides the shelves.
- `lib/widgets/academy/shelf_signs.dart`: the brass plate and the four signs, drawn in code (drawing.md: gradient, one specular, rim, contact shadow). No `SlotArt`: these are Academy pieces, not finale objects.
- `lib/widgets/academy/card_table.dart`: fan, flight from the deck, 3D turn (`Matrix4` perspective), pick to the middle, Take button. The recipe card is `card_back` with a parchment label in code.
- `lib/game/academy_cards.dart`: pure rules (`chargeFor`, `canTakeCard`, `assignSigns`, `dropResult`, `placeUnder`) and `AcademyCardsStore` (saved in `shared_preferences`, key `academy_cards_taken`, cleared by `resetAll`).
- `lib/data/academy_return_config.dart` reads `assets/data/academy_return.json`.
- `JournalState.award` (stars without a journal line) and `JournalState.spend` (a payment, never below 0) are new.
- `buildCardsPrintHtml` in `print_page.dart`; card pictures are printed by full web address (`Uri.base`), so the page needs no other file.
- Voices: `ghost_librarian` -> `voice_mummy`, `ghost_reader` -> `voice_vampire` in `dialogue.json`.

## Changes of 26 November (evening)
- `lib/widgets/academy/recipe_sheet.dart`: the floating parchment (code-drawn, `SlotArt` slot `recipe_sheet`, picture optional) and its print button. Rubber: sizes from the sheet width (`PanelScale`), the text scrolls inside.
- `card_table.dart` now owns the whole desk: `DeskLayout.of(size, top, cardHeight)` gives the sheet, fan and stack rects (landscape: sheet left, fan middle, stack right; portrait: sheet top left, stack top right, fan below). Taking a card starts a flight (quadratic arc, 0.6 s) and a 0.4 s close of the gap (`_k` interpolates each card's place). The viewer of the stack, the price tags and the Crossroads line live here; text under a large card sits in a `FittedBox`, so it never leaves the screen.
- `academy_cards.dart`: `canTakeCard(card, taken, stars)`; `chargeFor`, `reservedFor` and the recipe flag are gone; `ShelfSign` has no mushroom.
- View: `CoverMapper(size, pan:)` and `CoverFrames(alignment:)` take the view (0 left .. 1 right; 0.5 = the old centred cover). `AcademyReturnScreen` has `_pos`, `_panArrows`, `_arrowStep`, `_arrowDown`, a drag (same code as `yaga_hut_screen.dart`), and glides to `cards.deskView`. `ShelfGame(pan:, dragging:)` and `BubbleStage(pan:)` follow the view; no clamp. The drag does not pan while the book is dragged. On a portrait screen the waiting book stands lower (`book.yPortrait`) so it does not cover the places.
- Flow: right drop, "There...", sheet + gift line, count line, cards deal.
## Changes of 27 November
- `shelf_game.dart`: `_GlowFrame` per place (code-drawn gold frame, breathing opacity) replaces the brass plates and signs; `ShelfGame.frameKey(i)`.
- `academy_return_config.dart`: `deskButtons` (default false) and `withDeskButtons` for tests; `wrongPenalty` default 10, matching the data.
- `treasures_plate.dart`: `spent`, `left`, `starsLeftKey`, `_starsLine()` (left column on one-column plates, right column on two-column plates). The screen passes `left` clamped at 0.
- `academy_return_screen.dart`: `StarBank.instance.keep(score)` when the plate opens and before "Play again"; effects through `AudioService.playLayer`.
- `main.dart`: `Routes.academyReturn` is built with a `PageRouteBuilder` without a transition.
