# Requirements: Pause, Continue, short revisits

## Why
The author plays to find mistakes. She must be able to stop the game at any
moment (screenshot, dictate), quit and come back to the same place. The game
remembers what was done, but not where the player is nor how many times a
place was visited.

## A. Pause button
1. A pause button is in `TopBar` on every screen that has a TopBar.
2. Tap: all animations, music and voices, and all game timers stop. Nothing
   advances while paused.
3. A light dark veil with a big resume button (play icon) sits in the middle.
   The scene stays visible. Taps on the scene do nothing.
4. Resume: everything continues from the same moment; timers keep the time
   they had left.
5. App to background (`paused`/`inactive`/`hidden`) pauses the same way and
   saves the place.

## B. Save the place, "Continue"
1. `PlaceStore` (key `last_place`) keeps the last scene route and its args.
   Saved when a scene opens and after every finished step.
2. The title screen shows "Continue" above "Play" when a place is saved. It
   opens that scene with the crossroads under it. No Academy, intro or road.
3. Inside the scene the existing saved state is used (hut: KitchenStore,
   lab: FinaleProgress); both are loaded before the scene builds.
4. "Play again" (`resetAll`) forgets `last_place` and the visit counters.
5. Debug only: a "Keep progress" switch on the title (prefs, default ON).
   ON: nothing is erased at start. OFF: erase as before. Release never erases.

## C. Visits and short revisits
1. `VisitStore` (saved) counts `yaga_hut_visits`, `wizard_lab_visits`,
   `wrong_rope_pulls_total`, `wizard_road_trips` (and `yaga_kicks_total`).
2. Hut, visit 2+: not finished: one `revisit_progress` line, then the saved
   step continues. Finished: one `revisit_done` line, the arrow to the door.
   Lines come in list order, wrapping; never the same line twice in a row.
3. Wizard road, trip 2+ after the gates were passed once: no stars, gates or
   spell; the tower door, then the laboratory. Finished lab: one
   `revisit_done` line of the Magician. Same order rule.
4. Wrong rope pulls take the Dragon/Leshy lines in order. Same for the helper
   lines after Baba Yaga's kick on the Wizard's road.
5. After the hut is finished the Baba Yaga sign goes straight into the hut.

## Texts
`revisit_progress` / `revisit_done` lists in `yaga_kitchen.json`,
`finale_lab.json`, copied word for word. A missing list: no line.

## Out of scope
Mortar hands, palm gifts, telescope hint, Magician idle texts, lab exit window.
## D. Checkpoints (2 December)
1. WHEN Play or Continue starts a run, THE game SHALL mark itself open (`SessionFlag`, key `game_session_open`). THE exit door and the last scene SHALL take the mark off.
2. IF the mark is still there at the next start (a crash, a closed tab, a power cut), THE title SHALL ask once per launch: "Your last game was interrupted. Continue from the last finished step?". Every step is saved as it is finished, so the run comes back from the last finished step.
3. WHEN Play is pressed and a saved run exists, THE title SHALL ask "Start a new game? Your saved progress will be erased." with Start over (`resetAll`) and Back.
