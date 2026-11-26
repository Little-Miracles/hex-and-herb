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
