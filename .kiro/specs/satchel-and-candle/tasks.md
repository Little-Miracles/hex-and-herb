# Tasks: satchel-and-candle

> Renames and the Artifacts ribbon: see `book-journal-artifacts`.

- [x] 1. Data: `satchel_items.json`, story keys `candle_hint` / `spell_banner`, heading renamed, `assets/images/items/` in pubspec (req 2, 4, 6)
- [x] 2. `SatchelState` with idempotent collect and `canContinue` (req 2, 5)
- [x] 3. `SatchelPage` with item cards, spell text view, fly-in and sparkle (req 2, 3, 5)
- [x] 4. Book: third ribbon, Tonight keeps only the greeting, ▶ to the Satchel (req 1, 4, 5)
- [x] 5. Academy: Continue only when gathered, completion on close only when gathered, returning visit (req 5)
- [x] 6. `Flame`, `SparkleBurst`, melting `CandleTimer` (req 6)
- [x] 7. `SpellGame.light()`; intro candle step with hands, hint, flame, lowering (req 6)
- [x] 8. Plaques in the lower half, banner that fades after 4 s (req 6, 7)
- [x] 9. Property tests: timer, Continue, no duplicates (req 9)
- [x] 10. `flutter analyze`, `flutter test`, `flutter build web --release` (req 10)
- [x] 11. Manual playthrough in Chrome (laptop and phone portrait) by the author
  - Done by the author in her test plays (recorded); issues found there went into later specs and the build log.
