# Requirements Document

## Introduction

The **game-start** feature covers everything a player experiences before entering a kitchen: the title screen, the crossroads intro sequence, and the path-selection screen. It is the first impression of *Hex & Herb — The Spellbound Kitchen* and must run smoothly on an old Intel laptop in Chrome (1280 × 800) while also scaling correctly on a phone in portrait orientation. All animations use frame swaps and simple opacity fades; no video, no heavy shaders.

## Glossary

- **App**: The Flutter web application *Hex & Herb — The Spellbound Kitchen*.
- **Title_Screen**: The first visible screen — cover image and a Play button.
- **Intro_Sequence**: The animated crossroads scene that plays after the player taps Play.
- **Path_Selection_Screen**: The interactive crossroads view where the player chooses a path.
- **Ghost**: The animated character whose glow reveals the crossroads scene.
- **Dragon**: The animated character that flies up, then performs a gesture pointing left and right toward the two open paths.
- **Party_Animation**: A short looping Frame_Animation (2–4 frames) of the party characters (candy, pumpkins, card-players) that plays after the crossroads scene is fully revealed.
- **Wizard_Placeholder_Screen**: A temporary screen displaying "The Wizard's Workshop — coming soon" and a Back button that returns to the Path_Selection_Screen.
- **Yaga_Placeholder_Screen**: A temporary screen displaying "Baba Yaga's Hut — coming soon" and a Back button that returns to the Path_Selection_Screen.
- **Sound_Toggle**: A button visible on every game-start screen that switches audio on or off and persists the choice locally.
- **Placeholder**: A solid-color shape with a text label used in place of a missing art asset or sound file.
- **Frame_Animation**: A widget that cycles through a numbered list of image assets to simulate motion.
- **Skip_Button**: A button visible during the Intro_Sequence that lets the player jump directly to the Path_Selection_Screen.
- **Dialogue_Data**: JSON content loaded from `assets/data/dialogue.json` that supplies all visible text strings.

---

## Requirements

### Requirement 1: Title Screen Display

**User Story:** As a player, I want to see a title screen when I open the game, so that I know what the game is and can start playing when I am ready.

#### Acceptance Criteria

1. WHEN the App finishes loading, THE Title_Screen SHALL display the cover image (`assets/images/intro/cover.webp`) centered on the viewport.
2. IF the cover image asset is missing, THEN THE Title_Screen SHALL display a Placeholder (dark-purple rectangle labeled "Cover Art") in its place and log the missing asset path to the Flutter debug console.
3. THE Title_Screen SHALL display a Play button whose label text is loaded from Dialogue_Data (key `title.play_button`).
4. WHILE the App is loading assets for the Title_Screen, THE Title_Screen SHALL display a centered loading indicator instead of the cover image.
5. WHEN the Title_Screen is displayed, THE App SHALL preload the first frame of the Intro_Sequence assets so the transition is immediate.

---

### Requirement 2: Start the Intro Sequence

**User Story:** As a player, I want tapping the Play button to begin a cinematic intro, so that the atmosphere of the game is established before I choose my path.

#### Acceptance Criteria

1. WHEN the player taps the Play button on the Title_Screen, THE App SHALL navigate to the Intro_Sequence without any visible pause or blank frame.
2. WHEN the Intro_Sequence begins, THE App SHALL display a fully black viewport and play the footsteps ambient sound (`assets/audio/footsteps.ogg`).
3. IF the footsteps audio file is missing, THEN THE App SHALL proceed with the Intro_Sequence in silence and log the missing asset path to the Flutter debug console.
4. THE Intro_Sequence SHALL use only frame swaps and opacity-fade transitions; THE App SHALL NOT use video playback, particle systems with more than 20 simultaneous items, or fragment shaders.

---

### Requirement 3: Ghost Reveal Animation

**User Story:** As a player, I want to see a ghost float in and gradually illuminate the crossroads scene, so that the reveal feels magical and sets the cozy Halloween tone.

#### Acceptance Criteria

1. WHEN the footsteps sound begins, THE Intro_Sequence SHALL fade in the Ghost character using a Frame_Animation over no more than 1 second.
2. WHEN the Ghost is fully visible, THE Intro_Sequence SHALL gradually increase the opacity of the crossroads background scene (the Halloween party — candy, pumpkins, characters, playing cards) from 0 to 1 over a 2-second fade.
3. IF any crossroads background frame asset is missing, THEN THE Intro_Sequence SHALL display a Placeholder (orange rectangle labeled "Crossroads Scene") for that frame and continue the sequence.
4. WHEN the crossroads scene is fully revealed, THE App SHALL play a short crowd-laughter ambient sound (`assets/audio/crowd_laughter.ogg`).
5. IF the crowd-laughter audio file is missing, THEN THE App SHALL skip that audio cue, log the missing asset path, and continue the sequence.
6. WHEN the crowd-laughter sound plays (or is skipped), THE Intro_Sequence SHALL play the Party_Animation as a looping Frame_Animation before the Dragon appears.
7. IF any Party_Animation frame asset is missing, THEN THE Intro_Sequence SHALL display a Placeholder (yellow rectangle labeled "Party Animation") for that frame and continue the sequence.

---

### Requirement 4: Dragon Appearance

**User Story:** As a player, I want to see a dragon fly up and point to the paths, so that the transition to path selection feels guided and playful.

#### Acceptance Criteria

1. WHEN the Party_Animation has completed at least one full loop, THE Intro_Sequence SHALL animate the Dragon character flying upward using a Frame_Animation.
2. WHEN the Dragon fly-up animation completes, THE Intro_Sequence SHALL play a separate Dragon gesture Frame_Animation showing the Dragon pointing left and right toward the two open paths.
3. WHEN the Dragon gesture animation completes, THE Intro_Sequence SHALL transition to the Path_Selection_Screen using a 0.5-second opacity fade.
4. IF any Dragon frame asset is missing, THEN THE Intro_Sequence SHALL display a Placeholder (teal rectangle labeled "Dragon") for that frame and continue to the transition.

---

### Requirement 5: Skipping the Intro Sequence

**User Story:** As a returning player, I want to skip the intro, so that I can get to path selection without sitting through the animation again.

#### Acceptance Criteria

1. WHEN the Intro_Sequence is playing, THE App SHALL display a Skip_Button in a corner of the viewport.
2. WHEN the player taps the Skip_Button, THE App SHALL immediately navigate to the Path_Selection_Screen.
3. THE Skip_Button label text SHALL be loaded from Dialogue_Data (key `intro.skip_button`).
4. WHILE the Intro_Sequence is playing, THE Skip_Button SHALL remain accessible at all times (not hidden behind animated layers).

---

### Requirement 6: Path Selection Screen Layout

**User Story:** As a player, I want to see the three paths clearly labeled and understand which ones are available, so that I can choose where to go.

#### Acceptance Criteria

1. WHEN the Path_Selection_Screen is displayed, THE Path_Selection_Screen SHALL show the crossroads background with three distinct path affordances: left (Wizard), right (Baba Yaga), and straight (locked).
2. THE Path_Selection_Screen SHALL label the left path with a sign whose text is loaded from Dialogue_Data (key `crossroads.wizard_sign`).
3. THE Path_Selection_Screen SHALL label the right path with a sign whose text is loaded from Dialogue_Data (key `crossroads.yaga_sign`).
4. THE Path_Selection_Screen SHALL display a glowing pumpkin on the straight path; the straight path SHALL NOT be tappable.
5. WHEN the player hovers over or taps the straight path on the Path_Selection_Screen, THE Path_Selection_Screen SHALL display a tooltip whose text is loaded from Dialogue_Data (key `crossroads.locked_tooltip`).
6. IF any path-sign or pumpkin asset is missing, THEN THE Path_Selection_Screen SHALL display a Placeholder (appropriately labeled colored shape) and list the missing asset in the widget's debug comment.

---

### Requirement 7: Navigating to a Path

**User Story:** As a player, I want tapping a path sign to open the corresponding kitchen area, so that I can see where the game will take me.

#### Acceptance Criteria

1. WHEN the player taps the left path affordance on the Path_Selection_Screen, THE App SHALL navigate to the Wizard_Placeholder_Screen.
2. WHEN the player taps the right path affordance on the Path_Selection_Screen, THE App SHALL navigate to the Yaga_Placeholder_Screen.
3. THE Wizard_Placeholder_Screen SHALL display the title text loaded from Dialogue_Data (key `wizard.coming_soon`) and a Back button whose label text is loaded from Dialogue_Data (key `placeholder.back_button`).
4. THE Yaga_Placeholder_Screen SHALL display the title text loaded from Dialogue_Data (key `yaga.coming_soon`) and a Back button whose label text is loaded from Dialogue_Data (key `placeholder.back_button`).
5. WHEN the player taps the Back button on the Wizard_Placeholder_Screen or the Yaga_Placeholder_Screen, THE App SHALL navigate back to the Path_Selection_Screen.

---

### Requirement 8: Sound Toggle

**User Story:** As a player, I want to turn sound on or off at any time, so that I can control the audio experience across all game-start screens.

#### Acceptance Criteria

1. THE App SHALL display a Sound_Toggle on every game-start screen (Title_Screen, Intro_Sequence, Path_Selection_Screen, Wizard_Placeholder_Screen, and Yaga_Placeholder_Screen).
2. THE Sound_Toggle label or icon text SHALL be loaded from Dialogue_Data (keys `sound.on` and `sound.off`).
3. WHEN the player taps the Sound_Toggle, THE App SHALL switch the audio state between on and off and persist the new state using shared_preferences.
4. WHEN the App starts, THE App SHALL restore the previously persisted audio state; IF no persisted state exists, THE App SHALL default to sound on.
5. WHILE sound is off, THE App SHALL NOT play any audio file in the game-start feature.
6. THE App SHALL NOT play any audio before the player taps the Play button on the Title_Screen.
7. WHEN the player taps the Play button and sound is on, THE App SHALL begin audio playback at the start of the Intro_Sequence.

---

### Requirement 9: Responsive Layout

**User Story:** As a player on a phone or laptop, I want the screens to fit my display, so that no content is cut off and all buttons are reachable.

#### Acceptance Criteria

1. THE Title_Screen SHALL scale its cover image and Play button so that both are fully visible and tappable on viewports from 320 px wide (portrait phone) to 1280 px wide (laptop).
2. THE Path_Selection_Screen SHALL scale its layout so that all three path affordances and their labels are visible without horizontal scrolling on viewports from 320 px wide to 1280 px wide.
3. THE Skip_Button SHALL be reachable without scrolling on all supported viewport sizes.

---

### Requirement 10: Text Externalization

**User Story:** As a developer, I want all visible text to come from a data file, so that copy can be edited without touching widget code.

#### Acceptance Criteria

1. THE App SHALL load all user-visible text strings for the game-start feature from `assets/data/dialogue.json` at runtime.
2. IF `assets/data/dialogue.json` is missing or malformed, THEN THE App SHALL display the key string itself (e.g., `crossroads.wizard_sign`) as the visible text for each missing key and log each missing key to the Flutter debug console.
3. THE App SHALL NOT contain any hard-coded user-visible text strings inside widget or screen files for the game-start feature.
4. THE App SHALL NOT contain any text in Russian anywhere in source files, asset names, or data files.
