# Requirements Document

## Change of 12 November: real fog, and steam over the cauldron

The fog looked like "lost focus" even at its maximum numbers: one flat haze, and fading it as a whole showed the hut after the first step.

- **R-F1.** THE road fog SHALL be 3 to 4 layers of big soft overlapping billows (light ones with moonlit rims, shaded ones for depth) rolling and drifting at different speeds over a dark blue-grey body, denser in the middle and the lower part, with the road just in front of the player clear.
- **R-F2.** AT the start THE far part of the road (the upper half of the screen, hut included) SHALL be fully covered (alpha 255).
- **R-F3.** WITH every step THE fog SHALL open: the strength never goes up, the billows part to the sides and a clearing opens near the road. After the three steps the hut is still only a ghost behind the fog; it is seen fully only after the trial.
- **R-F4.** THE cap `kMaxFogOpacity` (0.9) is removed. Config ranges: `startOpacity` 0.8 to 1.0, `reducePerStep` 0.1 to 0.3, 3 to 4 layers, per layer `billows` 3 to 10 and `size` 0.1 to 0.5 (fraction of the screen width). The fog stays code-drawn, with a fixed number of gradients and no blur.
- **R-S1.** THE steam over Baba Yaga's cauldron SHALL be soft, thin, curling wisps that rise, sway, widen and fade, with a slight green tint from the brew, never with hard edges, with at most `hut.steamParticles` wisps. The kitchen's steam is not changed.


## Introduction

This feature continues the game right after the player taps "To Baba Yaga" at the crossroads and the path_yaga clip ends. `Routes.yaga` opens a new `YagaRoadScreen`. The player walks the forest road in fog, the light dies, three creatures hang on ropes in the dark, and the player pulls the right one to open the glade with the hut on chicken legs. The player speaks the spell, the hut turns its door to the player, and the door opens onto the new `YagaHutScreen` (which replaces `YagaPlaceholderScreen`). A wrong creature costs one point and sends the player back to the crossroads or onto the Wizard's road.

All timings, positions, counts, file names, clip names, fps values and the wrong-outcome lines live in `assets/data/scenes/yaga_road.json`, so the author can tune them without code. All player-facing text is copied word for word from the author's request, goes through the on-the-fly translator like all other text, and is kept in the data files, not in widgets. Everything that already works stays as it is. Target: Flutter 3.13.9 / Dart 3.1, light enough for an old laptop (frame swaps, fades, simple transforms, code-drawn effects with few items). Nothing is committed or pushed.

## Glossary

- **Yaga_Road_Screen**: The new screen opened by `Routes.yaga`. It runs the road, darkness, ropes and glade stages.
- **Yaga_Hut_Screen**: The new screen that shows the inside of Baba Yaga's hut. It replaces `YagaPlaceholderScreen`.
- **Wizard_Road_View**: The stage of the Yaga_Road_Screen that shows `wizard_road_bg.webp` (the Wizard's road and castle) after a wrong creature.
- **Road_Config**: The file `assets/data/scenes/yaga_road.json`.
- **Apprentice**: The player character, who has no body on screen; speaks in a gold-rimmed bubble at the bottom centre.
- **Fog_Layer**: A code-drawn, softly swaying layer of mist over the road picture.
- **Footprint_Painter**: The existing glowing footprint painter from the intro.
- **Hand_Print**: A glowing hand print drawn in the same glow style as the footprints.
- **Rope_Creature**: One of the three creatures on a rope: the spider (code-drawn), the bat (`creature_bat.webp`) or the ghost (`creature_ghost.webp`).
- **Right_Creature**: The single Rope_Creature of a round that opens the glade when pulled.
- **Round**: One coming-down of the three ropes, from the moment the ropes appear until a right pull, a wrong pull or a timeout.
- **Pull**: A vertical drag that starts on a Rope_Creature or its rope and moves downward.
- **Pull_Distance**: The minimum downward drag length, from Road_Config, that counts as a successful Pull.
- **Candle_Timer**: The existing `CandleTimer`.
- **Points**: The player's point total, shown with the usual points animation; never below 0.
- **Glade**: The stage with the `hut_wait` loop, then the `hut_turn` clip.
- **Hut_Door**: The glowing, pulsing tappable door anchor in the last frame of `hut_turn`.
- **Spell_Bubble**: The tappable, gently pulsing bubble with the spell text.
- **Crossroads_Return**: The crossroads screen shown with ambient life on and without the story replay.
- **Helper**: The Dragon or the Forest Keeper at the crossroads.
- **Baba_Yaga_Sign**: The "To Baba Yaga" sign at the crossroads.
- **Wizard_Sign**: The "To the Wizard" sign at the crossroads.
- **Top_Bar**: The shared thin top bar with the globe, sound and Book controls.
- **Speech_Bubble**: The existing frosted-glass bubble with per-speaker rim, tail and voice sounds.
- **Voice_Sound**: The sound that belongs to a speaker or a line, as defined in the dialogue data.
- **Preloader**: The existing image preloading mechanism.
- **Round_Logic**: The UI-free logic class in `lib/game/` that holds the Round state, the Right_Creature choice and the Points changes.
- **Test_Suite**: The automated tests under `test/`.

## Requirements

### Requirement 1: Route, assets and configuration

**User Story:** As the author, I want the road scene driven by a data file, so that I can tune timings, positions and names without touching code.

#### Acceptance Criteria

1. WHEN `Routes.yaga` is opened, THE App SHALL show the Yaga_Road_Screen within 1 second of the route change, and THE Yaga_Road_Screen SHALL start at its first stage (before the ropes stage) unless the debug jump in criterion 8 or a return from the crossroads was used.
2. THE Road_Config SHALL define the fog layers, the footprint points, the Hand_Print points, the rope x-positions and lengths, the climb speed, the climb ramp-up time, the delay between creature appearances, the tap tolerance, the Pull_Distance, the timer seconds (10), the wrong-outcome lines, the door anchor, the Wizard balcony anchor, the clip names and the fps values, with every position expressed as a fraction in the range 0 to 1, every duration in seconds, every speed in a stated unit, and every fps value as a whole number from 1 to 60.
3. THE Yaga_Road_Screen SHALL read every position, timing, count and file name from the Road_Config, and THE Yaga_Road_Screen SHALL contain no hard-coded position, timing, count or file name.
4. THE `pubspec.yaml` SHALL list the folder `assets/images/yaga_road/`, and WHEN `flutter analyze` is run, THE project SHALL report 0 errors.
5. THE Yaga_Hut_Screen SHALL replace `YagaPlaceholderScreen`, and THE App SHALL contain no reference to `YagaPlaceholderScreen` in any source file, route or test.
6. THE Yaga_Road_Screen SHALL keep the player-facing texts word for word as given by the author, with the same punctuation, in data files, and WHEN a text is shown, THE Yaga_Road_Screen SHALL pass it through the existing translator.
7. IF the Road_Config is missing, cannot be parsed, or lacks a required field listed in criterion 2, THEN THE Yaga_Road_Screen SHALL navigate the player back to the crossroads within 2 seconds, SHALL NOT show a blank or partially built road scene, and SHALL leave previously saved progress unchanged.
8. WHERE the debug transitions are enabled, THE App SHALL offer a debug jump that opens the Yaga_Road_Screen directly at the ropes stage, and WHERE the debug transitions are disabled, THE App SHALL NOT show the debug jump.
9. IF an image or clip named in the Road_Config cannot be loaded, THEN THE Yaga_Road_Screen SHALL draw a labeled colored placeholder at that item's configured position and size, and SHALL remain playable.

### Requirement 2: The road begins

**User Story:** As a player, I want to walk into a foggy forest road, so that the journey to Baba Yaga feels mysterious.

#### Acceptance Criteria

1. WHEN the Yaga_Road_Screen opens, THE Yaga_Road_Screen SHALL fade in `yaga_road_bg.webp` over 1000 ms, framed so that the lower part of the picture fills the screen and shows the start of the road, the path and the big pumpkins.
2. WHILE the Yaga_Road_Screen is open, THE Yaga_Road_Screen SHALL cover the upper 50% of the visible picture with the Fog_Layer so that the picture content in that area is not discernible.
3. WHILE the Yaga_Road_Screen is open, THE Fog_Layer SHALL be drawn in code, without image files, as at least 2 overlapping layers of soft mist, each swaying and drifting continuously at its own speed.
4. WHILE the Yaga_Road_Screen is open, THE Fog_Layer SHALL be drawn below the Top_Bar, so that the Top_Bar controls are never covered by mist.
5. WHEN the road stage starts, THE Apprentice SHALL walk exactly 3 steps, and THE Yaga_Road_Screen SHALL play the `footsteps` sound once per step, in time with that step.
6. WHEN each step happens, THE Footprint_Painter SHALL add exactly one glowing footprint, going away from the viewer, at the next unused footprint point from the Road_Config, so that 3 footprints are visible after the 3rd step.
7. WHEN each step happens, THE Yaga_Road_Screen SHALL move the camera forward and up the road by a gentle, smooth motion lasting between 400 ms and 800 ms, and THE Fog_Layer SHALL reduce its opacity by 5% to 10% of its starting opacity, so that it is still visible after the 3rd step.
8. THE Fog_Layer SHALL pass all taps and drags through to the controls below it, so that every control under the Fog_Layer responds as if the Fog_Layer were not present.
9. IF the Road_Config has fewer than 3 footprint points, THEN THE Footprint_Painter SHALL add a footprint only for each available point, and THE Apprentice SHALL still complete all 3 steps without error.
10. IF `yaga_road_bg.webp` is missing or fails to load, THEN THE Yaga_Road_Screen SHALL show a labeled placeholder in its place and SHALL continue the Fog_Layer, steps and footprints as normal.
11. IF the sound is switched off, THEN THE Yaga_Road_Screen SHALL NOT play the `footsteps` sound, and the 3 steps, footprints and camera motion SHALL still happen.

### Requirement 3: Darkness

**User Story:** As a player, I want the light to die suddenly, so that the road turns eerie and the next challenge feels earned.

#### Acceptance Criteria

1. WHEN the 3rd step has finished, THE Yaga_Road_Screen SHALL start `candle_out` and, at the same moment, darken the scene from its current brightness to full black over 0.8 seconds (tolerance ±0.1 seconds).
2. WHEN the scene is full black, THE Yaga_Road_Screen SHALL play `creak` once and, after `creak` has finished, play `wind_howl`, with the two sounds never overlapping.
3. WHEN `wind_howl` has started, THE Apprentice SHALL show a speech bubble that types out the text "Oh! Where did the light go? What's happening?" word for word, and THE Yaga_Road_Screen SHALL play `apprentice_oh` once when the bubble starts typing.
4. WHEN the Apprentice's bubble has finished or has been skipped by the player, THE Yaga_Road_Screen SHALL add 4 to 6 Hand_Prints one by one, 0.3 to 0.6 seconds apart, alternating between the left and right sides of the screen, each placed at its own Hand_Print point from the Road_Config, and the Hand_Prints SHALL stay visible for the rest of the darkness stage.
5. WHEN the last Hand_Print has appeared, THE Yaga_Road_Screen SHALL fly a ghost across the screen from one edge to the opposite edge in 2 to 4 seconds using the intro `ghost_fly` frames, play `ghost_whoosh` when the flight starts and `laugh_ghost_echo` once during the flight (never overlapping `ghost_whoosh`), and remove the ghost as soon as it has fully left the screen.
6. WHILE the darkness stage runs, THE Preloader SHALL load the `hut_wait` frames.
7. IF the `hut_wait` frames have not finished loading when the ghost has been removed, THEN THE Yaga_Road_Screen SHALL show a simple loading state and SHALL NOT continue until the frames are loaded.
8. IF a sound or frame listed in this requirement fails to load or the sound toggle is off, THEN THE Yaga_Road_Screen SHALL continue the sequence in the same order and timing, skipping only the unavailable sound (muted) or showing a labeled placeholder for the unavailable image.

### Requirement 4: Three ropes

**User Story:** As a player, I want to catch one of three creatures on ropes, so that I find the way to the hut by touch.

#### Acceptance Criteria

1. WHEN a Round starts, THE Yaga_Road_Screen SHALL lower three ropes of three pairwise different lengths from the top edge, with the spider, `creature_bat.webp` and `creature_ghost.webp` hanging on them from their top edge (one creature per rope), and the Candle_Timer SHALL start with the seconds from the Road_Config (10).
2. WHEN a Round starts, THE Yaga_Road_Screen SHALL choose exactly one of the three Rope_Creatures at random as the Right_Creature, each of the three having an equal chance of being chosen.
3. THE spider SHALL be drawn in code with moving legs, and the legs SHALL keep moving while the spider climbs, hangs or is dragged.
4. WHEN a Rope_Creature appears, THE Yaga_Road_Screen SHALL play `creature_squeak` once and show its bubble with the text "Pull me!", one creature after another, with the start of each creature's appearance separated from the previous one by the delay from the Road_Config, and with no two `creature_squeak` sounds playing at the same time.
5. WHILE a Round runs and a Rope_Creature is not held, THE Rope_Creature SHALL climb up its rope, starting at a speed lower than the climb speed from the Road_Config and reaching that climb speed after the ramp-up time from the Road_Config.
6. WHEN the player presses on a Rope_Creature or its rope and drags down with a finger or a mouse, THE Rope_Creature SHALL stop climbing and follow the pointer down, staying within its rope's length, until the pointer is released or the Pull_Distance is reached.
7. WHEN a short tap happens on a Rope_Creature or its rope (the pointer is released before moving down by the tap tolerance from the Road_Config), THE Yaga_Road_Screen SHALL leave the Round unchanged, with the Candle_Timer, the Right_Creature and the Points not changed.
8. IF the pointer is released before the downward drag reaches the Pull_Distance, THEN THE Rope_Creature SHALL play `rope_climb` once and scramble back up its rope, and the player SHALL be able to press on any Rope_Creature again right away.
9. WHEN the downward drag of a Rope_Creature reaches the Pull_Distance, THE Yaga_Road_Screen SHALL count the Pull as complete and end the Round, with the Candle_Timer stopped and no further pulls accepted in that Round, and the outcome SHALL follow Requirement 5 for the Right_Creature and Requirement 7 for any other creature.
10. IF the Candle_Timer reaches zero, THEN THE Yaga_Road_Screen SHALL make all creatures scramble up with `rope_climb`, play `wind_howl` once, lower three fresh ropes with a new random Right_Creature and restart the Candle_Timer from the Road_Config seconds, and SHALL keep the Points unchanged.
11. WHILE a Round runs, THE Yaga_Road_Screen SHALL keep ambient life (decorative moving elements) from blocking drags and taps, so that a press on a Rope_Creature or its rope is received by that creature or rope 100% of the time, whatever decorative element is drawn above it.
12. IF the Candle_Timer reaches zero while the player is holding a Rope_Creature, THEN THE Yaga_Road_Screen SHALL release that creature, apply the timeout behavior of criterion 10 and ignore the rest of that drag.
13. THE Yaga_Road_Screen SHALL count the wrong pulls in a row on the ropes stage, SHALL reset the count to 0 when the Right_Creature is pulled or when the player leaves the Yaga road for the title screen, and SHALL keep the count across timeouts, rounds and visits to the Wizard's road or the crossroads.
14. WHILE the count of wrong pulls in a row is at least the soft threshold from the Road_Config (2), THE Yaga_Road_Screen SHALL, in every next Round until the Right_Creature is pulled, give the Right_Creature (and only it) a soft hint: a faint warm glow around it, one small extra wiggle when it appears, and a tiny sparkle on its "Pull me!" bubble. The hint SHALL NOT show before that threshold, and the random choice of the Right_Creature SHALL stay unchanged.
15. WHILE the count of wrong pulls in a row is at least the strong threshold from the Road_Config (4), THE Yaga_Road_Screen SHALL make the glow of criterion 14 pulse clearly (stronger than the soft glow, at most the strong glow strength from the Road_Config). The thresholds, the glow strengths, the pulse time and the wiggle SHALL come from the Road_Config (`ropes.assist`).

### Requirement 5: The right creature and the glade

**User Story:** As a player, I want the right pull to open the glade, so that I am rewarded with the walking hut.

#### Acceptance Criteria

1. WHEN a completed Pull is on the Right_Creature, THE Yaga_Road_Screen SHALL play `drop_ripple` once and spread rings from the pulled rope across the darkness, with the first ring appearing within 200 ms of the Pull completing.
2. WHEN the rings spread, THE Yaga_Road_Screen SHALL open the darkness ring by ring onto the Glade over 1.5 to 3 seconds, ending on the `hut_wait` loop with the fog fully gone (no fog layer visible).
3. WHEN the Glade is shown, THE Yaga_Road_Screen SHALL play `laugh_witch_cackle` once, and only while the sound toggle is on.
4. WHEN `laugh_witch_cackle` has finished playing or the sound toggle is off, THE Apprentice SHALL say, with the `apprentice_hm` sound played once and not overlapping any other voice sound: "A hut on chicken legs… I know the words!"
5. WHEN the Apprentice has spoken, THE Yaga_Road_Screen SHALL show the Spell_Bubble with the text "Little hut, little hut, turn your back to the forest and your front to me!", tappable and gently pulsing, and SHALL keep it on screen until the player taps it.
6. WHEN the player taps the Spell_Bubble for the first time, THE Yaga_Road_Screen SHALL hide the Spell_Bubble, crossfade from the `hut_wait` loop into the `hut_turn` clip over 300 ms, and start `hut_stomp` once together with the first frame, at the fps from the Road_Config.
7. IF the player taps the Spell_Bubble again after the first tap, THEN THE Yaga_Road_Screen SHALL ignore the tap and keep the `hut_turn` clip playing without restarting it.
8. IF the `hut_turn` frames are not yet loaded when the player taps the Spell_Bubble, THEN THE Yaga_Road_Screen SHALL keep showing the `hut_wait` loop and the loading state until all `hut_turn` frames are loaded, and SHALL then start the crossfade and `hut_stomp`.
9. WHEN the `hut_turn` clip ends, THE Yaga_Road_Screen SHALL stay on its last frame until the player leaves the Yaga_Road_Screen, without looping.
10. WHILE the `hut_turn` last frame is shown, THE Hut_Door SHALL glow softly and pulse at the door anchor from the Road_Config, with one pulse cycle lasting 1 to 3 seconds.
11. WHILE the Glade runs, THE Preloader SHALL load the `hut_turn` frames, starting no later than when the Glade is shown.
12. IF the Pull is completed on any creature other than the Right_Creature, or the Pull is not completed, THEN THE Yaga_Road_Screen SHALL NOT open the Glade.
13. WHEN a completed Pull on the Right_Creature has opened the Glade, THE Yaga_Road_Screen SHALL NOT open the Glade again until the player leaves and re-enters the Yaga_Road_Screen.
14. WHEN the player leaves the Yaga_Road_Screen, THE Preloader SHALL evict the `hut_wait` and `hut_turn` frames from memory, and any playing Glade sound SHALL stop.

### Requirement 6: Inside the hut

**User Story:** As a player, I want to step into Baba Yaga's hut, so that the story reaches her kitchen.

#### Acceptance Criteria

1. WHEN the player taps the Hut_Door, THE Yaga_Road_Screen SHALL play `creak` once (only if sound is on) and fade to the Yaga_Hut_Screen over 500 to 1000 ms.
2. THE Yaga_Hut_Screen SHALL show `assets/images/yaga_road/yaga_hut_inside.webp` over the whole screen with no letterbox bars and no stretching, fitted with cover, and on screens with a width-to-height ratio below 1.0 SHALL keep the window and the fireplace fully visible.
3. WHILE the Yaga_Hut_Screen is open, THE Yaga_Hut_Screen SHALL draw in code a flickering fire under the cauldron with warm light on the floor, green steam rising slowly from the cauldron in a continuous loop, and a softly glowing jack-o'-lantern on the mantel, using no video and no more than 30 animated particles in total.
4. WHEN the Yaga_Hut_Screen opens, THE Apprentice SHALL say, with the `apprentice_oh` sound played once (only if sound is on): "So this is Baba Yaga's hut… It smells of herbs and smoke."
5. IF the `apprentice_oh` sound or the `creak` sound fails to load or play, THEN THE Yaga_Hut_Screen SHALL continue without that sound and show the same text and transition with no error shown to the player.
6. THE Yaga_Hut_Screen SHALL show the Top_Bar with the Book button, and the Top_Bar controls SHALL stay at least 44×44 px and tappable while the Apprentice speaks.
7. THE Yaga_Hut_Screen SHALL show no placeholder boxes, no yellow squares and no "coming soon" text.
8. WHEN the Apprentice has finished speaking (the bubble closed by timeout, by tap, or by the ✕), THE Yaga_Hut_Screen SHALL stay on screen with the fire, steam and glow animations still running, SHALL show no further dialogue, and SHALL start no automatic navigation to any other screen.

### Requirement 7: Wrong creature

**User Story:** As a player, I want a wrong pull to cost one point and send me somewhere funny, so that mistakes are playful and never final.

#### Acceptance Criteria

1. WHEN a completed Pull is on a creature that is not the Right_Creature, THE Yaga_Road_Screen SHALL play `spell_wrong` once and `wrong_path_laugh` once as the creature's laugh, both starting within 200 ms of the Pull completing, and SHALL start a flash to black that fully covers the screen within 500 ms.
2. WHEN a wrong Pull happens, THE Points SHALL decrease by exactly 1 with the usual points animation, once per wrong Pull, starting within 200 ms of the Pull completing.
3. IF the Points are 0 when a deduction applies, THEN THE Points SHALL stay at 0, THE Points SHALL NOT show a negative value, and THE Yaga_Road_Screen SHALL still play the sounds, the flash to black and the outcome of criteria 1 and 4.
4. WHEN the flash to black has finished, THE Yaga_Road_Screen SHALL choose at random one of two outcomes, the Crossroads_Return or the Wizard_Road_View, each with a probability of 50%, and SHALL show the chosen outcome within 1 second of the flash finishing.
5. WHILE the wrong-Pull sounds and the flash to black are playing, THE Yaga_Road_Screen SHALL ignore further Pulls, so that one wrong Pull causes exactly one deduction and exactly one outcome.
6. IF the sound is switched off, THEN THE Yaga_Road_Screen SHALL skip `spell_wrong` and `wrong_path_laugh`, and SHALL still apply the point deduction, the flash to black and the outcome.

### Requirement 8: Back at the crossroads

**User Story:** As a player, I want a quick return to the crossroads with a helper's remark, so that I can try again without replaying the story.

#### Acceptance Criteria

1. WHEN the Crossroads_Return outcome is chosen, THE App SHALL fade from the current screen to the crossroads within 1 second, with ambient life on and without replaying the story intro.
2. WHEN the crossroads is shown after a wrong Pull, THE Crossroads SHALL show one speech bubble from a single Helper chosen at random with equal probability between the Dragon and the Forest Keeper, within 1 second after the fade completes.
3. THE Helper bubble SHALL say exactly one line, chosen at random with equal probability from these three lines, taken from the Road_Config and shown word for word with the same punctuation:
   "Ha! The forest spun you round. Try again!"
   "Wrong rope, little one! The spiders are laughing."
   "Back already? The hut won't come to you by itself!"
4. WHILE the Helper bubble is typing out its line, THE Crossroads SHALL ignore taps on the Baba_Yaga_Sign and keep it unlit.
5. WHEN the Helper has finished speaking (the line has fully typed out and the bubble was closed, skipped by a tap, or timed out after the standard reading time), THE Crossroads SHALL make the Baba_Yaga_Sign glow and keep it glowing until the player taps it or leaves the crossroads.
6. WHEN the player taps the glowing Baba_Yaga_Sign, THE App SHALL open the Yaga_Road_Screen directly at the ropes stage, skipping the road, the darkness and the path_yaga clip.
7. IF the Road_Config cannot be read or contains none of the three lines, THEN THE Crossroads SHALL skip the Helper bubble, make the Baba_Yaga_Sign glow immediately, and leave the player able to tap it as in criterion 6.

### Requirement 9: The Wizard's road

**User Story:** As a player, I want a wrong turn to sometimes land at the Wizard's castle, so that mistakes lead to a surprise.

#### Acceptance Criteria

1. WHEN the Wizard_Road_View outcome is chosen, THE Yaga_Road_Screen SHALL fade to `wizard_road_bg.webp` showing the castle with the Wizard on his balcony, with life on the balcony (two small bats of `bat_fly_side.webp`, about 3% of the picture height, circling slowly near the top of the tower, mirrored by their flight direction, wings flapping gently, numbers from `wizardRoad.bats` in the Road_Config), over a fade duration of 300 to 800 ms.
2. IF `wizard_road_bg.webp` is missing or fails to load, THEN THE Yaga_Road_Screen SHALL show a labeled colored placeholder in its place and SHALL continue the Wizard_Road_View with the Apprentice line and the three buttons.
3. WHEN the Wizard_Road_View is shown, THE Apprentice SHALL say, with the `apprentice_hm` sound played once at the start of the line, and the sound SHALL obey the sound on/off toggle: "Oops! This is the Wizard's castle… I was going to Baba Yaga!"
4. WHEN the Apprentice has finished speaking or the player has skipped the line by tapping, THE Wizard_Road_View SHALL show three buttons with the texts "Go on to the Wizard", "Back to the crossroads" and "Back to Baba Yaga", each at least 44×44 px and fully visible on a phone portrait screen and on a 1280×800 laptop screen.
5. WHEN the player taps "Back to Baba Yaga", THE Yaga_Road_Screen SHALL start a new Round at the ropes stage, with no change to the Points.
6. WHEN the player taps "Back to the crossroads", THE App SHALL fade to the crossroads and behave as in Requirement 8, with no change to the Points.
7. WHEN the player taps "Go on to the Wizard", THE Wizard_Road_View SHALL start the Wizard's anger sequence of Requirement 10.
8. WHEN the player taps any of the three buttons, THE Wizard_Road_View SHALL ignore further taps on the three buttons until the transition has finished.

### Requirement 10: The Wizard is angry

**User Story:** As a player, I want a dramatic reaction when I walk uninvited into the Wizard's castle, so that the wrong turn is memorable.

#### Acceptance Criteria

1. WHEN the player taps "Go on to the Wizard", THE Wizard_Road_View SHALL show the Wizard's bubble anchored at the balcony anchor from the Road_Config with the text "Who dares to come to my castle uninvited?!"
2. WHEN the Wizard's bubble has finished typing and been dismissed (by tap, ▶, ✕ or the reading time defined in the dialogue rules), THE Wizard_Road_View SHALL darken the picture and draw 2 to 3 code-drawn, branching, bright white-blue lightning bolts from the clouds above the castle, one after another, each with a flash lasting 150 to 300 ms and a gap of 300 to 600 ms between strikes, and SHALL play `thunder` once for each strike.
3. WHEN each lightning strike starts, THE Wizard_Road_View SHALL shake the screen for 200 to 400 ms with an offset of at most 12 logical pixels, and SHALL return the picture to its original position when the shake ends.
4. WHEN the last strike has ended, THE Wizard_Road_View SHALL show a whirl and a flash lasting 600 to 1000 ms that throws the Apprentice back, and then THE App SHALL fade to the crossroads over 500 to 1000 ms.
5. WHEN the Apprentice is thrown back, THE Points SHALL decrease by exactly 1 more with the usual points animation, and IF the Points are 0, THEN THE Points SHALL stay at 0 and no decrease animation SHALL play.
6. WHEN the crossroads is shown after the Wizard's anger, THE Dragon SHALL say in a bubble: "You hop from road to road like a grasshopper!"
7. WHEN the Dragon has finished, THE Forest Keeper SHALL say in a bubble: "You were going to Baba Yaga. Dawn is coming, and your book is still empty!"
8. WHEN both Helpers have finished, THE Crossroads SHALL make only the Baba_Yaga_Sign glow, and THE Wizard_Sign SHALL not respond to taps and SHALL not open any screen.
9. WHEN the player taps the glowing Baba_Yaga_Sign, THE App SHALL open the Yaga_Road_Screen directly at the ropes stage.
10. IF the sound is switched off, THEN THE Wizard_Road_View SHALL play the darkening, lightning flashes, screen shake, whirl and fade without any `thunder` sound.

### Requirement 11: Bubbles, sound and performance

**User Story:** As a player, I want the same look and voices as at the crossroads, so that the world feels consistent on any device.

#### Acceptance Criteria

1. WHEN a character speaks on the Yaga_Road_Screen, THE Yaga_Road_Screen SHALL show the text as a Speech_Bubble with the same style, rim colour and Voice_Sound as the same speaker has at the crossroads.
2. WHILE a Speech_Bubble is typing out its text, THE Yaga_Road_Screen SHALL play only that speaker's Voice_Sound and SHALL start the next speaker's text and Voice_Sound only after the current text has finished typing or has been skipped by a tap, so that 0 Voice_Sounds overlap at any moment.
3. WHILE the sound toggle is off, THE Yaga_Road_Screen SHALL play 0 sounds of this feature (Voice_Sounds, loops and effects).
4. WHEN the player switches the sound toggle off during playback, THE Yaga_Road_Screen SHALL stop all currently playing sounds of this feature within 200 ms.
5. WHILE any stage of the Yaga_Road_Screen is shown, THE Yaga_Road_Screen SHALL keep the Top_Bar in place and SHALL place 0 game controls at the bottom of the screen.
6. THE Yaga_Road_Screen SHALL use only frame swaps, fades, simple transforms and code-drawn effects, with no video and no more than 30 animated items on screen at the same time.
7. THE Yaga_Road_Screen SHALL render with all controls fully visible and at least 44×44 px in size on a 1280×800 laptop screen and on a phone in portrait (down to 360×640 px).
8. THE Yaga_Road_Screen SHALL show every Speech_Bubble text and button text exactly as specified in this document, with identical wording and punctuation, except that line breaks inside a paragraph MAY be removed.
9. IF a text specified in this document is missing, THEN THE Yaga_Road_Screen SHALL show a visible placeholder marked "TODO: text from author" and SHALL NOT show any invented text.

### Requirement 12: Round logic

**User Story:** As the author, I want the round logic to be separate from the UI, so that it can be tested with random sequences.

#### Acceptance Criteria

1. THE Round_Logic SHALL choose exactly one Right_Creature, out of the three Rope_Creatures, in every Round.
2. WHEN a new Round starts, THE Round_Logic SHALL choose the Right_Creature at random, giving each of the three Rope_Creatures an equal probability of 1/3.
3. FOR ALL random sequences of 0 to 1,000 events, each event being a pull, release, timeout or wrong outcome, THE Round_Logic SHALL keep the Points at 0 or above after every event.
4. FOR ALL random sequences of 0 to 1,000 events, each event being a pull, release, timeout or wrong outcome, THE Round_Logic SHALL signal the opening of the Glade at most once per sequence, and only after a completed Pull on the Right_Creature.
5. IF a random sequence contains no completed Pull on the Right_Creature, THEN THE Round_Logic SHALL signal the opening of the Glade 0 times for that sequence.
6. FOR ALL series of at least 100 Rounds started with a random source, THE Round_Logic SHALL choose each of the three Rope_Creatures as the Right_Creature at least once.
7. WHEN the Road_Config is serialized and parsed again, THE Road_Config parser SHALL produce a configuration equal to the original in every field (round-trip property).
8. IF the Road_Config contains a missing field or a field with an invalid value, THEN THE Road_Config parser SHALL return an error that names the affected field and states whether it is missing or invalid, and SHALL leave the previously loaded configuration unchanged.

### Requirement 13: Tests

**User Story:** As the author, I want automated tests, so that I can check the feature before I look at it.

#### Acceptance Criteria

1. THE Test_Suite SHALL contain a widget test that drags the Right_Creature downward by exactly the Pull_Distance and asserts the Glade opens, drags it by Pull_Distance minus 1 logical pixel and asserts the Glade stays closed, and taps each Rope_Creature once (press and release in under 200 ms with movement under 1 logical pixel) and asserts the Points, the Round and the visible screen are unchanged.
2. THE Test_Suite SHALL contain a widget test that performs a wrong Pull of at least the Pull_Distance on a Rope_Creature that is not the Right_Creature and asserts Points decrease by exactly 1 (and never go below 0), the Glade stays closed, and the next screen is either the crossroads or the Wizard_Road_View.
3. THE Test_Suite SHALL contain a widget test, starting in the Wizard_Road_View, that asserts: "Go on to the Wizard" decreases Points by exactly 1 more and ends at the crossroads with both Helper lines shown; "Back to the crossroads" ends at the crossroads with Points unchanged; "Back to Baba Yaga" returns to the ropes with Points unchanged.
4. THE Test_Suite SHALL contain a widget test that taps the Hut_Door and asserts the Yaga_Hut_Screen opens, shows the image `yaga_hut_inside.webp`, and contains zero placeholder widgets.
5. THE Test_Suite SHALL contain a property test that runs at least 100 random sequences, each of 1 to 50 events drawn from pulls, releases, timeouts and wrong outcomes, and asserts after every event that the Round has exactly one Right_Creature, Points are 0 or higher, and the Glade has opened exactly once after a right Pull and zero times otherwise.
6. THE Test_Suite SHALL contain a property test that runs at least 300 Rounds with a fixed random seed and asserts each of the three Rope_Creatures is chosen as the Right_Creature at least once.
7. WHEN `flutter analyze` runs, THE project SHALL report 0 errors, and WHEN `flutter test` runs, THE Test_Suite SHALL finish with 0 failing tests.
8. IF any test in the Test_Suite fails, THEN THE Test_Suite SHALL report the name of the failing test and the expected and actual values, and the property tests SHALL print the random seed used so the failure can be repeated.

### Requirement 14: Build log and repository rules

**User Story:** As the author, I want the work documented and left uncommitted, so that I can review it first.

#### Acceptance Criteria

1. WHEN the implementation is finished, THE devpost/build-log.md SHALL contain one new English entry dated 10 November, written in plain facts and no longer than 200 words, that mentions each of these eight topics at least once: (a) the road to Baba Yaga with fog and darkness drawn in code, (b) glowing hand prints, (c) three creatures on ropes pulled with a drag gesture and a candle timer, (d) the random Right_Creature, (e) the hut walking and turning, made from the author's images animated in Canva with frames matched in brightness, (f) sounds made in code (wind, creaks, squeaks, chicken-leg steps, thunder), (g) wrong turns back to the crossroads, (h) wrong turns onto the Wizard's road.
2. WHEN the entry is added, THE devpost/build-log.md SHALL keep all earlier entries unchanged.
3. THE implementation SHALL leave all changes uncommitted and unpushed, so that the git history has no new commits and no remote branch has been updated by the implementation.
4. THE implementation SHALL use no Dart language feature newer than Dart 3.1, SHALL keep the SDK constraint `>=3.1.5 <4.0.0` unchanged, and SHALL add no package to pubspec.yaml.
5. THE implementation SHALL contain no Russian text (no Cyrillic characters) in code, comments, asset names, the build log or commit messages.
6. WHEN the implementation is finished, `flutter analyze` SHALL report zero errors.
