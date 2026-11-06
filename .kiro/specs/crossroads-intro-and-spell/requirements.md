# Requirements: crossroads-intro-and-spell

Rebuild the intro after the Academy into a short story with a real mini-game (the candle spell). The Academy, the book, the globe, the footprints and the owl stay as they are. All player-facing text is the author's and lives only in `assets/data/crossroads_story.json`. No new art or sounds are created.

## Requirements

1. **Order.** The intro runs: darkness (footsteps, footprints, owl, unchanged) → ghost guide → drop and ripples → player speaks → the player lights the candle (see `satchel-and-candle`) → spell game → veil folds → card players → noticed (party, Dragon, Forest Keeper, hands with book) → tablecloth → camera pulls back to the crossroads. The old `ghost_glow` fade-in step is removed.
2. **Ghost guide.** `ghost_fly_01…30` flies in large, makes a small loop and flies away into the footprints' vanishing point, getting smaller (uniform scale + move). Sound `ghost_whoosh`.
3. **Drop and ripples.** A glowing drop falls where the ghost vanished; rings spread from there and each ring clears the dark (growing circular reveal, about 3 s) until `crossroads_wake_01` fills the screen. Sound `drop_ripple`. Drawn in code.
4. **Bubbles follow dialogue.md.** Typed letter by letter, never close by themselves, tap completes then advances, ▶ advances, ✕ closes, at most 2 short sentences, long (translated) text is split into pages by the available space, max about 40% of the screen width beside the speaker, a strip with a speaker badge at the bottom on a portrait phone. One speaker at a time.
5. **Spell game.**
   - 5 spell lines in order plus 2 decoys picked at random from 4 per attempt; the 7 lines are shuffled and shown as large tappable plaques (at least 48 px high).
   - Timer is the lit candle at the bottom (about 35 s): the candle picture melts as time passes and a code-drawn flame flickers. It starts only after the player lit the candle.
   - The 7 plaques sit in the lower half of the screen only, so the waking crossroads stays visible (see `satchel-and-candle`).
   - Correct next line: plaque glows and flies up, `spell_line_N` plays, `crossroads_wake` goes forward 8 frames.
   - Wrong tap (decoy or wrong order): plaque flashes dull and shakes, `spell_wrong` plays, the picture goes back 8 frames (not below frame 01), progress steps back by one, the candle loses 5 s.
   - The spell is in the book's Artifacts tab (Satchel → "The Crossroads Spell"; also behind the scroll button next to the candle, see `book-journal-artifacts`) (the Tonight tab keeps only the greeting); the candle keeps burning while the book is open.
   - Candle out: `candle_out` plays, picture returns to frame 01, everything is reshuffled with a new decoy pair, a new candle starts. No game over. The attempt number is remembered (`SpellProgress.attempts`).
   - Success: frame 40 (red moon) stays for a moment, then the veil.
   - Spell lines and decoys stay English; in other languages the translation shows in small grey text under each line. Everything else is translated as usual.
6. **Veil folds.** About 12 vertical strips slide, pleat and shimmer for about 2.5 s (`veil_shimmer`); `players_cards` shows through and loops (`cards_shuffle` once).
7. **Noticed.** `party` frames play once; Dragon and Forest Keeper speak; `hands_book` rises from the bottom edge (ease, about 1.2 s); the player speaks two bubbles.
8. **Tablecloth.** `hands_book` tilts and slips down; `tablecloth_01…37` plays once at 8 fps; the Forest Keeper speaks.
9. **Final.** The camera pulls back from the tablecloth to the last `players_cards` frame; the left/right path choices stay as before. The empty crossroads backdrop is no longer shown.
10. **No placeholder flash.** Wooden signposts with the existing labels and a softly glowing pumpkin are drawn in code until the author supplies art.
11. **Skip** works at every step and jumps to the final crossroads.
12. **Preload** each step's frames before it starts; a simple spinner shows if frames are late.
13. **Tests.** Property tests for the spell logic: progress always 0..5; a wrong tap never raises it; decoys are 2 distinct lines from the 4; the 7 shown lines hold all 5 spell lines exactly once; frame index = clamp(progress × 8 + 1, 1, 40).
14. `flutter analyze` is clean and `flutter test` passes.

## Not done / open for the author

- **Talk blips (dialogue.md "voice sounds") are not implemented**: no such audio exists and no new sounds may be created. Bubbles are silent for now.
- Speaker portraits for the portrait-phone strip are plain coloured badges (no art).
