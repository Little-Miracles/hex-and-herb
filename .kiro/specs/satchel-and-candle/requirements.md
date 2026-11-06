# Requirements: satchel-and-candle

> Updated by `book-journal-artifacts`: the ribbon "Satchel" is now "Artifacts" and the satchel is a container inside it; `satchel_items.json` became `artifacts.json`; `SatchelState`/`SatchelPage` became `ArtifactsState`/`ArtifactsPage`; the candle flame is bigger and brighter; a scroll button helps during the spell game.

The player's satchel, gathering things in the Academy, and lighting the candle at the crossroads. All player-facing text is the author's and lives in `assets/data/` (`satchel_items.json`, `crossroads_story.json`, `academy_texts.json`). No new art or sounds are created.

## Requirements

1. **Three ribbons.** The book has the tabs "Tonight", "Artifacts", "Recipes" (was "Satchel").
2. **Artifacts page.** It shows cards for containers and big artifacts; tapping the satchel container opens the items carried: "Your book", "The Crossroads Spell", "A candle". The data is in `assets/data/artifacts.json` (see `book-journal-artifacts`).
3. **Spell text.** Tapping "The Crossroads Spell" opens its five lines on the page (English, with a small grey translation under each line in other languages).
4. **Rename.** The heading "The spell" is now "The Crossroads Spell". The Tonight page keeps only the greeting text.
5. **Academy: gather your things.**
   - The first time the book is opened, the first page has a ▶ arrow that turns to the Artifacts tab, which shows "Before you go into the forest, take what you will need."
   - "Your book" is already in the satchel, with a check mark.
   - "The Crossroads Spell" and "A candle" lie next to the satchel, gently glowing. Tapping one makes it fly into the satchel (short arc + small sparkle) and it gets a check mark.
   - The Continue button appears only when both are collected, and then stays on the Academy page.
   - Closing the book before both are collected does not finish the Academy.
   - Returning visit: everything is collected and Continue is visible at once.
6. **Crossroads: the player's turn.**
   - After the first player bubble, `hands_candle` rises from the bottom edge (same slide-up as the book hands).
   - A pulsing hint above the candle: "Tap the candle".
   - On tap a code-drawn flame lights on the wick (flicker + small sparkle flash). The timer starts only now.
   - The hands lower out of the frame; the lit candle stays at the bottom of the screen as the timer, bigger than before, melting as time passes (the flame keeps flickering and goes out when time is up).
   - A banner at the top of the plaque area, "Speak the spell in the right order before the candle burns out!", fades after 4 s.
   - The plaques appear only after the candle is lit.
7. **Plaques in the lower half.** The 7 plaques (at least 44 px high, slightly smaller) sit in the lower half of the screen only: two columns around the candle on wide screens, one column on a portrait phone. The upper half shows the crossroads waking up.
8. **Hint during the game.** Book → Artifacts → Satchel → "The Crossroads Spell" shows the lines; the candle keeps burning while the book is open. A scroll button next to the candle also shows them (`book-journal-artifacts`).
9. **Tests.** Property tests: the timer never starts before the candle is tapped; Continue never appears before both items are collected; collecting an item twice never duplicates it. All earlier tests stay green.
10. `flutter analyze` is clean and `flutter test` passes.

## Notes for the author

- You did not say how the Satchel tab opens "after the first page", so I added a ▶ arrow at the bottom of the first page (only while gathering). Say if you prefer another trigger.
- Inside the satchel the check marks show only while gathering in the Academy.
- Lighting the candle has no sound (none exists).
