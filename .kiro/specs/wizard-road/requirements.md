# Requirements Document
## Change of 12 November (evening): fixed gates
This section replaces every rule that drew the Right_Window or the Wrong_Outcome at random (Requirements 4, 5 and 6 where they differ). In the author's test play the right gate was drawn by luck and nothing said which one it was, so she missed three times and never reached the Wizard. Each gate now always leads to its own place, like the ropes on the road to Baba Yaga.
- **R-B1. Fixed mapping.** THE Moon Gate SHALL always lead to Baba Yaga (the existing hit with the spoon and "BAM!", then the crossroads), THE Comet Gate SHALL always lead to the crossroads (the existing return with the crossroads lines) and THE Star Gate SHALL always lead to the Wizard (the castle opens, the Wizard, the spell cards, the door, the lab), in every Round and every game.
- **R-B2. Data, not luck.** THE mapping SHALL be `gates` in `assets/data/scenes/wizard_road.json` (`{"moon": "yaga", "comet": "crossroads", "star": "wizard"}`), validated like the rest of the file: every value one of `yaga`, `crossroads`, `wizard`, all three different. THE gate choice SHALL use no `Random`. THE 50/50 draw (`chooseOutcome`) SHALL be removed.
- **R-B3. Costs.** A hold that reaches 100% on the Moon or the Comet Gate SHALL cost exactly 1 point (never below 0); the Star Gate SHALL cost nothing.
- **R-B4. Hut once per trip.** IF the Moon Gate is held to 100% a second time on the same Trip, THEN THE player SHALL go to the crossroads instead of the hut (still -1).
- **R-B5. Clue.** THE star space SHALL show one line above the gates, "The Wizard reads the stars…" (key `gates_clue`, translated on the fly), that never overlaps a gate, the hint or the candle.
- **R-B6. Hint after misses.** WHEN the Trip has at least `starSpace.hintAfterMisses` (2) wrong holds, THE Star Gate SHALL be outlined by a slow, soft breathing rim. THE miss count SHALL belong to the Trip (`YagaTrip.misses`): leaving the star space and coming back SHALL NOT reset it; the laboratory and the title screen reset it.
- **R-B7. Candle.** WHEN the candle runs out, no point SHALL be lost and the same gates SHALL flicker out and come back (nothing is drawn).
- **R-B8. Way out of the laboratory.** THE laboratory SHALL have a small door button in the top bar (44 by 44). A tap SHALL ask "Back to the crossroads?" with "Yes" and "Stay" (keys `exit_question`, `exit_yes`, `exit_stay`); Yes SHALL go back to the crossroads, Stay SHALL close the question. Nothing is lost.

## Change of 12 November: the new order of the road

This section replaces Requirements 2, 3 and 7 wherever they differ. The old order felt like a glitch: the player stood at the door, said the magic words, and was then sent into space. The road to Baba Yaga shows the hut only after the trial; the Wizard's road now does the same.

**New order (the normal visit):** veil → footprints → star space → castle and spell cards → door → lab.

- **R-A1. Veil.** WHEN the road starts, THE Wizard_Road_Screen SHALL fade in the road picture with a Castle_Veil over the place where the tower stands: a slowly turning violet-blue starry whirl drawn in code, fully opaque in the middle, so that nothing of the tower or the balcony shows through on any screen shape. No bubble, no cards, no bats and no door are shown at this stage.
- **R-A2. Footprints.** THE Wizard_Road_Screen SHALL then draw the glowing footprints one by one along the road toward the hidden castle (positions are fractions of the picture, not of the screen), with `footsteps`, taps changing nothing.
- **R-A3. Pull.** AFTER the last footprint, THE veil SHALL swirl and swell, pull the player in, and the star space with the three gates SHALL appear. All rules of Requirements 4, 5, 6, 10, 11 and 12 stay as they are (percent by 10, hint after 2 and 4 misses, a wrong gate costs one point and sends the player back to the crossroads or to Baba Yaga's hit).
- **R-A4. Castle opens.** WHEN the Right_Window reaches 100%, THE gate's coloured light (never white) SHALL fade, the full picture of the tower SHALL appear and the veil SHALL blow away. THE Wizard SHALL speak at the balcony: "Who's there at my door? Read the spell, and I'll know if you're a friend!" and the four Spell_Cards SHALL follow with the existing rules of Requirement 2.5 to 2.10.
- **R-A5. Bubble tail.** THE Wizard's bubble at the balcony SHALL have a face size (`tower.face`, fractions of the picture side) so that its tail stops at the edge of his face and does not run across it.
- **R-A6. Right words.** WHEN the player taps the Right_Card, THE Wizard_Road_Screen SHALL play `veil_shimmer`, show a pop of light on the balcony, hide the Wizard in a puff of mist, remove the cards and show the Castle_Door, which blinks exactly like the hut door on the road to Baba Yaga (shared code `blinking_door.dart`). A wrong card keeps the old behaviour and does not show the door.
- **R-A7. Door.** THE Castle_Door SHALL be tappable (at least 44 by 44) only after the right words. WHEN it is tapped, THE gate's colour SHALL swell once more and the laboratory SHALL open with the existing colour transition.
- **R-A8. Order in code.** THE order of the stages SHALL be one list in code (`kWizardStageOrder` in `lib/game/wizard_road_order.dart`) and a test SHALL pin it. `castleVisibleIn` and `doorTappable` are pure functions the screen uses.
- **R-A9. Debug jumps.** THE title screen SHALL keep the debug buttons for the star space and for Baba Yaga's hit and add one for the open castle and the spell cards (`WizardRoadArgs.startAtCastle`).
- **R-A10.** The text "He vanished! And the path… turns left!" is no longer used on the road (the key stays in the file; the author decides what happens to it).


## Introduction

This feature continues the game right after the player taps "To the Wizard" at the crossroads and the path_wizard clip ends. `Routes.wizard` opens a new `WizardRoadScreen` (replacing `WizardPlaceholderScreen`). The player stands at the Wizard's tower, answers the Wizard with the right spell card, sees him vanish in a mist, follows glowing footprints to the left and arrives in a code-drawn star space with three portal windows. The player presses and holds a window until it reaches 100%. The right window opens the new `WizardLabScreen` (the Wizard's laboratory, where the Wizard greets the apprentice). A wrong window costs one point and sends the player either back to the crossroads or, as a comic mishap, into Baba Yaga's hut where she kicks the apprentice out.

All timings, positions, counts, file names, hold time, percent step, candle seconds and texts live in `assets/data/scenes/wizard_road.json`, so the author can tune them without code. All player-facing text is copied word for word from the author's request, goes through the on-the-fly translator like all other text, and is kept in the data file, not in widgets. Everything that already works stays as it is: the Yaga road, including its Wizard's road view with the angry Wizard, stays unchanged. The scene follows the patterns of the yaga-road spec (scene JSON, CandleTimer, spell cards, bubbles, points, Top_Bar with the Book button, debug jumps). Target: Flutter 3.13.9 / Dart 3.1, light enough for an old laptop (frame swaps, fades, simple transforms, code-drawn effects with few items). Nothing is committed or pushed.

## Glossary

- **Wizard_Road_Screen**: The new screen opened by `Routes.wizard`. It runs the tower stage, the footprint stage and the windows stage.
- **Wizard_Lab_Screen**: The new screen that shows the inside of the Wizard's laboratory (`wizard_lab_inside.webp`).
- **Wizard_Road_Config**: The file `assets/data/scenes/wizard_road.json`.
- **Tower_Stage**: The stage that shows `assets/images/yaga_road/wizard_road_bg.webp` with the Wizard on the balcony.
- **Balcony_Anchor**: The point `[0.62, 0.27]` (fractions of the backdrop image) where the Wizard stands on the balcony, as in `yaga_road.json`.
- **Apprentice**: The player character, who has no body on screen; speaks in a gold-rimmed bubble at the bottom centre.
- **Wizard**: The Wizard character; speaks in a blue-rimmed bubble with the voice sound `voice_wizard`.
- **Spell_Card**: One of the four tappable cards with a spell text, in the same mechanic and look as the hut spell cards of the Yaga road.
- **Right_Card**: The single Spell_Card with the text "Moon and stars, light the way — a friend has come to stay!".
- **Tower_Mist**: The thick, glowing violet-blue, code-drawn mist cloud that fills the balcony window after the Right_Card and stays there, slowly swirling.
- **Window_Flash**: The bright blue-white, code-drawn flash in the balcony window.
- **Footprint_Painter**: The existing glowing footprint painter from the intro.
- **Star_Space**: The fully code-drawn space scene (gradient sky, twinkling stars, constellations) with no picture file.
- **Gate_Window**: One of the three arched portal windows in the Star_Space, labelled "Moon Gate", "Star Gate" or "Comet Gate", each with a shimmering light of its own colour (violet, teal, deep blue).
- **Right_Window**: The single Gate_Window of a Round that leads to the Wizard_Lab_Screen.
- **Wrong_Window**: Any Gate_Window of a Round that is not the Right_Window.
- **Round**: One appearance of the three Gate_Windows, from the moment they appear until a hold reaches 100% or the timer runs out.
- **Hold**: A press (finger or mouse button) that starts on a Gate_Window and stays down.
- **Hold_Percent**: The number from 0 to 100, in steps of 10, shown in the held Gate_Window.
- **Hold_Time**: The total time, from Wizard_Road_Config (2.0 s), a Hold needs to reach 100%.
- **Hold_Hint_Bubble**: The small bubble near a window with the text "Hold until 100%!".
- **Candle_Timer**: The existing `CandleTimer`.
- **Points**: The player's point total, shown with the usual points animation; never below 0.
- **Lab_Life**: The decorative life in the laboratory (flames, steam, moonbeam, painted pumpkins, ghosts, two hanging bats, hopping jack-o'-lantern clips, sparkles).
- **Lab_Mist**: The glowing mist on the rug in the laboratory, in the same style as the Tower_Mist, from which the Wizard appears.
- **Wrong_Outcome**: The result of a Wrong_Window: Crossroads_Outcome or Yaga_Outcome, chosen at random.
- **Crossroads_Outcome**: The Wrong_Outcome in which the player returns to the crossroads with a Helper line.
- **Yaga_Outcome**: The Wrong_Outcome in which the player arrives in Baba Yaga's hut (`yaga_hut_inside.webp`) and is kicked out.
- **Yaga_Kick**: The cartoon hit of the Yaga_Outcome: Baba Yaga swings the wooden spoon (frames `yaga_swing_01` to `yaga_swing_37`), a comic "BAM!" burst pops at the spoon head with flashes and sparks, the screen jolts, and the picture tumbles away to the right.
- **Trip**: One visit to the Wizard, from the first wrong gate until the player reaches the laboratory or goes back to the title screen. Baba Yaga's hut can happen at most once per Trip.
- **Crossroads_Return**: The crossroads screen shown with ambient life on and without the story replay.
- **Helper**: The Dragon or the Forest Keeper at the crossroads.
- **Wizard_Sign**: The "To the Wizard" sign at the crossroads.
- **Top_Bar**: The shared thin top bar with the globe, sound and Book controls.
- **Speech_Bubble**: The existing frosted-glass bubble with per-speaker rim, tail and voice sounds.
- **Placeholder_Widget**: The existing labeled placeholder shown when a picture is missing.
- **Round_Logic**: The UI-free class in `lib/game/` that holds the Round state, the Right_Window choice, the Hold_Percent and the Points changes.
- **Test_Suite**: The automated tests under `test/`.

## Requirements

### Requirement 1: Route, assets and configuration

**User Story:** As the author, I want the Wizard's road driven by a data file, so that I can tune timings, positions, texts and names without touching code.

#### Acceptance Criteria

1. WHEN `Routes.wizard` is opened, THE App SHALL show the Wizard_Road_Screen within 1 second of the route change.
2. WHEN the Wizard_Road_Screen opens without a debug jump and without a return from the crossroads, THE Wizard_Road_Screen SHALL start at the Tower_Stage.
3. THE Wizard_Road_Config SHALL define the texts, the Balcony_Anchor, the Window_Flash duration (400 to 700 ms), the Tower_Mist size and position, the footprint points, the camera slide time, the Gate_Window positions and sizes, the Gate_Window colours and words, the Hold_Time (2.0 s), the percent step (10), the candle seconds (10), the lab anchors (candles, pumpkins, cauldron, window beam), the Wizard position and size in the lab, the Yaga walk-in timings, the Yaga_Kick timings, the clip, picture and sound names, with every position expressed as a fraction in the range 0 to 1, every duration in seconds or milliseconds as named, and every size as a fraction of the picture height.
4. THE Wizard_Road_Screen and THE Wizard_Lab_Screen SHALL read every position, timing, count, text and file name from the Wizard_Road_Config, and SHALL contain no hard-coded position, timing, count, text or file name.
5. THE `pubspec.yaml` SHALL list the folder `assets/images/wizard_road/`.
6. WHEN `flutter analyze` is run, THE project SHALL report 0 issues.
7. THE Wizard_Road_Screen SHALL replace `WizardPlaceholderScreen`, and THE App SHALL contain no reference to `WizardPlaceholderScreen` in any source file, route or test.
8. THE Wizard_Road_Screen SHALL keep every player-facing text word for word as given by the author, with the same punctuation, in the Wizard_Road_Config.
9. WHEN a player-facing text is shown, THE Wizard_Road_Screen SHALL pass the text through the existing translator.
10. IF the Wizard_Road_Config is missing, cannot be parsed, or lacks a required field listed in criterion 3, THEN THE Wizard_Road_Screen SHALL navigate the player back to the crossroads within 2 seconds, SHALL NOT show a blank or partially built scene, and SHALL leave previously saved progress unchanged.
11. WHERE the debug transitions are enabled, THE App SHALL offer one debug jump that opens the Wizard_Road_Screen directly at the Star_Space stage, one debug jump that opens it directly at the Yaga_Outcome (so the hit can be checked without losing a gate), and one debug jump that opens the Wizard_Lab_Screen directly, in the same way as the debug jumps of the Yaga road.
12. IF a picture file named in the Wizard_Road_Config cannot be decoded, THEN THE screen that shows the picture SHALL show the Placeholder_Widget at the item's anchor and size, SHALL let the game continue, and SHALL show no yellow square.
13. THE Wizard_Road_Screen SHALL keep the Yaga road, including its Wizard's road view with the angry Wizard, unchanged.

### Requirement 2: The tower and the Wizard's greeting

**User Story:** As a player, I want the Wizard to greet me from his balcony and ask for the magic words, so that I feel I am knocking at a wizard's door.

#### Acceptance Criteria

1. WHEN the Tower_Stage starts, THE Wizard_Road_Screen SHALL fade `wizard_road_bg.webp` in from fully transparent to fully opaque, finishing within the fade time from the Wizard_Road_Config, and SHALL show no other Tower_Stage content until the fade-in has finished.
2. WHILE the Tower_Stage is shown, THE Wizard_Road_Screen SHALL show the same balcony life as the Wizard's road view of the Yaga road (two small bats of `bat_fly_side.webp`, about 3% of the picture height, circling slowly near the top of the tower, mirrored by their flight direction, wings flapping gently, numbers from the Wizard_Road_Config), and SHALL show zero anger effects and zero lightning effects.
3. WHEN the fade-in of the Tower_Stage has finished, THE Wizard_Road_Screen SHALL show a Speech_Bubble of the Wizard anchored at the Balcony_Anchor, SHALL play the voice sound `voice_wizard` exactly once when the typing starts, and SHALL type out the text "Who's there at my door? Say the magic words, and I'll know if you're a friend!" letter by letter.
4. WHEN the Wizard's Speech_Bubble is done typing and has closed, or is skipped by a tap, THE Wizard_Road_Screen SHALL stop the voice sound `voice_wizard` and SHALL show exactly four Spell_Cards within 500 ms.
5. WHEN the four Spell_Cards are shown, THE Wizard_Road_Screen SHALL show the Right_Card with the text "Moon and stars, light the way — a friend has come to stay!" and SHALL show the three wrong cards with the texts "Moon and stars, hide the way — a stranger came to play!", "Sun and clouds, rain all day — a friend has gone away!" and "Moon and stars, fall and sway — turn the tower into clay!", each text shown in full without truncation.
6. WHEN the four Spell_Cards are shown, THE Wizard_Road_Screen SHALL place them in a random order, with no two cards overlapping and every card fully inside the visible screen area.
7. THE Wizard_Road_Screen SHALL give each Spell_Card a tap area of at least 44 by 44 logical pixels.
8. WHEN the player taps a wrong card, THE Wizard_Road_Screen SHALL play `spell_wrong` once, SHALL wobble that card for 600 ms, SHALL keep all four cards on screen in their current positions, SHALL let the player pick again after the wobble ends, and SHALL leave Points unchanged.
9. WHILE a wobble is running, THE Wizard_Road_Screen SHALL ignore all taps on the Spell_Cards, SHALL play no further `spell_wrong`, and SHALL leave Points unchanged.
10. WHILE the sound is off, THE Wizard_Road_Screen SHALL play no sound, including `voice_wizard` and `spell_wrong`, and SHALL show the same sequence with the same timings as when the sound is on.

### Requirement 3: The Wizard vanishes and the footprints lead left

**User Story:** As a player, I want the Wizard to vanish in a magical mist and show me the way, so that the path to the next place feels earned.

#### Acceptance Criteria

1. WHEN the player taps the Right_Card, THE Wizard_Road_Screen SHALL play `veil_shimmer` once, SHALL show the Window_Flash in the balcony window for a time between 400 and 700 ms taken from the Wizard_Road_Config, and SHALL ignore any further taps on the Spell_Cards from that moment until the Star_Space stage appears.
2. WHEN the Window_Flash has finished, THE Wizard_Road_Screen SHALL show the Tower_Mist in the balcony window with the size and position from the Wizard_Road_Config, fully covering the Wizard in the picture on laptop, tablet and phone layouts, and the Tower_Mist SHALL swirl slowly and stay on screen for the rest of the Tower_Stage.
3. WHEN the Tower_Mist is shown, THE Wizard_Road_Screen SHALL hide the four Spell_Cards.
4. WHEN the Tower_Mist is shown, THE Wizard_Road_Screen SHALL show a Speech_Bubble of the Apprentice, with the sound `apprentice_oh` played once when the text starts typing, and the text "He vanished! And the path… turns left!".
5. THE Apprentice's Speech_Bubble SHALL stay on screen for at least 5 seconds unless the player taps it, and SHALL be counted as done when that time has passed.
6. WHEN the Apprentice's Speech_Bubble is done or skipped by a tap, THE Wizard_Road_Screen SHALL draw glowing footprints with the Footprint_Painter one by one toward the left edge at the interval taken from the Wizard_Road_Config, SHALL play `footsteps` while they appear, and SHALL stop `footsteps` when the last footprint has appeared.
7. WHILE the footprints are being drawn, THE Wizard_Road_Screen SHALL NOT skip, restart or repeat the footprints when the player taps the stage.
8. WHEN the last footprint has appeared, THE Wizard_Road_Screen SHALL slide the camera to the left for the camera slide time from the Wizard_Road_Config and fade into the Star_Space stage, and the Star_Space stage SHALL be shown exactly once.
9. WHILE the sound is off, THE Wizard_Road_Screen SHALL show the footprints and the camera slide at the same pace and with the same timings as with sound, without any sound.
10. IF the image of the Tower_Mist is missing, THEN THE Wizard_Road_Screen SHALL show a labeled placeholder at the same position and size from the Wizard_Road_Config and SHALL continue the sequence with the same order and timings.

### Requirement 4: The star space and the three windows

**User Story:** As a player, I want a magical star sky with three shimmering gates, so that choosing a gate feels like a sci-fi portal moment.

#### Acceptance Criteria

1. WHEN the Star_Space stage starts, THE Wizard_Road_Screen SHALL draw the Star_Space with code only: a deep dark-blue gradient sky, small twinkling stars, constellations drawn as star dots joined by thin faint lines, and a slow drift, and SHALL load no picture file for it.
2. WHEN the Star_Space stage starts, THE Wizard_Road_Screen SHALL play `academy_chimes` once.
3. WHEN the Star_Space stage starts, THE Wizard_Road_Screen SHALL show the three Gate_Windows one after another, with each Gate_Window starting to appear 300 ms after the previous one and fading in over 400 ms, so that all three are fully shown within 1000 ms of the stage start.
4. THE Wizard_Road_Screen SHALL give each Gate_Window an arched shape, a glowing frame, and a shimmering, wavering light that moves continuously, in the colours violet, teal and deep blue in the order given by the Wizard_Road_Config.
5. THE Wizard_Road_Screen SHALL show the word "Moon Gate" under the first Gate_Window, "Star Gate" under the second and "Comet Gate" under the third.
6. WHILE the Star_Space stage is shown, THE Wizard_Road_Screen SHALL show the hint text "Three gates, but only one leads to the Wizard. Press and HOLD a gate until it reaches 100%!" at the bottom of the stage, in the same place and style as the hint of the rope stage of the Yaga road.
7. WHEN the three Gate_Windows have appeared, THE Wizard_Road_Screen SHALL start the Candle_Timer with the candle seconds from the Wizard_Road_Config (10 seconds), placed in the same way as on the rope stage of the Yaga road.
8. WHEN a Round starts, THE Round_Logic SHALL choose exactly one Gate_Window as the Right_Window, each of the three Gate_Windows with an equal chance of one third.
9. WHEN a Round starts, including each Round that starts after a timeout or after a return from the Crossroads_Outcome or the Yaga_Outcome, THE Round_Logic SHALL choose the Right_Window anew and independently of the Right_Window of any previous Round.
10. THE Wizard_Road_Screen SHALL keep the three Gate_Windows, their words, their percent counters, the hint and the Candle_Timer fully visible and uncut on a phone portrait screen of 360 by 640 logical pixels and on a laptop screen of 1280 by 800 logical pixels, with no overlap between any two of these elements.
11. THE Wizard_Road_Screen SHALL show no control at the bottom of the screen other than the hint text.
12. IF the device cannot sustain the Star_Space animation, THEN THE Wizard_Road_Screen SHALL keep the sky, the three Gate_Windows and the Candle_Timer visible and usable, with the animation allowed to run at a lower frame rate and no part of the stage left blank or frozen.

### Requirement 5: Hold to open

**User Story:** As a player, I want to press and hold a window until it fills to 100%, so that choosing a gate takes a little courage.

#### Acceptance Criteria

1. THE Wizard_Road_Screen SHALL make the hold area of each Gate_Window at least 44 by 44 logical pixels on every layout.
2. WHEN the player presses a Gate_Window while no Hold is active and the Round is running, THE Wizard_Road_Screen SHALL start a Hold on that window, SHALL show a soft glow under the finger or pointer that grows in size while the Hold continues, and SHALL show a Hold_Percent counter inside the window that starts at 0%.
3. WHILE a Hold continues, THE Round_Logic SHALL raise the Hold_Percent from 0 to 100 in steps of the percent step from the Wizard_Road_Config (10), so that 100% is reached 2.0 s (Hold_Time) after the press, with each step lasting 0.2 s, within a tolerance of ±0.1 s.
4. WHILE a Hold continues, THE Wizard_Road_Screen SHALL raise the light brightness of the held Gate_Window with every step of the Hold_Percent, so that the brightness at 100% is higher than at 0% and never drops while the Hold continues.
5. WHILE a Hold continues, THE Round_Logic SHALL keep the Hold_Percent between 0 and 100 inclusive, as a multiple of the percent step.
6. WHILE one Gate_Window is held, THE Round_Logic SHALL ignore presses on the other Gate_Windows, and the Hold_Percent, glow and light of the held window SHALL stay unchanged by those presses.
7. WHEN the player releases the press before the Hold_Percent reaches 100, THE Round_Logic SHALL set the Hold_Percent back to 0, THE Wizard_Road_Screen SHALL fade the glow out within 0.5 s, SHALL show the Hold_Hint_Bubble with the text "Hold until 100%!" near that Gate_Window, SHALL keep the Round and the Candle_Timer running, and SHALL leave Points unchanged.
8. WHEN the pointer or finger moves off the held Gate_Window before the Hold_Percent reaches 100, THE Round_Logic SHALL cancel the Hold in the same way as a release in criterion 7.
9. WHEN a Hold has been cancelled or released early, THE Wizard_Road_Screen SHALL accept a new press on any Gate_Window within 0.1 s, and the new Hold SHALL start at 0%.
10. WHEN the Hold_Percent reaches 100, THE Round_Logic SHALL end the Round, THE Wizard_Road_Screen SHALL stop the Candle_Timer and SHALL ignore further presses on all Gate_Windows, and the outcome SHALL follow Requirement 7 when the held window is the Right_Window and Requirement 10 when it is a Wrong_Window.
11. IF the Candle_Timer runs out while a Hold is active, THEN THE Round_Logic SHALL cancel the Hold, set the Hold_Percent to 0, and hand the outcome of the Round to the timeout behavior of Requirement 6.
12. THE Wizard_Road_Screen SHALL show the Hold_Percent with the same pace and the same steps when the sound is off.

### Requirement 6: Timeout in the star space

**User Story:** As a player, I want a gentle timer, so that a slow choice only reshuffles the gates and never punishes me.

#### Acceptance Criteria

1. WHEN the Candle_Timer reaches 0 seconds during a Round, THE Wizard_Road_Screen SHALL play `wind_howl` once, SHALL flicker the three Gate_Windows out, and SHALL cancel any running Hold.
2. WHILE the Gate_Windows are flickering out after a timeout, THE Wizard_Road_Screen SHALL ignore taps and holds on the Gate_Windows.
3. WHEN the Gate_Windows have finished flickering out after a timeout, THE Wizard_Road_Screen SHALL show three new Gate_Windows with a newly chosen Right_Window and SHALL restart the Candle_Timer from the full candle seconds value in the Wizard_Road_Config.
4. WHEN a timeout happens, THE Round_Logic SHALL leave Points unchanged and SHALL leave the count of completed Rounds unchanged.
5. IF the sound is switched off when a timeout happens, THEN THE Wizard_Road_Screen SHALL skip `wind_howl` and SHALL still flicker out, reshuffle and restart the Candle_Timer.
6. WHEN a timeout cancels a running Hold, THE Wizard_Road_Screen SHALL discard the Hold progress so that the new Round starts with no Hold in progress.

### Requirement 7: The right window opens the laboratory

**User Story:** As a player, I want the light inside the right window to swell and carry me to the Wizard's laboratory, so that the reward feels magical and never blinds me.

#### Acceptance Criteria

1. WHEN a Hold on the Right_Window reaches 100%, THE Wizard_Road_Screen SHALL open the window wide and, while playing `veil_shimmer` once, SHALL let the light inside the chosen window swell and spread out from the window in the window's own colour (violet, teal or deep blue) with soft glowing edges and a few sparkles until it fills the screen, in `open.glowMs` (about 500 ms); at its peak the colour SHALL never be stronger than 70% and SHALL never be plain white or grey; the Wizard_Lab_Screen SHALL then fade in through that coloured light in `open.fadeMs` (about 700 ms). The star space and the windows SHALL stay on screen until the fade has ended, so that no frame is black, grey or a single flat colour at more than 70% brightness.
2. WHEN the Wizard_Lab_Screen opens and `wizard_lab_inside.webp` can be decoded, THE Wizard_Lab_Screen SHALL show `wizard_lab_inside.webp` scaled to the full screen height with cover fit and SHALL show zero Placeholder_Widget instances.
3. IF `wizard_lab_inside.webp` cannot be loaded or decoded, THEN THE Wizard_Lab_Screen SHALL show one Placeholder_Widget with a text label in place of the picture, SHALL keep the Top_Bar visible, and SHALL remain on the Wizard_Lab_Screen without navigating away.
4. WHILE the Wizard_Lab_Screen is shown, THE Wizard_Lab_Screen SHALL let the player drag horizontally to look around, SHALL keep the pan position within the left and right edges of the picture, and SHALL leave the pan position where the player releases it, in the same way as the Yaga_Hut_Screen.
5. WHILE the Wizard_Lab_Screen is shown on a screen with an aspect ratio (width / height) below 1.0 and the player has not dragged, THE Wizard_Lab_Screen SHALL pan automatically between the window on the left and the cauldron on the right at the pan positions taken from the Wizard_Road_Config, using the same speed as the Yaga_Hut_Screen, and SHALL stop the automatic pan as soon as the player starts a drag.
6. WHEN the Wizard_Lab_Screen opens, THE Wizard_Lab_Screen SHALL show the hint "‹ drag to look around ›" in the same way as the Yaga_Hut_Screen.
7. THE Wizard_Lab_Screen SHALL show the Top_Bar with the Book button, and SHALL show no other control.
8. THE Wizard_Lab_Screen SHALL remain on this scene until the player leaves it through the Top_Bar, without any automatic navigation.
9. WHILE the sound is off, THE Wizard_Road_Screen SHALL show the coloured light and the fade with the same durations as when the sound is on, without playing `veil_shimmer`.

### Requirement 8: The Wizard appears in the laboratory

**User Story:** As a player, I want the Wizard to step out of a glowing mist on the rug and welcome me, so that I feel received in his home.

#### Acceptance Criteria

1. WHEN the Wizard_Lab_Screen has opened, THE Wizard_Lab_Screen SHALL show the Lab_Mist swirling up on the rug in the centre of the picture, in the same style as the Tower_Mist, within 500 ms of the screen opening.
2. WHEN the Lab_Mist is shown, THE Wizard_Lab_Screen SHALL fade in `wizard_greet.webp` out of the mist from fully transparent to fully opaque over 1 second (tolerance ±200 ms), standing with his feet on the rug at the position from the Wizard_Road_Config, with a size given as a fraction of the picture height in the Wizard_Road_Config, scaled uniformly without stretching.
3. WHEN the Wizard has fully appeared (opacity 100%), THE Wizard_Lab_Screen SHALL thin the Lab_Mist away over 1 to 2 seconds until its opacity reaches 0% and it is no longer visible.
4. WHEN the Wizard has fully appeared (opacity 100%), THE Wizard_Lab_Screen SHALL show a Speech_Bubble of the Wizard, play the sound `voice_wizard` once when the bubble starts typing, and type out the text "Welcome to my laboratory, little apprentice! Mind the potions." letter by letter.
5. WHEN the Wizard's Speech_Bubble is done or skipped by a tap, THE Wizard_Lab_Screen SHALL close it, stop `voice_wizard`, show a Speech_Bubble of the Apprentice, play the sound `apprentice_oh` once when the bubble starts typing, and type out the text "Wow… stars, potions, and a skeleton reading a book!".
6. THE Wizard_Lab_Screen SHALL play at most one voice sound at any moment, and SHALL start the next speaker's Speech_Bubble and sound only after the previous Speech_Bubble is done or skipped.
7. THE Wizard_Lab_Screen SHALL place each Speech_Bubble so that it does not overlap the Wizard's sprite bounds or any other visible Speech_Bubble on the four supported layouts (phone portrait, tablet portrait, landscape, phone landscape), with the Wizard's bubble beside him with its tail pointing at him, and the Apprentice's bubble at the bottom centre with its tail pointing down.
8. IF the sound `voice_wizard` or `apprentice_oh` fails to load or sound is switched off, THEN THE Wizard_Lab_Screen SHALL still show and type out the Speech_Bubble text without sound and SHALL continue the sequence to the next speaker.
9. IF `wizard_greet.webp` is missing or fails to load, THEN THE Wizard_Lab_Screen SHALL show a coloured labelled placeholder at the Wizard's configured position and size and SHALL continue the sequence as normal.

### Requirement 9: Life in the laboratory

**User Story:** As a player, I want the laboratory to feel alive with flames, steam, ghosts and hopping pumpkins, so that the room is cozy and playful.

#### Acceptance Criteria

1. WHILE the Wizard_Lab_Screen is shown, THE Wizard_Lab_Screen SHALL flicker every candle flame with a warm glow at the candle anchors from the Wizard_Road_Config, changing each flame's glow intensity continuously at a cycle of 0.5 to 2 seconds per flame.
2. WHILE the Wizard_Lab_Screen is shown, THE Wizard_Lab_Screen SHALL flicker blue flames under the cauldron and SHALL let green steam rise and curl slowly above the cauldron at the cauldron anchor from the Wizard_Road_Config, with each steam puff rising for 3 to 6 seconds and fading out before it disappears.
3. WHILE the Wizard_Lab_Screen is shown, THE Wizard_Lab_Screen SHALL shimmer the moonbeam from the window at the window beam anchor from the Wizard_Road_Config and SHALL float 5 to 12 small sparkles in the moonbeam.
4. WHILE the Wizard_Lab_Screen is shown, THE Wizard_Lab_Screen SHALL pulse a soft orange glow on every painted jack-o'-lantern at the pumpkin anchors from the Wizard_Road_Config, at a cycle of 2 to 4 seconds per pumpkin.
5. WHILE the Wizard_Lab_Screen is shown, THE Wizard_Lab_Screen SHALL let 2 to 3 small white ghosts, drawn from the ghost_fly frames or `ghost_flying_cutout`, drift slowly around the room on wavy paths, with each ghost starting a new drift after a pause of 2 to 10 seconds and crossing the room in 8 to 20 seconds.
6. WHILE the Wizard_Lab_Screen is shown, THE Wizard_Lab_Screen SHALL show two bats hanging from the ceiling beam by the top edge of `bat_hang.webp` (feet up, head down, wings folded, the picture is not turned) at two anchors from the Wizard_Road_Config (one left and one right of the chandelier) and swaying slowly. Every 8 to 15 seconds (random) one bat SHALL drop off, swap to `bat_fly_side.webp` (mirrored to match the flight direction) and fly a short loop under the ceiling for 3 to 6 seconds, using `bat_fly.webp` for the part of the loop that comes towards the viewer, with its wings flapping by scaling their height between 0.8 and 1.0 about 6 times per second, and then swap back to `bat_hang.webp` at its anchor. A bat SHALL never fly with folded wings and never fly upside down. Only one bat flies at a time, a bat SHALL never fly over the Wizard's face, and no bat SHALL drop off while a Speech_Bubble is open.
7. WHILE the Wizard_Lab_Screen is shown, THE Wizard_Lab_Screen SHALL show 2 to 3 small jack-o'-lanterns (about 7% of the picture height), played from the frames `jack_01` to `jack_70` at 12 fps as a ping-pong loop (1 to 70 and back, no jump), each starting at a random frame, standing on the floor at the left side (near the table) and the right side (near the hearth) at positions from the Wizard_Road_Config, and never inside the Wizard's area (his feet, body and a margin around him). Each pumpkin SHALL have a soft warm orange glow on the floor pulsing a little with the candle. The pumpkins SHALL hop now and then with a squash before the jump, a stretch in the air and a squash on landing, lasting 0.4 to 0.8 seconds, with a soft shadow that shrinks while the pumpkin is in the air, after random pauses of 2 to 6 seconds, never two at the same time, and the candle animation SHALL keep playing during the hop. The hopping pumpkins SHALL NOT be drawn in code.
8. WHILE the Wizard_Lab_Screen is shown, THE Wizard_Lab_Screen SHALL float 10 to 20 magical sparkles in the air, each drifting for 3 to 8 seconds and fading in and out.
9. THE Lab_Life SHALL be decorative only and SHALL let every tap and drag pass through to the Wizard_Lab_Screen and the Top_Bar, so that a tap on any Lab_Life item triggers no action of its own.
10. THE Lab_Life SHALL keep every position as a fraction of the picture and every item scaled uniformly with the picture, with the positions taken from the Wizard_Road_Config, so that an item stays on the same spot of the picture on phone portrait, tablet portrait, landscape and phone landscape layouts.
11. THE Lab_Life SHALL use at most 60 animated items in total and one shared animation clock where possible, so that the scene stays smooth in Chrome on a 2014 Intel laptop at 1280 by 800.
12. IF a picture used by the Lab_Life cannot be decoded, THEN THE Wizard_Lab_Screen SHALL skip that item or show the Placeholder_Widget in its place, SHALL keep the rest of the Lab_Life running, and SHALL show no error message to the player.
13. WHILE the Wizard_Lab_Screen is not shown, THE Lab_Life SHALL stop all of its animations and release its animation clock.

### Requirement 10: A wrong window

**User Story:** As a player, I want a wrong gate to cost one point and lead to a funny detour, so that mistakes are playful and never cruel.

#### Acceptance Criteria

1. WHEN a Hold on a Wrong_Window reaches 100%, THE Wizard_Road_Screen SHALL play `spell_wrong` once, SHALL show the window cracking with light for 0.6 seconds, SHALL then show the window going dark, and SHALL flash the screen to black for 0.3 seconds.
2. WHEN a Hold on a Wrong_Window reaches 100%, THE Round_Logic SHALL deduct 1 point exactly once for that Hold, and THE Wizard_Road_Screen SHALL show the usual points animation with a value of -1.
3. IF the Points are 0 when a Wrong_Window is chosen, THEN THE Round_Logic SHALL keep the Points at 0, THE Wizard_Road_Screen SHALL NOT show the negative points animation, and THE Wizard_Road_Screen SHALL still run the Wrong_Outcome.
4. THE Round_Logic SHALL keep the Points at 0 or higher after any series of Wrong_Windows.
5. WHEN a Wrong_Window has been chosen, THE Round_Logic SHALL choose the Crossroads_Outcome or the Yaga_Outcome at random, each with a probability of 0.5, as long as the Trip has not been at Baba Yaga's yet, and SHALL make the choice exactly once per chosen Wrong_Window.
5a. WHEN the Yaga_Outcome has been chosen once on a Trip, THE Round_Logic SHALL choose the Crossroads_Outcome for every later Wrong_Window of that Trip, until the player reaches the Wizard_Lab_Screen or goes back to the title screen, which starts a new Trip. The Yaga_Outcome SHALL therefore appear at most once per Trip.
6. WHILE a Wrong_Outcome is running, THE Wizard_Road_Screen SHALL ignore all presses and Holds on the Gate_Windows, from the moment the Hold reaches 100% until the Wrong_Outcome ends, and SHALL NOT deduct further Points for them.
7. WHILE the sound is off, THE Wizard_Road_Screen SHALL show the Wrong_Outcome with the same visuals and the same durations as when the sound is on, and SHALL play no sound.

### Requirement 11: The Crossroads_Outcome

**User Story:** As a player, I want to be teased by a helper at the crossroads after a wrong gate, so that I know what happened and can try again.

#### Acceptance Criteria

1. WHEN the Crossroads_Outcome is chosen, THE Wizard_Road_Screen SHALL fade to the Crossroads_Return within 1 second, with the ambient life on and without the story replay.
2. WHEN the Crossroads_Return is shown after the Crossroads_Outcome, THE crossroads screen SHALL show one Speech_Bubble of one Helper, chosen at random with equal chance between the Dragon and the Forest Keeper, with one line, chosen at random with equal chance from: "The stars winked at you and threw you out! Try again.", "Wrong gate, little one! The Wizard's tower plays tricks.", "Back so soon? The comets are still laughing!".
3. WHEN the Helper's Speech_Bubble finishes its on-screen time (at least 5 seconds), is skipped by a tap, or is closed with ✕, THE crossroads screen SHALL make the Wizard_Sign glow, and the Wizard_Sign SHALL keep glowing until the player taps it or leaves the crossroads screen.
4. WHEN the player taps the glowing Wizard_Sign, THE App SHALL open the Wizard_Road_Screen directly at the Star_Space stage, skipping the path_wizard clip and the Tower_Stage.
5. IF the Wizard_Road_Config holds no Helper lines for this outcome, THEN THE crossroads screen SHALL show no Speech_Bubble and SHALL make the Wizard_Sign glow within 500 milliseconds of the Crossroads_Return being shown.
6. WHILE the Helper's Speech_Bubble is on screen, THE crossroads screen SHALL keep the Wizard_Sign not glowing and SHALL not open the Wizard_Road_Screen when the Wizard_Sign is tapped.
7. THE crossroads screen SHALL keep its existing behaviour for every other case unchanged.

### Requirement 12: The Yaga_Outcome

**User Story:** As a player, I want to land in Baba Yaga's hut by mistake and be kicked out in cartoon style, so that a wrong turn is funny instead of frustrating.

#### Acceptance Criteria

1. WHEN the Yaga_Outcome is chosen, THE Wizard_Road_Screen SHALL fade to `assets/images/yaga_road/yaga_hut_inside.webp` with cover fit and centre alignment, over a fade duration taken from the Wizard_Road_Config (between 0.3 s and 1.0 s).
2. WHEN the hut picture is shown, THE Wizard_Road_Screen SHALL play `creak` once (only while sound is on) and SHALL slide Baba Yaga in from the left edge, facing right, on the frame `yaga_swing_01`, with her feet on the floor, in the slide time from the Wizard_Road_Config (about 400 ms) and without a bouncing walk, with the figure size taken from the Wizard_Road_Config, until she reaches her stop position.
3. WHEN Baba Yaga has stopped, THE Wizard_Road_Screen SHALL show a Speech_Bubble of Baba Yaga beside her face on the right side (never on her head or body), SHALL play `laugh_witch_cackle` once when the typing starts (only while sound is on), and SHALL show the text "Who let you in?! This is my hut, not the Wizard's tower! Out you go!".
4. WHEN Baba Yaga's Speech_Bubble is done or skipped by a tap, THE Wizard_Road_Screen SHALL run the Yaga_Kick exactly once.
5. THE Yaga_Kick SHALL consist, in this order, of the swing frames `yaga_swing_01` to `yaga_swing_37` played once at 12 fps (staying on frame 37), and then, on frame 37, the hit: `bam` plays (only while sound is on); a comic "BAM!" burst pops at the spoon head (the BAM anchor from the Wizard_Road_Config) with a quick scale 0 to 1.2 to 1 in about 250 ms; for about 600 ms the burst and the screen flicker and crackle with 3 to 4 quick white flashes, the rays jitter a little in length and angle and small sparks fly off the tips; the screen jolts; and then the whole picture rotates and flies off to the right until it is fully outside the visible screen. The burst is a spiky star with many triangular rays of different lengths, a bright yellow fill with a white inner part, a thick red-orange outline and a dark outer edge, with the word "BAM!" in big bold letters in the centre. The word is the text key `bonk`.
6. THE Yaga_Kick SHALL use no magic glow; the white flashes, jitter and sparks of the BAM burst are the only effects.
7. THE Yaga_Kick SHALL keep the screen jolt within the amplitude from the Wizard_Road_Config, SHALL make the jolt last no more than 0.4 s, and SHALL return the jolt offset to zero when the jolt has finished.
8. WHEN the Yaga_Kick has finished, THE Wizard_Road_Screen SHALL fade to the Crossroads_Return with the ambient life on and without the story replay.
9. WHEN the Crossroads_Return is shown after the Yaga_Outcome, THE crossroads screen SHALL show a Speech_Bubble of a Helper chosen at random between the Dragon and the Forest Keeper, with one line chosen at random from: "Ha! Baba Yaga's spoon is faster than any spell!", "You knocked on the wrong door. The Wizard is THAT way!".
10. WHEN the Helper's Speech_Bubble is done or skipped by a tap, THE crossroads screen SHALL make the Wizard_Sign glow, and WHEN the player taps the glowing Wizard_Sign, THE App SHALL open the Wizard_Road_Screen directly at the Star_Space stage.
11. THE Wizard_Road_Screen SHALL show the Yaga_Outcome with no Placeholder_Widget when the pictures can be decoded.
12. IF a picture of the Yaga_Outcome cannot be decoded, THEN THE Wizard_Road_Screen SHALL show a Placeholder_Widget at the position and size of the missing item and SHALL continue the sequence through criteria 2 to 8 without stopping.
13. IF a sound of the Yaga_Outcome cannot be played or sound is off, THEN THE Wizard_Road_Screen SHALL continue the sequence silently with the same timings and without an error shown to the player.
14. WHEN the player taps while Baba Yaga is sliding in or while the Yaga_Kick is running, THE Wizard_Road_Screen SHALL ignore the tap and SHALL NOT skip, restart or repeat any step of the sequence.

### Requirement 13: Layout, input, sound and performance

**User Story:** As a player on a phone or an old laptop, I want the scene to fit my screen and run smoothly, so that nothing is cut off or slow.

#### Acceptance Criteria

1. THE Wizard_Road_Screen and THE Wizard_Lab_Screen SHALL fill the whole screen with their backdrop using cover fit, with 0 px of letterbox bars and a uniform scale (the same scale factor on both axes), at every aspect ratio from 9:19.5 (portrait phone) to 19.5:9 (landscape phone).
2. THE Wizard_Road_Screen and THE Wizard_Lab_Screen SHALL convert every anchor from a fraction of the picture (x and y each from 0 to 1) to a screen position with the same cover transform as the picture, so that an item stays on the same picture spot when the window is resized.
3. THE Wizard_Road_Screen and THE Wizard_Lab_Screen SHALL keep every tappable control, including the Top_Bar buttons, at least 44 by 44 logical pixels, regardless of scene scale and screen size.
4. THE Wizard_Road_Screen and THE Wizard_Lab_Screen SHALL place the Top_Bar across the top of the screen, inside the safe area, with the Book button at the right end, and SHALL show no game control at the bottom of the screen other than the hint text and the player's Speech_Bubble.
5. WHILE the sound toggle is on, THE Wizard_Road_Screen and THE Wizard_Lab_Screen SHALL allow their sounds to play.
6. WHEN the sound toggle is switched off, THE Wizard_Road_Screen and THE Wizard_Lab_Screen SHALL stop all sounds they have started within 200 ms and SHALL start no new sound until the toggle is switched on again.
7. WHEN a new voice sound starts, THE Wizard_Road_Screen and THE Wizard_Lab_Screen SHALL ensure that no other voice sound is playing, so that at most one voice sound plays at any moment.
8. WHEN the player leaves the Wizard_Road_Screen or the Wizard_Lab_Screen, THE screen SHALL cancel all its timers and animations and SHALL stop all its sounds, so that none of them run after the screen has closed.
9. THE Wizard_Road_Screen and THE Wizard_Lab_Screen SHALL use only frame swaps, fades, simple transforms and code-drawn effects, with no video and no heavy shaders.
10. WHILE the Wizard_Road_Screen is shown in Chrome on a 1280 by 800 laptop screen, THE Wizard_Road_Screen SHALL keep animations running at 30 frames per second or more.
11. IF a backdrop or item image is missing, THEN THE Wizard_Road_Screen and THE Wizard_Lab_Screen SHALL draw a colored labeled placeholder at the item's anchor and size, and SHALL keep the screen usable.

### Requirement 14: Configuration parsing

**User Story:** As the author, I want a safe and exact config file, so that a mistake in the file never breaks the game silently.

#### Acceptance Criteria

1. WHEN a valid Wizard_Road_Config is provided, THE Wizard_Road_Config parser SHALL parse it into a typed configuration object, return no error, and replace the last good configuration with the new object.
2. IF the Wizard_Road_Config lacks a required field or holds a value out of its allowed range, THEN THE parser SHALL return an error that names every offending field and states for each one whether it is missing or invalid, SHALL return no configuration object, and SHALL keep the last good configuration unchanged.
3. IF the provided content is not well-formed JSON, THEN THE parser SHALL return an error indicating that the content cannot be read as JSON, SHALL return no configuration object, and SHALL keep the last good configuration unchanged.
4. THE Wizard_Road_Config printer SHALL write a configuration object back into valid Wizard_Road_Config JSON that the parser accepts without error.
5. FOR ALL valid configuration objects, parsing the printed JSON SHALL produce a configuration object equal to the original in every field (same text strings character for character, same numbers, same list items in the same order), as the round-trip property.
6. THE parser SHALL return every player-facing text exactly as stored, character for character, with the same punctuation, case and spacing, and no trimming, shortening or rewording.
7. IF a player-facing text key is missing from the Wizard_Road_Config, THEN THE parser SHALL return the text `TODO: text from author` for that key, SHALL still return a configuration object, and SHALL leave all other texts unchanged.

### Requirement 15: Tests and checks

**User Story:** As the author, I want the new scene covered by tests, so that I can trust it after later changes.

#### Acceptance Criteria

1. THE Test_Suite SHALL include a widget test that taps the Right_Card in the Tower_Stage and checks that, after the transition finishes, the Star_Space is shown with exactly three Gate_Windows.
2. THE Test_Suite SHALL include a widget test that holds the Right_Window until the Hold_Percent reaches 100% and checks that the Wizard_Lab_Screen opens, shows an `Image` of `wizard_lab_inside.webp`, and contains zero Placeholder_Widget.
3. THE Test_Suite SHALL include a widget test that holds a Gate_Window until the Hold_Percent is 50%, releases it, and checks that the Round keeps running (no outcome screen is shown and the Round timer is still counting), the Hold_Percent is 0, and the text "Hold until 100%!" is shown.
4. THE Test_Suite SHALL include a widget test that forces the Yaga_Outcome and checks that the flow ends at the crossroads with the Wizard_Sign glowing and no other screen of the flow left on the navigation stack.
5. THE Test_Suite SHALL include a property-based test that runs 3,000 Rounds for each of at least 20 different seeds and checks that the Right_Window is chosen with an equal chance of one third, that the share of each Gate_Window is within 28% to 39% over the 3,000 Rounds, and that every Gate_Window wins at least once in every window of 100 consecutive Rounds.
6. THE Test_Suite SHALL include a property-based test that runs at least 100 generated hold, release and cancel sequences and checks that the Hold_Percent only rises in steps of 10 while held, never exceeds 100, and goes back to 0 on a release or a cancel before 100.
7. THE Test_Suite SHALL include a property-based test that runs at least 100 generated series of 1 to 50 Wrong_Windows and checks that the Points are never below 0 after any step of any series.
8. THE Test_Suite SHALL include a property-based test that checks that, over 400 seeded draws on fresh Trips, each Wrong_Outcome occurs in 40% to 60% of the draws, and a property-based test that checks that in any series of Wrong_Windows on one Trip the Yaga_Outcome appears at most once and that a reset starts a new Trip.
9. THE Test_Suite SHALL include a property-based test that runs at least 100 generated valid configurations and checks, for the configuration round trip of Requirement 14, that saving and then loading a configuration returns a value equal to the original.
10. IF a property-based test fails, THEN THE Test_Suite SHALL print the random seed that produced the failure together with the test name in the test output, so that the failing run can be repeated with the same seed.
11. WHEN the work is finished, THE project SHALL report 0 issues from `flutter analyze` and 0 failing tests from `flutter test`.
12. THE project SHALL contain no Cyrillic characters (Unicode range U+0400 to U+04FF) in code, comments, asset names or data files, SHALL add no new package, and SHALL keep the SDK constraint `>=3.1.5 <4.0.0`.
