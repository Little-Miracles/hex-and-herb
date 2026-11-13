# Requirements Document

## Introduction

Baba Yaga's hut, the Wizard's laboratory and the crossroads are beautiful but not yet playable: the player is never told the goal of a room, never shown where to tap, and never told when the room is done. This feature makes every room follow one rule set (goal line, glowing next thing, idle hint, visible "done", tap fallback for every drag) and replaces the old hut gathering and the six items scattered in the laboratory with two short, clear quests.

Scope: `lib/screens/yaga_hut_screen.dart`, `lib/screens/wizard_lab_screen.dart`, `lib/screens/crossroads_screen.dart` and the files they use. Other screens, backgrounds, character pictures and the dialogue style are not changed. Game state lives in `lib/game/` without widgets. Texts, rectangles and timings live in `assets/data/*.json` (the hut in `yaga_kitchen.json`). Every player-facing text below is the author's and is copied word for word, English only.

Notes for the author:
- The request gives a 2 s display time for decoy lines in the hut. The dialogue rules say 5 s minimum for ordinary lines. This spec follows the request for decoy lines only (short remarks, like the existing lab remarks); all other bubbles keep the dialogue rules.
- Texts that the request does not give are marked `TODO: text from author` (see Requirement 20). They are not invented here.
- The herb names under the Herbarium drawings (Thyme, Marjoram, Rosemary) are taken from the story and need the author's confirmation.
- The numeric details in the requirements (grind step 10 %, 330 degrees per circle, timings) are proposed values that the author can change.

## Glossary

- **Game**: the Hex & Herb Flutter web app.
- **Goal_Line**: a one-sentence line under the Top_Bar saying what to do now; it changes at every step and is drawn above bubbles.
- **Top_Bar**: the shared thin bar at the top of the screen (globe, sound, book, exit door).
- **Room**: one of Hut, Laboratory, Crossroads.
- **Hut**: Baba Yaga's hut (`YagaHutScreen`).
- **Laboratory**: the Wizard's laboratory (`WizardLabScreen`).
- **Crossroads**: `CrossroadsScreen`.
- **Hut_Steps**: the state machine in `lib/game/` with the ordered steps `herbHunt`, `mortar`, `done`.
- **Lab_Steps**: the state machine in `lib/game/` with the ordered steps `table`, `telescope`, `done`.
- **Herbarium_Page**: a page of the existing book overlay showing the three herbs to find.
- **Herb_Cutout**: the picture of one bundle (thyme, marjoram or rosemary) cut out of the hut background image.
- **Right_Bundle**: one of the three painted bundles thyme, marjoram, rosemary.
- **Decoy_Bundle**: one of the four painted bundles dill, garlic, hops, wormwood.
- **Hit_Zone**: a tappable rectangle on a painted bundle, stored in `yaga_kitchen.json`.
- **Herb_Strip**: the strip at the top of the Hut with three slots showing the Herb_Cutouts and the counter.
- **Cat_Eyes**: the glowing eyes of the new `CatEyes` widget, drawn over the eyes of the black cat painted on the shelf above the pumpkin, right of the window, in `yaga_hut_inside.webp` (it reuses the `EyePair` curve from `lib/game/dark_eyes.dart`).
- **Mortar_Game**: the grinding step with a code-drawn stone mortar, pestle, circular arrow and progress ring.
- **Table_Panel**: the close-up panel over the Wizard's table with six items in one row.
- **Table_Strip**: the strip above the Table_Panel with three slots (lemon, flaxseed oil, honey) and a counter.
- **Needed_Item**: one of lemon, flaxseed oil, honey in the Laboratory.
- **Decoy_Item**: one of olive oil, lime, maple syrup in the Laboratory.
- **Telescope_View**: the existing telescope close-up with its rings.
- **Satchel**: the player's carried items (`ArtifactsState`).
- **Journal**: the task list (`JournalState`).
- **Forest_Keeper**: the Keeper character that speaks at the Crossroads.
- **Crossroads_Ticks**: the two check boxes in the Crossroads Goal_Line, one for Baba Yaga's herbs and one for the Wizard's starlight.
- **Brew_Steps**: the existing brew and give steps of the finale-vodyanoy spec.
- **Pulse**: a soft repeating glow of one thing, drawn in code (no particle system).
- **Idle_Hint**: after 6 s without input, a hand pointer moves to the thing to tap and the helper character says the goal again in other words.
- **Tap_Fallback**: a tap-based way to do what a drag does (tap the item, then tap the target).
- **Picture_Slot**: an entry in `assets/data/finale_slots.json` wrapped in `SlotArt` so a picture can replace a code drawing.

## Requirements

### Requirement 1: Goal line in every room

**User Story:** As a player, I want a short line that says what to do now, so that I am never lost in a room.

#### Acceptance Criteria

1. WHILE a Room is shown, THE Game SHALL display the Goal_Line directly under the Top_Bar with a vertical gap of 0 to 8 logical pixels between the bottom edge of the Top_Bar and the top edge of the Goal_Line.
2. WHEN the step of a Room changes, THE Game SHALL replace the Goal_Line text with the text of the new step within 300 ms.
3. WHILE a bubble is on screen, THE Game SHALL draw the Goal_Line above the bubble, with no part of the Goal_Line covered by the bubble, so that 100% of the Goal_Line text remains visible.
4. THE Goal_Line SHALL contain exactly one sentence, and THE Game SHALL read that sentence word for word from the data files without changing, shortening or paraphrasing it.
5. IF the data files contain no Goal_Line text for the current step, THEN THE Game SHALL keep the previous Goal_Line text, or show the placeholder "TODO: text from author" if no previous text exists, and SHALL leave the Room playable.
6. WHILE the screen aspect ratio is below 0.65, THE Goal_Line SHALL wrap to at most 2 lines, with no text cut off or hidden.
7. WHILE the screen aspect ratio is 0.65 or above, THE Goal_Line SHALL be shown on 1 line, or on 2 lines at most if the sentence is wider than the screen, with no text cut off or hidden.
8. WHILE the Goal_Line and the Herb_Strip, Table_Strip or progress chip are shown together, THE Game SHALL place them one below the other with 0 logical pixels of overlap and a gap of at least 4 logical pixels between them.

### Requirement 2: Only the next thing glows

**User Story:** As a player, I want only the things I can use now to glow, so that I see where to tap without searching.

#### Acceptance Criteria

1. WHILE a step is active, THE Game SHALL show a Pulse on every thing that can be used in that step, starting within 300 ms of the step becoming active.
2. WHILE a step is active, THE Game SHALL show no Pulse on any thing that cannot be used in that step.
3. WHILE a step is active, IF the player taps a thing that cannot be used in that step, THEN THE Game SHALL leave the game state unchanged and show no visual or audio reaction to that tap.
4. WHEN a step ends, THE Game SHALL stop the Pulse of every thing of that step within 300 ms.
5. WHILE a step is active, THE Game SHALL keep the Pulse on a usable thing running until the step ends, and SHALL NOT stop it because the player taps an unusable thing.
6. IF a step has no usable things, THEN THE Game SHALL show no Pulse on any thing until the next step becomes active.

### Requirement 3: Idle hint

**User Story:** As a player, I want a hint when I do nothing, so that I can get unstuck.

#### Acceptance Criteria

1. WHEN the player gives no input for 6 seconds in a Room step that is not done, THE Game SHALL move a hand pointer to the next thing the player must tap and keep it there until the player gives input.
2. WHEN the Idle_Hint starts and no bubble of the Room's helper character is on screen, THE Game SHALL make the helper character say the current goal again in different words, in one bubble of at most 2 short sentences.
3. WHEN the player gives any input (tap, click, key press or drag), THE Game SHALL hide the hand pointer within 300 ms and restart the 6 second idle count from zero.
4. WHILE a bubble of the same helper is already on screen, THE Game SHALL show the hand pointer and SHALL NOT start a new spoken repeat.
5. WHILE the Room is done, THE Game SHALL point the hand pointer at the exit door instead of the step target.
6. IF the current step has no tappable target, THEN THE Game SHALL skip the hand pointer, SHALL still start the spoken repeat when criterion 2 applies, and SHALL restart the 6 second idle count after the repeat ends.
7. WHILE the Idle_Hint is showing and the player gives no input, THE Game SHALL NOT repeat the spoken line again until the player has given input and 6 further seconds have passed without input.

### Requirement 4: Done is visible

**User Story:** As a player, I want to see when a room is finished, so that I know to leave.

#### Acceptance Criteria

1. WHEN a Room becomes done, THE Game SHALL set the Goal_Line to "Done! Go back to the crossroads." within 1 second, in both the Hut and the Laboratory.
2. WHEN a Room becomes done, THE Game SHALL start the Pulse of the exit door within 1 second.
3. WHILE the Room is done and the player is inside it, THE Game SHALL repeat the Pulse of the exit door continuously, with no more than 2 seconds between the end of one Pulse and the start of the next, and SHALL keep the exit door tappable during every Pulse.
4. WHEN the player leaves a done Room, THE Game SHALL stop the Pulse of that exit door.
5. WHEN the player enters a Room that is already done, THE Game SHALL show the Goal_Line "Done! Go back to the crossroads." and start the Pulse of the exit door on the first displayed frame of the Room.

### Requirement 5: Every drag also works as a tap

**User Story:** As a player on a laptop trackpad, I want to tap instead of drag, so that I never get stuck.

#### Acceptance Criteria

1. WHERE an action in the Hut, the Laboratory or the Brew_Steps is done by dragging, THE Game SHALL offer a Tap_Fallback that gives the same result as the drag, with the same state changes, the same score or star effect, and the same reactions of the host and companions.
2. WHEN the player taps an item that can be dragged and no item is currently picked, THE Game SHALL mark that item as picked, show a visible picked state on the item, and Pulse every valid target for that item.
3. WHEN the player taps a Pulsing target while an item is picked, THE Game SHALL give the same result as dropping the item on that target, clear the picked state, and stop the Pulse within 300 ms.
4. WHEN the player taps the picked item again, THE Game SHALL put the item back in its original place, clear the picked state, and stop the target Pulse within 300 ms.
5. WHEN the player taps any point that is neither the picked item nor a Pulsing target while an item is picked, THE Game SHALL keep the item picked and keep the Pulse running.
6. WHEN the player taps a different draggable item while an item is picked, THE Game SHALL keep the first item picked and leave the second item unchanged, so that only one item is picked at a time.
7. IF the player taps a target that is not valid for the picked item, THEN THE Game SHALL keep the item picked, keep the Pulse running, and give the same rejection feedback as dropping the item on that target.
8. WHILE a Tap_Fallback is available, THE Game SHALL still accept the drag, and a completed drag SHALL give the same result as the tap sequence.

### Requirement 6: Hut steps

**User Story:** As a player, I want the hut quest to go in a clear order, so that I always know what comes next.

#### Acceptance Criteria

1. THE Hut_Steps SHALL define exactly three steps in this fixed order: herbHunt (first), mortar (second), done (third).
2. WHEN the Hut is entered and no saved step exists, THE Hut_Steps SHALL set the current step to herbHunt.
3. WHEN the Hut is entered and a saved step exists, THE Hut_Steps SHALL set the current step to the saved step.
4. IF the saved step is not one of herbHunt, mortar or done, THEN THE Hut_Steps SHALL discard the saved value and set the current step to herbHunt.
5. WHEN the third distinct Right_Bundle is found while the current step is herbHunt, THE Hut_Steps SHALL move the current step to mortar.
6. WHEN the Mortar_Game progress reaches 100 % while the current step is mortar, THE Hut_Steps SHALL move the current step to done.
7. THE Hut_Steps SHALL move only forward by exactly one step at a time and SHALL NOT move to an earlier step or skip a step.
8. IF an event arrives that does not belong to the current step (for example a Right_Bundle found event while the current step is mortar or done, or a Mortar_Game progress event while the current step is herbHunt), THEN THE Hut_Steps SHALL ignore the event, keep the current step and leave the step count of found Right_Bundles and the Mortar_Game progress unchanged.
9. WHEN the current step changes, THE Hut_Steps SHALL save the new step locally so that it can be restored on the next entry to the Hut.
10. THE Hut_Steps SHALL be implemented in `lib/game/` without importing any widget or Flutter UI library, so that it can be unit tested without a UI.

### Requirement 7: Hut entry and Herbarium trigger

**User Story:** As a player, I want Baba Yaga to tell me what to look for before I search, so that the search makes sense.

#### Acceptance Criteria

1. WHEN the Hut is entered at step herbHunt and the Hut has not been entered at step herbHunt before (first entry, as stored in local progress), THE Game SHALL show the speech bubble of Baba Yaga with the text "Three herbs hang under my ceiling: thyme, marjoram and rosemary. Look in your book — it shows you what they look like. My cat knows them too." word for word, split into pages of at most 2 sentences each, with the book overlay and the herb hunt not yet started.
2. WHEN the bubble of Baba Yaga is closed with the ✕ button or its last page has finished and is dismissed (by tap, ▶ or the reading time of at least 5 seconds), THE Game SHALL open the book overlay on the Herbarium_Page within 500 ms, without any further player action.
3. WHEN the player closes the book overlay or taps the "Find them" button while the book overlay is open on the Herbarium_Page, THE Game SHALL close the book overlay and start the herb hunt within 500 ms, exactly once per entry.
4. WHEN the Hut is entered at step herbHunt and the Hut has been entered at step herbHunt before, THE Game SHALL start the herb hunt within 500 ms without showing the bubble of Baba Yaga and without opening the book overlay by itself.
5. WHILE the step is herbHunt and the book overlay is closed, THE Game SHALL show the Goal_Line "Find the three herbs from your book under the ceiling. Watch the cat." word for word, in the top area of the screen, until the step changes.
6. IF the player leaves the Hut or closes the app after the bubble of Baba Yaga has started and before the herb hunt has started, THEN THE Game SHALL treat the next entry at step herbHunt as a first entry, so that the bubble and the book overlay are shown again.

### Requirement 8: Herbarium page

**User Story:** As a player, I want a book page showing the three herbs exactly as they hang in the hut, so that I can recognise them.

#### Acceptance Criteria

1. WHEN the player taps the book button, THE Herbarium_Page SHALL be reachable as a page of the existing book overlay, and THE Herbarium_Page SHALL be reachable from every game screen that shows the book button, at any moment, including during the timed search, without pausing or resetting the timer.
2. THE Herbarium_Page SHALL show exactly three drawings, one each for thyme, marjoram and rosemary, in that order, each drawn with a soft ink outline and each at least 25% of the page paper width on a 1280x800 screen and at least 40% of the page paper width on a 390x844 screen.
3. THE Game SHALL cut each Herb_Cutout from the hut background image using the rectangle of the same bundle in `yaga_kitchen.json`, so that the drawing and the bundle under the ceiling show the same pixel region, without stretching (uniform scale only).
4. THE Herbarium_Page SHALL show under the thyme drawing the name "Thyme" and the hint "Tiny round leaves on thin woody stems".
5. THE Herbarium_Page SHALL show under the marjoram drawing the name "Marjoram" and the hint "Soft, fluffy grey-green sprigs".
6. THE Herbarium_Page SHALL show under the rosemary drawing the name "Rosemary" and the hint "Silver-green needles, like a little pine".
7. THE Herbarium_Page SHALL show below all three drawings the line "Find these three bundles under Baba Yaga's ceiling."
8. WHEN the Herbarium_Page is opened by the Hut, THE Herbarium_Page SHALL show a button with the text "Find them", with a tap target of at least 44x44 px, and WHEN the player taps it, THE Herbarium_Page SHALL close the book overlay and return to the hut scene.
9. IF the hut background image cannot be decoded, THEN THE Herbarium_Page SHALL show in place of each drawing a placeholder of the same size labelled with the herb name, SHALL still show all names, hints and the bottom line, and SHALL remain closable and usable.
10. THE Herbarium_Page SHALL fit a 390x844 screen with all text and buttons fully visible, with no clipped text and no horizontal scrolling, and WHERE the translated text is up to 30% longer than English, THE Herbarium_Page SHALL still show all text and buttons, scrolling vertically if needed.

### Requirement 9: Herb hunt hit zones

**User Story:** As a player, I want to find herbs among the bundles already painted in the hut, so that the room feels real and nothing new is drawn.

#### Acceptance Criteria

1. THE Hut SHALL define exactly 7 Hit_Zones in `yaga_kitchen.json`: 3 for the Right_Bundles (thyme, marjoram, rosemary) and 4 for the Decoy_Bundles (dill, garlic, hops, wormwood), with exactly 1 Hit_Zone per named bundle.
2. THE Hut SHALL place each Hit_Zone so that its bounds cover the painted bundle it belongs to by at least 80% of the bundle's visible area, and no two Hit_Zones SHALL share any overlapping area (0 px of intersection).
3. THE Hut SHALL keep every Hit_Zone at least 44 x 44 px on screen at every supported screen shape, from phone portrait to phone landscape, by enlarging the zone around the bundle's center when the scaled bundle is smaller than 44 x 44 px.
4. WHILE the step is herbHunt, THE Hut SHALL sway each of the 7 bundles with a rotation of no more than 3 degrees either side of rest, at a period between 2 and 4 seconds per cycle.
5. WHILE the step is herbHunt, THE Hut SHALL leave all painted bundles other than the 7 Hit_Zone bundles with no motion and no response to taps, with 0 sounds, 0 highlights and 0 state changes.
6. WHEN the player taps a Hit_Zone while the step is herbHunt, THE Hut SHALL register the tap for exactly that bundle and give visible feedback on it within 100 ms.
7. IF the player taps outside all 7 Hit_Zones while the step is herbHunt, THEN THE Hut SHALL ignore the tap and keep the current step, the herbs already found and the timer unchanged.
8. THE Hut SHALL add 0 new image files and 0 new code-drawn shapes for the bundles, and SHALL draw the swaying bundles using only the existing background picture.
9. WHILE the Hut background is shown at any pan position and on any screen shape, THE Hut SHALL keep every Hit_Zone aligned with its painted bundle to within 2 px of screen offset, using the same cover transform as the background.

### Requirement 10: Herb strip and counter

**User Story:** As a player, I want to see which herbs I have, so that I know what is left.

#### Acceptance Criteria

1. WHILE the step is herbHunt, THE Herb_Strip SHALL show exactly 3 slots, one each for the Herb_Cutouts of thyme, marjoram and rosemary, in that order from left to right.
2. WHILE the step is herbHunt, THE Herb_Strip SHALL show each slot grey (desaturated) for a herb that has not been found.
3. WHEN the player finds a herb, THE Herb_Strip SHALL change that herb's slot from grey to full colour within 500 ms, and THE other slots SHALL keep their current state.
4. WHILE the step is herbHunt, THE Herb_Strip SHALL show the counter text "Herbs N/3", where N is the number of herbs found, an integer from 0 to 3.
5. WHEN the player finds a herb, THE Herb_Strip SHALL update N in the counter by exactly 1 within 500 ms.
6. WHEN the player taps the Herb_Strip, THE Game SHALL open the Herbarium_Page, and THE herbHunt step SHALL keep its current state, including the found herbs and the counter value.
7. WHEN the player closes the Herbarium_Page, THE Game SHALL return to the herbHunt step with the Herb_Strip showing the same slot states and counter value as before the page was opened.

### Requirement 11: Cat guides the hunt

**User Story:** As a player, I want the cat to react to what I point at, so that I can find the right bundle by watching it.

#### Acceptance Criteria

1. WHILE the pointer is over a Right_Bundle that is not yet found, THE Cat_Eyes SHALL turn green, increase in brightness, and play the purr sound once per entry into that Hit_Zone, with the change fully visible within 300 ms of the pointer entering.
2. WHILE the pointer is over a Decoy_Bundle, THE Cat_Eyes SHALL narrow and look away from the pointer, with the change fully visible within 300 ms of the pointer entering, and THE Game SHALL play no purr.
3. WHILE the pointer is over no Hit_Zone, THE Cat_Eyes SHALL show their normal look (the look shown before any pointer interaction), returning to it within 300 ms of the pointer leaving a Hit_Zone.
4. WHILE the pointer is over a Right_Bundle that has already been found, THE Cat_Eyes SHALL show their normal look and THE Game SHALL play no purr.
5. WHERE the device is a touch screen, WHEN the player taps a Hit_Zone for the first time, THE Game SHALL show the same Cat_Eyes reaction as for pointer hover on that Hit_Zone (including the purr for a Right_Bundle that is not yet found) and SHALL NOT count the tap as a find.
6. WHERE the device is a touch screen, WHEN the player taps the same Right_Bundle Hit_Zone a second time while the Cat_Eyes still show the reaction from the first tap, THE Game SHALL count the find.
7. WHERE the device is a touch screen, WHEN the player taps a different Hit_Zone or taps outside every Hit_Zone, THE Game SHALL reset the first-tap state, so that the next tap on any Hit_Zone is treated as a first tap.
8. WHILE the sound is off, THE Game SHALL play no purr and SHALL still change the Cat_Eyes as defined in criteria 1 to 3 and 5.
9. THE Cat_Eyes SHALL be drawn by the new `CatEyes` widget over the painted eyes of the cat (left eye (1079, 160), right eye (1089, 160), gap 10 px, eye radius about 3 px, in the 1536 x 719 picture), using the same cover transform as the background and the `EyePair` openness curve; the numbers are stored in `yaga_kitchen.json` under `hunt.catEyes`.
10. THE Game SHALL play the purr from `assets/audio/purr.mp3` and the grind sound from `assets/audio/grind.mp3`, and WHILE a file is missing THE Game SHALL stay silent for that sound without an error.

### Requirement 12: Finding a right herb

**User Story:** As a player, I want clear feedback when I find a herb, so that I feel rewarded.

#### Acceptance Criteria

1. WHEN the player taps a Right_Bundle that is not yet found, THE Game SHALL play one chime sound exactly once, starting within 100 ms of the tap, provided the sound toggle is on.
2. WHEN the player taps a Right_Bundle that is not yet found, THE Game SHALL fly the bundle picture from the bundle's position to its matching Herb_Strip slot in one continuous motion lasting 400 to 800 ms, and SHALL show the picture in that slot when the motion ends.
3. WHEN the player taps a Right_Bundle that is not yet found, THE Game SHALL add exactly 5 points to the score and SHALL show the text "+5 · Herb found: Thyme", "+5 · Herb found: Marjoram" or "+5 · Herb found: Rosemary" for the matching herb, word for word, for 2 seconds.
4. WHEN the player taps a Right_Bundle that is not yet found, THE Game SHALL mark that Right_Bundle as found, so that further taps on it are treated as taps on an already found Right_Bundle.
5. WHEN the player taps a Right_Bundle that is already found, THE Game SHALL leave the score unchanged, SHALL NOT play the chime, SHALL NOT start the fly animation and SHALL NOT show a "Herb found" text.
6. IF the player taps a Right_Bundle again while its fly animation is still running, THEN THE Game SHALL treat the tap as a tap on an already found Right_Bundle.
7. FOR ALL sequences of taps on the Right_Bundles, THE Hut_Steps SHALL move to mortar exactly when the number of different found Right_Bundles equals 3, and SHALL NOT move to mortar when that number is 0, 1 or 2.

### Requirement 13: Decoy bundles

**User Story:** As a player, I want a funny reaction to a wrong bundle, so that a mistake is playful and cheap.

#### Acceptance Criteria

1. WHEN the player taps the dill bundle, THE Game SHALL show the Baba Yaga bubble "Dill? That is for pickles, not for a Water Spirit!"
2. WHEN the player taps the garlic bundle, THE Game SHALL show the Baba Yaga bubble "Garlic? Are you hunting vampires or curing a Water Spirit?!"
3. WHEN the player taps the hops bundle, THE Game SHALL show the Baba Yaga bubble "Hops are for the Leshy's beer. Put them back."
4. WHEN the player taps the wormwood bundle, THE Game SHALL show the Baba Yaga bubble "Wormwood! Bitter as my mother-in-law. Not that one."
5. WHEN a decoy bubble appears, THE Game SHALL close it by itself 2 s (±0.2 s) after it appears, without showing a close button, and without blocking taps on other bundles during those 2 s.
6. WHEN the player taps a Decoy_Bundle for the first time, THE Game SHALL deduct 1 point and keep the deduction until the end of the current Hut visit.
7. WHEN the player taps the same Decoy_Bundle again, THE Game SHALL show its Baba Yaga bubble again and SHALL deduct no further point.
8. FOR ALL sequences of taps, THE Game SHALL deduct at most 1 point per Decoy_Bundle and at most 4 points in the Hut in total.
9. IF a decoy bubble is already on screen WHEN the player taps another Decoy_Bundle, THEN THE Game SHALL replace the current bubble with the new one, so that only 1 decoy bubble is visible at a time, and restart the 2 s auto-close for the new bubble.
10. IF the score is 0 WHEN a first-time deduction is due, THEN THE Game SHALL keep the score at 0 (never negative) and still show the bubble.

### Requirement 14: Mortar

**User Story:** As a player, I want to grind the herbs in a big mortar with a simple circular motion, so that the quest feels hands-on.

#### Acceptance Criteria

1. WHEN the Hut_Steps move to mortar, THE Game SHALL move the camera close to the table within 1 second and show a large stone mortar with a pestle centered on the screen, with the mortar occupying at least 30% of the screen's shorter side.
2. WHILE the step is mortar, THE Game SHALL show the Goal_Line "Grind the herbs: draw circles in the mortar."
3. WHILE the step is mortar, THE Mortar_Game SHALL show a circular arrow indicating the motion direction and a progress ring that fills from 0 to 100 % in proportion to the current progress.
4. WHEN the player completes one full circle (at least 330 degrees of continuous angular travel around the mortar center, in either direction) with the finger or pointer inside the mortar area, THE Mortar_Game SHALL raise the progress by one grind step of 10 % (10 steps from 0 to 100 %).
5. WHEN the player taps the mortar (a press and release within 300 ms with less than 10 px of movement), THE Mortar_Game SHALL raise the progress by one grind step of 10 % as the Tap_Fallback.
6. WHILE the player draws in the mortar, THE Mortar_Game SHALL move the pestle to follow the finger or pointer, staying inside the mortar bounds and lagging the pointer by no more than 100 ms.
7. WHEN progress rises, THE Mortar_Game SHALL release green leaf bits and a little green smoke from the mortar, limited to at most 30 small items on screen at a time, each removed within 2 seconds of release.
8. WHEN the Mortar_Game starts, THE Game SHALL show the Baba Yaga bubble "Round and round, child. Like stirring porridge."
9. THE Mortar_Game progress SHALL never fall below its earlier value and SHALL never exceed 100 %.
10. WHEN progress reaches 100 %, THE Mortar_Game SHALL end and THE Game SHALL move the Hut_Steps to the next step within 2 seconds, and further input in the mortar SHALL NOT change the progress.
11. IF the player lifts the finger or pointer before completing a circle, THEN THE Mortar_Game SHALL keep the current progress unchanged and discard the partial circle.
12. THE Mortar_Game SHALL open exactly when the Hut_Steps reach mortar (3/3 herbs) and not before.
13. THE Mortar, the pestle and the cloth pouch SHALL be drawn in code following `.kiro/steering/drawing.md` and SHALL each have a Picture_Slot in `assets/data/finale_slots.json`, wrapped in `SlotArt`; the mortar slot picture path SHALL be `assets/images/finale/mortar.webp`.
14. THE Game SHALL list the folder `assets/images/finale/` in `pubspec.yaml`.

### Requirement 15: Hut done

**User Story:** As a player, I want a clear reward and a clear next move when the herbs are ground.

#### Acceptance Criteria

1. WHEN the Mortar_Game progress reaches 100 %, THE Game SHALL play a pouch animation of at most 2 seconds in which the herbs pour into a cloth pouch and the pouch flies to the Satchel.
2. WHEN the pouch reaches the Satchel, THE Game SHALL show the Baba Yaga bubble "Not bad, apprentice! You did not even break my mortar. Here — ginger, turmeric and aloe from my own shelf. Take it all to the crossroads." word for word, split into pages of at most 2 sentences each, following the dialogue rules.
3. WHEN the Baba Yaga bubble of the done step starts, THE Game SHALL fly ginger, turmeric and aloe to the book button, turn their recipe pictures from grey to colour, and award 5 points for each, 15 points in total.
4. WHEN the done step is reached for the first time, THE Game SHALL complete the Journal task `yaga_base` and show "+20 · Herbal base ready" for at least 2 seconds.
5. WHEN the done step is reached, THE Game SHALL apply Requirement 4 (Goal_Line "Done! Go back to the crossroads." and exit door Pulse).
6. IF the done step is reached more than once (for example after a reload), THEN THE Game SHALL leave the score unchanged, SHALL NOT complete `yaga_base` again and SHALL NOT show "+20 · Herbal base ready" again, while the ginger, turmeric and aloe pictures stay in colour.
7. WHEN the player leaves the Hut at step done, THE Hut SHALL return `HutExit.leftWithBase`.
8. IF the player leaves the Hut while the pouch animation or the done bubble is still running, THEN THE Game SHALL still apply the points and `yaga_base` completion of criteria 3 and 4 before returning `HutExit.leftWithBase`.

### Requirement 16: Old hut gathering removed

**User Story:** As the author, I want the old gathering gone from the hut, so that only the new quest remains.

#### Acceptance Criteria

1. WHEN the Hut screen is displayed in any Hut state, THE Hut SHALL show none of the following: the 18 bundle gathering, the cupboard jars, the aloe on the table, the chopping board, or the three vessels.
2. WHERE a file of the old gathering is still imported by another screen or by a test that remains in the project, THE Game SHALL keep that file unchanged.
3. WHERE a file of the old gathering is imported by no other screen, file or remaining test, THE Game SHALL remove that file together with the tests that cover only that file.
4. WHEN the old gathering code removal is complete, THE Game SHALL pass `flutter analyze` with 0 errors and SHALL pass all remaining tests under `flutter test` with 0 failures.
5. WHEN a player with a saved old-gathering state starts the Hut and the Journal task `yaga_base` is not complete, THE Hut SHALL start at the herbHunt state.
6. WHEN a player with a saved old-gathering state starts the Hut and the Journal task `yaga_base` is complete, THE Hut SHALL start at the done state.
7. IF a saved old-gathering state cannot be read or has an unrecognised value, THEN THE Game SHALL start the Hut as if no saved state exists, SHALL NOT show an error to the player, and SHALL leave the Journal task `yaga_base` unchanged.

### Requirement 17: Laboratory steps and entry

**User Story:** As a player, I want the Wizard to tell me what to bring, so that I know what to do after the greeting.

#### Acceptance Criteria

1. THE Lab_Steps SHALL define exactly three steps in this fixed order: table, telescope, done. THE Lab_Steps SHALL be implemented in `lib/game/` without any widget import, so that it can be unit-tested without a widget tree.
2. WHEN an event arrives that belongs to the step after the current one, THE Lab_Steps SHALL advance by exactly one step. WHEN an event arrives that does not belong to the current step, THE Lab_Steps SHALL ignore it, keeping the current step unchanged. THE Lab_Steps SHALL NOT move to an earlier step, and SHALL NOT skip a step.
3. WHEN the existing greeting ends, whether it finished typing or was skipped by a tap, THE Game SHALL show the Wizard bubble "Lemon, flaxseed oil and honey wait on my table. Bring them, then we catch some starlight." within 500 ms.
4. WHEN the Wizard bubble of the entry starts typing, THE Game SHALL glide the camera to the table without player input. The glide SHALL last between 1 and 2 seconds and SHALL end with the table fully visible on screen.
5. WHILE the step is table, THE Game SHALL show the Goal_Line "Take lemon, flaxseed oil and honey from the Wizard's table." in the same position on screen on every layout, until the step changes.
6. WHEN the Laboratory is entered again while the saved step is table, THE Game SHALL start at the table step, show the Goal_Line from criterion 5, and SHALL NOT play the greeting or the Wizard bubble of criterion 3 again.
7. IF the camera glide of criterion 4 cannot complete (for example the scene is left or the screen is resized during the glide), THEN THE Game SHALL stop the glide, keep the current step at table, and show the Goal_Line from criterion 5.

### Requirement 18: Table panel

**User Story:** As a player, I want a big close-up of the table items, so that I can easily see and tap them.

#### Acceptance Criteria

1. WHILE the Lab_Steps step is table, THE Table_Panel SHALL show a close-up panel over the table with exactly six items in one row, in this order: lemon, honey, olive oil, lime, flaxseed oil, maple syrup.
2. THE Table_Panel SHALL draw lemon, honey, olive oil and lime from the existing ingredient pictures.
3. THE Table_Panel SHALL draw the flaxseed oil bottle and the maple syrup bottle in code, following `.kiro/steering/drawing.md`, each with a Picture_Slot in `assets/data/finale_slots.json` wrapped in `SlotArt`, and each drawn at the same displayed size as the other four items.
4. THE Table_Panel SHALL show each item at a displayed size of at least 44 x 44 px, and SHALL fit all six items in one row without any item being cut off or overlapping another on screens from 390x844 (phone portrait) up to 1280x800 (laptop).
5. WHILE the Lab_Steps step is table, THE Table_Strip SHALL show 3 slots (lemon, flaxseed oil, honey) and a counter in the form "N/3", where N is the number of different found Needed_Items (0 to 3); each slot SHALL be grey until its item is found and in colour after.
6. WHEN the player taps a Needed_Item that is not yet found, THE Game SHALL fly the item to its Table_Strip slot within 1 second, mark it as found, update the counter, and award points by the existing finale-vodyanoy tap rule.
7. IF the player taps a Needed_Item that is already found, THEN THE Game SHALL ignore the tap, award no points, and leave the counter and Table_Strip unchanged.
8. WHEN the player taps a Decoy_Item, THE Game SHALL show the existing Wizard decoy line of that item from the laboratory data as a speech bubble with no window and no close button, and SHALL deduct 1 point only the first time that item is tapped.
9. FOR ALL sequences of taps, THE Game SHALL deduct at most 1 point per Decoy_Item, and THE total score SHALL NOT go below the minimum allowed by the existing finale-vodyanoy scoring rule.
10. THE Laboratory SHALL NOT show the six items standing around the room.
11. WHEN the number of different found Needed_Items becomes 3, THE Lab_Steps SHALL move from table to telescope within 1 second, and SHALL NOT move earlier.

### Requirement 19: Telescope and laboratory done

**User Story:** As a player, I want to be led from the table to the telescope and to a clear finish.

#### Acceptance Criteria

1. WHEN the Lab_Steps move to telescope, THE Game SHALL close the Table_Panel and glide the camera to the telescope within 1.5 seconds.
2. WHILE the step is telescope, THE Game SHALL Pulse the telescope and show the Goal_Line "Catch the starlight: turn the telescope rings."
3. WHEN the player taps the Pulsing telescope, THE Game SHALL open the existing Telescope_View within 0.5 seconds.
4. WHILE the Telescope_View is open, THE Game SHALL show on each ring a hint arrow showing the drag direction.
5. WHILE the Telescope_View is open, THE Game SHALL offer a Tap_Fallback to turn each ring (Requirement 5).
6. WHEN the starlight is caught, THE Game SHALL fill the vial, fly the vial to the Satchel within 2 seconds and complete the Journal task `magician_essence`.
7. WHEN the starlight is caught, THE Game SHALL show the Wizard bubble "Starlight caught. Go — the Water Spirit is waiting." and apply the Dialogue rules for bubble duration and dismissal.
8. WHEN the starlight is caught and the vial has reached the Satchel, THE Game SHALL close the Telescope_View, apply Requirement 4 in the Laboratory (Goal_Line "Done! Go back to the crossroads." and exit door Pulse) and set the step to done.
9. WHEN the done step is reached more than once, THE Game SHALL complete `magician_essence` and award points only once, and SHALL keep the Satchel holding exactly one essence vial.
10. IF the player closes the Telescope_View before the starlight is caught, THEN THE Game SHALL keep the step as telescope, keep the telescope Pulsing and leave the Journal task `magician_essence` incomplete.
11. WHEN the player leaves the Laboratory at step done, THE Laboratory SHALL return `LabExit.leftWithEssence`.
12. IF the player leaves the Laboratory before step done, THEN THE Laboratory SHALL NOT return `LabExit.leftWithEssence`.

### Requirement 20: Texts not given by the author

**User Story:** As the author, I want no invented texts, so that my voice stays mine.

#### Acceptance Criteria

1. THE Game SHALL read every player-facing text of this feature (dialogue, hints, labels, decoy lines, button words) from the data files in `assets/data/*.json` and SHALL contain 0 such texts hard-coded in widget or game code.
2. WHERE the author has not supplied a text, THE Game SHALL store the exact marker `TODO: text from author` as that text's value in the data file and SHALL NOT insert any invented, paraphrased or example text in its place.
3. THE Game SHALL mark with the exact marker `TODO: text from author` each of the following texts that the author has not supplied: the Idle_Hint repeat line of Baba Yaga for each Hut step; the Idle_Hint repeat line of the Wizard for each Laboratory step; the label of each Herb_Strip slot for a screen reader; and the Wizard decoy lines for olive oil, lime and maple syrup, unless the laboratory data already contains an author-supplied line for that ingredient.
4. IF a text value in a data file equals `TODO: text from author` at runtime, THEN THE Game SHALL display that marker text unchanged, SHALL NOT substitute a fallback text, and SHALL continue the scene without an error or crash.
5. WHEN the author-supplied text for an entry replaces the marker in the data file, THE Game SHALL display the supplied text word for word, with the same punctuation, without any code change.
6. THE Game SHALL contain 0 Cyrillic characters (Unicode range U+0400 to U+04FF) in code, data files, code comments, asset file names and commit messages.

### Requirement 21: Laboratory cleanup

**User Story:** As a player, I want nothing in the laboratory that looks tappable but does nothing.

#### Acceptance Criteria

1. THE Laboratory SHALL display 0 sparkles in the air (`LabLifePlan.airSparkles`, the small white diamond-shaped lights over the walls and the cauldron) on every layout (phonePortrait, tabletPortrait, landscape, phoneLandscape). The jack-o'-lanterns and the moonbeam sparkles (`beamSparkles`) stay.
2. WHEN the Laboratory is shown, THE Laboratory SHALL display 0 non-interactive items that look tappable, meaning items that have a glow, a highlight or a pulse and give no response to a tap or click.
3. WHEN the air sparkles are removed, THE Game SHALL keep every other decorative element of the Laboratory (for example ghosts, bats, candles, jack-o'-lanterns, moonbeam sparkles and the cauldron glow) in the same position, size, layer order and animation as before the removal.
4. WHERE the air sparkles are used by no other screen or widget, THE Game SHALL remove the air-sparkle code (`airSparkles`), its scene data entries and its tests, and THE Game SHALL pass `flutter analyze` with 0 errors and the remaining unit tests with 0 failures after the removal.
5. WHERE the air sparkles are still used by another screen or widget, THE Game SHALL keep the shared air-sparkle code and its tests, and THE Laboratory SHALL not use it.

### Requirement 22: Crossroads goal line and ticks

**User Story:** As a player, I want the crossroads to show what I still have to bring, so that I know where to go.

#### Acceptance Criteria

1. WHILE the brew has not started and the crossroads story (rules and first guest) is not playing, THE Crossroads SHALL show the Goal_Line "Bring ☐ Baba Yaga's herbs and ☐ the Wizard's starlight." with both Crossroads_Ticks visible.
2. WHEN the Satchel holds the herbal base, THE Crossroads SHALL fill the first Crossroads_Tick within 300 ms.
3. WHEN the Satchel holds the Magician's part, THE Crossroads SHALL fill the second Crossroads_Tick within 300 ms.
4. WHEN a part leaves the Satchel into the brew, THE Crossroads SHALL keep the Crossroads_Tick for that part filled.
5. FOR ALL combinations of the herbal base and the Magician's part being collected or not collected (4 combinations), THE Crossroads SHALL show the first Crossroads_Tick filled if and only if the herbal base is collected, and the second Crossroads_Tick filled if and only if the Magician's part is collected, independent of the order in which the parts were collected.
6. WHILE the crossroads story (rules and first guest) is playing, THE Crossroads SHALL show no Goal_Line and no Crossroads_Tick.
7. WHEN the crossroads story (rules and first guest) ends and the brew has not started, THE Crossroads SHALL show the Goal_Line with Crossroads_Ticks that match the current contents of the Satchel.
8. WHEN the brew starts, THE Crossroads SHALL keep the Crossroads_Ticks in the state they had at the moment the brew started.

### Requirement 23: Forest Keeper names what is missing

**User Story:** As a player coming back with too little, I want the Keeper to say what is missing, so that I know where to go next.

#### Acceptance Criteria

1. WHEN the player arrives at the Crossroads while holding neither the herbs nor the starlight, THE Forest_Keeper SHALL say, word for word and with the same punctuation, "The recipe needs two halves: herbs from Baba Yaga and starlight from the Wizard."
2. WHEN the player arrives at the Crossroads while holding the herbs but not the starlight, THE Forest_Keeper SHALL say, word for word and with the same punctuation, "You have Baba Yaga's herbs. The Wizard still owes you his starlight."
3. WHEN the player arrives at the Crossroads while holding the starlight but not the herbs, THE Forest_Keeper SHALL say, word for word and with the same punctuation, "Starlight, yes — but the herbs are still at Baba Yaga's."
4. WHEN the player arrives at the Crossroads while missing one or both parts, THE Forest_Keeper SHALL show exactly one of the three lines above, chosen by which parts the player holds, in the existing speech bubble style, and SHALL show it on every such arrival, with no limit on the number of repeats.
5. WHEN the Forest_Keeper line for the herbs only is shown, THE Crossroads SHALL pulse the Wizard sign and SHALL NOT pulse the Baba Yaga sign.
6. WHEN the Forest_Keeper line for the starlight only is shown, THE Crossroads SHALL pulse the Baba Yaga sign and SHALL NOT pulse the Wizard sign.
7. WHEN the Forest_Keeper line for neither part is shown, THE Crossroads SHALL pulse both the Wizard sign and the Baba Yaga sign at the same time.
8. WHEN the player arrives at the Crossroads while holding both parts, THE Crossroads SHALL start the brew as defined in finale-vodyanoy, SHALL NOT show any missing-part line, and SHALL NOT pulse either sign.
9. IF the pulse of a sign is started by a missing-part line, THEN THE Crossroads SHALL stop the pulse when the line's speech bubble closes (by finishing, tap or close button), or after 10 seconds, whichever comes first.

### Requirement 24: Brew goal lines and tap fallback

**User Story:** As a player, I want each brew step explained and doable with taps, so that the finale is clear on any device.

#### Acceptance Criteria

1. THE Brew_Steps SHALL keep the order, success conditions and failure conditions defined in the finale-vodyanoy spec, with no change.
2. WHILE the warm step is active, THE Crossroads SHALL show the Goal_Line "Hold the Dragon to warm the water — warm, not boiling." and SHALL remove it within 500 ms after the step ends.
3. WHILE the step of putting the herbs into the cauldron is active, THE Crossroads SHALL show the Goal_Line "Put Baba Yaga's herbs into the cauldron." and SHALL remove it within 500 ms after the step ends.
4. WHILE the stirring step is active, THE Crossroads SHALL show the Goal_Line "Stir: draw three circles." and SHALL remove it within 500 ms after the step ends.
5. WHILE the step of adding the starlight is active, THE Crossroads SHALL show the Goal_Line "Add the Wizard's starlight." and SHALL remove it within 500 ms after the step ends.
6. WHILE the give step is active, THE Crossroads SHALL show the Goal_Line "Give Vodyanoy the spoon of oil first, then the elixir." and SHALL remove it within 500 ms after the step ends.
7. WHILE a Brew_Step that uses a drag (herbs, starlight, spoon, elixir, stir) is active, THE Crossroads SHALL offer the Tap_Fallback of Requirement 5 for that step.
8. WHEN the player taps the cauldron during the stirring step, THE Crossroads SHALL count that tap as one stir step, as the Tap_Fallback.
9. WHEN a Brew_Step becomes active, THE Crossroads SHALL apply Requirements 2 and 3 (Pulse and Idle_Hint) to that step with the Forest_Keeper or the Dragon as helper.
10. WHEN a Brew_Step is completed with the Tap_Fallback, THE Crossroads SHALL give the same result and move to the same next step as when it is completed with a drag.

### Requirement 25: Layout, performance and safety rules

**User Story:** As the author, I want the new parts to follow the project rules, so that the game runs well on every screen.

#### Acceptance Criteria

1. THE Game SHALL keep the globe, sound, book and exit controls inside the Top_Bar and SHALL render no game UI control within the bottom 10% of the screen height, on both 1280x800 and 390x844.
2. THE Game SHALL build every new effect only from frame swaps, fades, simple transforms and code drawing, SHALL include no video and no custom shader, and SHALL show no more than 30 animated particle items at the same time.
3. THE Game SHALL give every new tappable control a hit area of at least 44 x 44 logical px.
4. WHEN a new screen or overlay is shown at 1280x800 or at 390x844, THE Game SHALL display every button and every line of text fully inside the visible screen area, with no clipped, overlapping or unreachable control.
5. THE Game SHALL read every new player-facing text, position, rectangle and timing value from the data files and SHALL NOT hard-code any of them in widget code.
6. THE Game SHALL NOT add any new package to the project and SHALL NOT include any API key, token or secret in code or assets.
7. THE Game SHALL leave all existing backgrounds, character pictures and the speech bubble style unchanged in appearance.
8. WHILE the sound is off, THE Game SHALL play no new sound, including voice, effect and music sounds.
9. WHILE a voice sound is playing, THE Game SHALL NOT start a second voice sound, and SHALL start the next speaker's voice sound only after the current one has ended or been skipped.
10. IF a new image or data file is missing or fails to load, THEN THE Game SHALL show a labeled placeholder at the item's position and size, SHALL keep every other control usable, and SHALL NOT crash or show a blank screen.

### Requirement 26: Verification

**User Story:** As the author, I want proof that the rooms are readable and testable.

#### Acceptance Criteria

1. THE Game SHALL have a property test that runs at least 100 randomly generated event sequences, each 1 to 50 events long, and asserts that after every event the Hut_Steps index is greater than or equal to its previous value and never decreases.
2. THE Game SHALL have a property test that runs at least 100 randomly generated sequences of bundle taps and asserts that the Mortar_Game is open if and only if exactly 3 different Right_Bundles have been found, and is closed with 0, 1 or 2 found, and that repeated taps on the same Right_Bundle do not increase the count.
3. THE Game SHALL have a property test that runs at least 100 randomly generated sequences of taps and asserts that each Decoy_Bundle and each Decoy_Item lowers the score by at most 1 point in total, no matter how many times it is tapped.
4. THE Game SHALL have a property test that runs at least 100 randomly generated sequences of item taps and asserts that the Lab_Steps leave the table step if and only if exactly 3 different Needed_Items have been found, and that repeated taps on the same Needed_Item do not increase the count.
5. THE Game SHALL have a property test that runs at least 100 randomly generated Satchel contents and asserts that the number of filled Crossroads_Ticks equals the number of parts in the Satchel, from 0 to the maximum, and that each filled tick matches a part held.
6. THE Game SHALL have widget tests that assert the exact Goal_Line text shown at every step of the Hut, the Laboratory and the Crossroads, comparing each against the text in the data files word for word.
7. THE Game SHALL have a widget test that advances the fake clock and asserts that the Idle_Hint is not shown at 5 s 999 ms without input and is shown at 6 s 0 ms without input, and that any input resets the 6 s count.
8. THE Game SHALL have widget tests that, for each drag (mortar, Table_Panel, Telescope_View rings, brew steps), perform one tap on the Tap_Fallback instead of a drag and assert that the same step result is reached as with the drag.
9. THE Game SHALL have widget tests that assert each of the three Forest_Keeper missing-part lines is shown for its matching missing part, word for word from the data files, and that the sign Pulse starts when the line is shown and stops after its set duration or when the sign is tapped.
10. THE Game SHALL have a test that reads the Hit_Zone data of the Hut and asserts there are exactly 7 zones, exactly 3 right and exactly 4 decoys, and that no two zones overlap by any area greater than 0.
11. WHEN the work is complete, THE Game SHALL provide in `build/play_clear_shots/` one screenshot at 1280x800 and one at 390x844 for each of these 11 views: the Hut on entry, the herb hunt with the green Cat_Eyes, the mortar, the Hut done, the Herbarium_Page, the Table_Panel, the telescope, the Laboratory done, the Crossroads with no part, the Crossroads with one part and the Crossroads at the brew start, giving 22 files in total.
12. WHEN a screenshot is taken, THE Game SHALL show the Goal_Line fully inside the screen with no text cut off, and every thing the player must tap next fully inside the screen and not covered by another element.
13. WHEN the work is complete, THE Game SHALL have an updated `devpost/build-log.md` written in English with at least one new entry that describes this feature and lists the tests and screenshots produced.
14. WHILE a task of this feature is worked on, THE Game SHALL run only the tests of that task, and WHEN all tasks are done, THE Game SHALL run the full test suite once, with 0 failing tests, and run `flutter analyze` with 0 errors.
15. IF a screenshot cannot be produced at one of the two sizes, THEN THE Game SHALL list the missing view and size in the task notes, and SHALL keep the screenshots already produced.
