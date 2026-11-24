# Requirements: wizard-lab-play

The laboratory was rated "0 out of 10 as a game": the items stand in one strip (three taps) and the telescope has no timer, cost or reaction. Baba Yaga's hut is the model: look for things in the room, mistakes cost points, the host reacts.

## Part A. Items hidden around the laboratory
1. The table strip is gone from the laboratory (the `TablePanel` widget file stays).
2. Every item in `assets/data/finale_lab.json` has a `spot` `[left, top, right, bottom]` in pixels of `wizard_lab_inside.webp` (1694 x 719). Spots are spread over the whole panorama; no two items side by side; a decoy is in another corner than its look-alike.
3. An item is drawn at its spot with `IngredientImage` (same art as before), at least 44 px on screen, and moves with the picture when the player drags.
4. No glow on needed items. A tap takes the item with the rules of `LabGame.take` (right +5 once, wrong -1 once, same wrong lines). A right item flies to the counter chip; its spot stays empty.
5. Hint: 30 s without finding a needed item, one not-found needed item twinkles once (free). The timer follows the pause button.
6. The counter chip (0/3) never covers a Wizard bubble and never overlaps the floating "+5 Found: ..." text.

## Part B. Twin-jar trap
1. Decoy `honey_twin` ("Honey?") looks like the honey jar (`IngredientImage('honey')`) plus a tiny dark skull sticker on the lid, drawn in code. The real honey has nothing extra.
2. The twin stands far from the real honey.
3. First take of the twin: white-green flash (~250 ms), dark smoke puff at the Wizard, short shake, the bang sound; -3 points, ledger key `lab_wrong_honey_twin`, text "Not this one: Honey?".
4. Afterwards the Wizard is drawn with `wizard_sooty.webp` (same foot point and height). The flag `sooty` is saved in the lab state, so a revisit in the same run shows him sooty. "Play again" clears it.
5. His lines are `explosion` in `finale_lab.json`, in order, one per explosion.

## Part C. Telescope as a game
1. A 45 s timer (thin sand-gold ring) runs while the view is open; pause freezes it; closing stops it; reopening starts a new 45 s.
2. Solved in time: today's reward; under 20 s: +5 (`lab_telescope_fast`, "Quick eye!"). Time up: -2 (`lab_telescope_late_<n>`), rings jump to a new start, new 45 s.
3. A ring turned away from its notch so its error grows by 60 degrees since the last line: the Wizard says the next line of `telescope_wrong`, in order, at most one per 5 s.
4. From the second time-up, the ring farther from its notch shows a small arrow for 3 s (free). Arrows are not shown otherwise.
5. The telescope hint line and the goal line are never shown together (the hint wins while the view is open).

## Texts
English only, in `finale_lab.json`: `explosion`, `telescope_wrong`, `telescope_fast`, `telescope_late`. No gendered words for the apprentice.

## 24 November — tasks Part C (by Claude, by hand, after the author's playthrough videos)

Not to be confused with "Part C. Telescope as a game" above: this part is the third day of work on the laboratory.

1. **Pictures instead of drawn spots.** 25 items with their own `image`, in three groups: fruit in a bowl on the middle table (bowl back and front are `props`, drawn behind and in front of the fruit), a row of honey jars on the left table with two skull traps (`honey_skull`, `honey_twin`, −3 each), a row of bottles on the mantel. Every decoy has its own `wrong_*` line. A picture item fills its spot exactly (a 44 px box would cover its neighbours in the bowl and the rows).
2. **Talk order.** `ask_recipe` → the apprentice's line (the camera shows the skeleton at the right edge) → `two_halves` (one line whether Baba Yaga was visited or not) → `table_ask_2` → the book on the desk. After the third find he finishes his remark, says `table_ask` ("Thank you… Jupiter… dusty lens"), and only then the telescope task shows.
3. **Soot and wave.** A right find wipes the soot (screen and `LabGame._sooty = false`); the clean Wizard waves with `wizard_wave_01..25`, played forward and back, 12 fps.
4. **Blasts.** The first blast plays `wizard_sooty_read_01..25` (he reads a smoking book, loops there and back); the second plays `wizard_sooty_smoke_01..25` (he coughs a puff of smoke, once).
5. **Close-ups.** In the lens and telescope views the task sits at the bottom on a parchment card (`ViewTaskCard`).
6. **Stones.** The Wizard explains first (`stones_lost`), then the pumpkins run and the task shows. Three moves (`StoneMove`: peek, chase, dance). A stone is caught on the press itself (`Listener.onPointerDown`), not on tap-up. `stones_give` rewritten; `_stonesDone` runs once. A missed stone costs 1 point.
7. **Vial and door.** The full vial is no longer drawn on the table (it is in the satchel). The door at his finger is grey and not tappable while he talks.
8. **Camera.** A planned way back after a blast or a wave is dropped when the player moves the view (`_camGen`, `_playerMoved`).
