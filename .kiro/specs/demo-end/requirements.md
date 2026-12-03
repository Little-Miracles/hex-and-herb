# Requirements: demo-end

The demo is one run. A finished game must not start again from the title; it
offers what games offer after "The End".

1. **Vault.** The cards earned in the first completed run are kept in a
   persistent set of their own. It is written once, when the last scene opens
   for the first time. Later runs never change it. `resetAll()` and the exit
   door ("Leave without saving") do not remove it.
2. **Title after the demo.** The golden line `title.demo_complete` (smaller),
   then "My treasures" (main button), then "Replay the demo" (smaller, quieter).
   No Play, no Continue. Before the demo the title is as before. Everything is
   in fractions of the screen, both buttons are at least 44 px high, nothing is
   cut at 360x640, 390x844, 844x390 and 1280x800.
3. **My treasures.** The treasures plate over the library picture: the recipe
   and the vault cards, "Save all", "Print all", and one button "Back to
   title". The cross also goes back to the title. An empty vault shows the
   recipe only. Nothing can be bought.
4. **Replay the demo.** The progress is reset like the old Play again, a
   persistent replay flag is set, the carried stars go to 0, and the game plays
   from the start. In a replay the Academy shop is closed:
   - the fan shows every card; vault cards say "Owned ✓", the others are
     dimmed and have no price;
   - the librarian says `shop_closed` instead of the star count;
   - `canTakeCard(..., shopClosed: true)` is false for every card;
   - the visit ends at once with the farewell, then the plate (vault cards,
     `end_question`, "Finish"); the stars of a replay are not carried;
   - "Finish" leads to the last scene and back to the title. The vault is not
     changed.
5. **Texts** are the author's, copied word for word (`dialogue.json`,
   `academy_return.json`, with fallbacks in `dialogue_fallbacks.dart`).
6. **Replay shows "demo" stars (2 Dec).** In a replay (`ReplayMode.on`) the score counter SHALL keep the gold star, show the number in grey and "demo" above it. THE Academy scroll of a replay SHALL end with `replay_note`.
