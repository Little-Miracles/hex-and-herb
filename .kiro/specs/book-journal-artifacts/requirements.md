# Requirements: book-journal-artifacts

Restructures the book (Tonight · Artifacts · Recipes), adds the journal with points on the Tonight page, and helps the player during the spell game. All player-facing text is the author's and lives in `assets/data/` (`artifacts.json`, `journal.json`, `crossroads_story.json`). No new art or sounds are created.

## Requirements

1. **Three ribbons.** The book has the tabs "Tonight", "Artifacts", "Recipes". The ribbon "Satchel" is renamed "Artifacts".
2. **Artifacts page.** It shows what the player carries as cards for CONTAINERS and BIG ARTIFACTS, all from `assets/data/artifacts.json` (one entry each for new ones).
   - A container has a picture, a label and its own list of items. For now there is one: the satchel (label "Satchel", `satchel.webp`) holding "Your book", "The Crossroads Spell", "A candle".
   - A big artifact is a single card with a picture and a label (for example a broom later). None exist yet.
   - Tapping a container opens its contents (a back arrow returns to the cards). Tapping "The Crossroads Spell" shows its 5 lines (an item with `"action": "spell_text"`).
   - A container can lose an item only by consuming it (for example a basket of potion ingredients that empties after brewing).
3. **Recipes page.** Only finished recipes; empty for now.
4. **Academy gathering keeps working.** Items lie next to the satchel, tap → fly in → check mark → Continue; now inside the Artifacts ribbon.
5. **Tonight = the journal.** Under the greeting text, journal entries appear automatically, each with a check mark and points; the total ("Score" + number) is at the top of the page.
   - "Walked through the dark forest" — +10, when the footprints part ends.
   - "Reached the magic crossroads" — +10, when the ripples reveal the crossroads.
   - "Task: speak the Crossroads Spell" — no points, when the candle is lit; shown as an open task (empty ring).
   - "Spoke the Crossroads Spell" — +30 on the first try, +20 on the second, +10 on the third or later; when the spell succeeds the task entry becomes done.
   - Every entry is added at most once; the score never goes down.
6. **Points float.** When points are earned, a small "+10" (etc.) floats up near the book button.
7. **Saving.** The journal and score are saved with `shared_preferences` (to be cleared at dawn later, not now).
8. **Help during the spell game.**
   - A round button with the `spell_scroll.webp` picture next to the candle. Tap: the 5 spell lines appear in a parchment panel over the scene (closed with ✕); the candle keeps burning while it is open.
   - After 2 wrong taps in a row the player says (speech bubble) "Hmm… I forgot the words. The spell is in my satchel!" and the scroll button pulses until it is tapped.
   - The candle flame is bigger and brighter, with a soft warm halo and flicker, clearly visible from laptop distance.
9. **Development mode.** In debug builds (`kDebugMode`) all saved progress (academy completed flag, collected artifacts, journal, score) is cleared on every app start, so every run starts at the title → Academy first visit → gathering → intro. Release builds keep the progress.
10. **Tests.** Property tests: the score never goes down; each journal entry is added at most once; the spell entry gives 30/20/10 by attempt; containers never lose items unless consumed. All earlier tests stay green.
11. `flutter analyze` is clean and `flutter test` passes.

## Notes for the author

- The scroll button sits to the right of the candle on wide screens and above the candle on a portrait phone. On very short screens it can touch the lowest plaque.
- On a portrait phone the "forgot the words" bubble is a strip at the bottom (dialogue rules) and covers the plaques until it is closed with ✕; the candle keeps burning.
- The spell panel shows the 5 lines only (no heading).
- If the player skips the intro, no journal points are given for the skipped parts.
- Collected artifacts are now saved too (needed so the debug reset has something to clear).
