# Requirements Document

## Introduction

This spec continues right after Scene 5 (the Dragon's answer to Vodyanoy, `dragon_reply`) on the crossroads screen. It adds Scene 6, in which the Morning Elixir recipe is written into the player's book, then the player's free choice of path with the author's Canva clips. It also fixes the text-key defect on the signposts, adds three tests, adds ambient life to the crossroads and adds a build-log entry.

Everything that already works stays as it is: Scenes 1 to 5, the Book overlay, the journal, the centre path and the voices.

Task order: story first, ambient last. (1) Scene 6 recipe and book, (2) path choice with clips, (3) text-key fix, (4) tests, (5) ambient life, (6) build log.

Player-facing text is the author's, copied word for word with the same punctuation. It lives in the data files (`assets/data/crossroads_story.json` for dialogue, `assets/data/recipes.json` for the recipe, `assets/data/journal.json` for the journal tasks), never in widgets, and goes through the translator like all other text. Nobody tells the player where to go: the choice is the player's.

## Glossary

- **Game**: The Hex & Herb Flutter web app.
- **Crossroads_Screen**: `CrossroadsScreen`, the screen that plays Scenes 4 to 6 and offers the paths.
- **Scene_6**: The part of the Crossroads_Screen that follows Scene 5, described in Requirement 1.
- **Stump**: The tree stump with Baba Yaga's tablecloth, candle and two small jack-o'-lanterns in the middle of the Crossroads_Screen.
- **Camera**: The zoom and pan of the backdrop on the Crossroads_Screen (`_camera`, `_zoom`).
- **Forest_Keeper**: The speaker `keeper_road`.
- **Dragon**: The speaker `dragon_road`.
- **Vodyanoy**: The Water Spirit, the first guest, waiting at the end of the centre road.
- **Apprentice**: The player's own speaker, `player`.
- **Story_Bubble**: A frosted-glass speech bubble shown by `BubbleStage`, with typewriter text and the speaker's voice sound.
- **Recipe_Page**: The code-drawn open book page for the recipe, in the same page style as the Book_Overlay (`_OpenBookPainter`), centred over the Stump.
- **Book_Overlay**: The existing modal book (`BookOverlay`) with the tabs Tonight, Artifacts and Recipes.
- **Tonight_Page**: The Tonight tab of the Book_Overlay (`JournalPage`).
- **Recipe_Data**: The file `assets/data/recipes.json`.
- **Recipe_Store**: The class that loads Recipe_Data and keeps the ticked ingredients, saved with `shared_preferences`.
- **Ingredient**: One of the nine ingredients of "Vodyanoy's Morning Elixir": aloe gel, ginger, turmeric, thyme, marjoram, rosemary (source `yaga`) and lemon, flaxseed oil, honey (source `magician`).
- **Checkbox**: The small box in front of each Ingredient, empty or ticked.
- **Journal**: `JournalState`, the task list on the Tonight_Page.
- **Journal_Task**: A Journal entry that is open until done. This spec adds `yaga_base` and `magician_essence`.
- **Plus_Animation**: The floating "+" next to the book button, produced by `JournalState.open(id, announce: true)`.
- **Book_Button**: The book button in the top bar (`BookButton`).
- **Book_Open_Sparkles**: The existing widget `BookOpenSparkles`.
- **Book_Fly_Animation**: The existing widget `BookFlyAnimation`.
- **Typewriter**: The existing `TypewriterText` effect that types text letter by letter.
- **Signpost**: A code-drawn sign (`Signpost`): `sign_yaga` ("To Baba Yaga", right) or `sign_wizard` ("To the Wizard", left).
- **Centre_Sign**: The glowing pumpkin `wrong_path` at the end of the centre road.
- **Light_Path**: A stream of light drawn in code that runs from a lifted Signpost along its path into the forest.
- **Path_Clip**: A prepared frame sequence of the author's Canva animation: `path_yaga_01.webp` to `path_yaga_30.webp` or `path_wizard_01.webp` to `path_wizard_30.webp` in `assets/images/crossroads/`.
- **Crossroads_Scene_File**: `assets/data/scenes/crossroads.json`.
- **Code_Overlays**: Everything the Crossroads_Screen draws in code over the painted backdrop: Signposts, the Centre_Sign, path glows, Vodyanoy and his window, Stump props (candle and small jack-o'-lanterns), mist, Light_Path and Ambient_Life.
- **Ambient_Life**: The decorations of Requirement 8: flickering and winking pumpkins, bats and a ghost.
- **Text_Loader**: The code that loads `assets/data/dialogue.json` (`DialogueService`) and the story texts (`StoryData`).
- **Build_Log**: `devpost/build-log.md`.

## Requirements

### Requirement 1: Scene 6 — the recipe is written into the player's book

**User Story:** As a player, I want the Dragon and the Forest Keeper to hand me the recipe and my book to write it down, so that I know what to look for.

#### Acceptance Criteria

1. WHEN Scene 5 ends (after the pause `after_window` and the Dragon's line `dragon_reply`), THE Crossroads_Screen SHALL start Scene 6 by showing a Story_Bubble of the Forest_Keeper with the text "A frozen Water Spirit… I know just the thing — a Morning Elixir."
2. WHEN the Forest_Keeper's bubble from criterion 1 is closed, THE Camera SHALL glide in to the Stump with a smooth zoom that is the reverse of the pull-back after the intro, using the same easing.
3. WHEN the Camera has reached the Stump, THE Crossroads_Screen SHALL show the Recipe_Page centred over the Stump, opening from the player's book that lies on Baba Yaga's tablecloth.
4. THE Recipe_Page SHALL be drawn in code in the same page style as the Book_Overlay, reusing the Book_Overlay's book painter and geometry, and SHALL NOT use a new image asset.
5. WHEN the Recipe_Page opens, THE Crossroads_Screen SHALL play Book_Open_Sparkles on the page so that golden sparkles fall onto it.
6. WHEN the Recipe_Page has opened, THE Recipe_Page SHALL write the recipe line by line with the Typewriter, one line after the other, in this order: the title "Vodyanoy's Morning Elixir"; the group heading "From Baba Yaga:" followed by "aloe gel · ginger · turmeric · thyme · marjoram · rosemary"; the group heading "From the Magician:" followed by "lemon · flaxseed oil · honey".
7. THE Recipe_Page SHALL show one Checkbox in front of each of the nine Ingredients, and every Checkbox SHALL be empty (unticked) when the page is written.
8. WHILE the Recipe_Page is open, THE Crossroads_Screen SHALL show a Story_Bubble of the Forest_Keeper beside him and outside the page with the text "Your book will remember it. From Baba Yaga: aloe, ginger, turmeric, thyme, marjoram and rosemary."
9. WHILE the Recipe_Page is open, WHEN the Forest_Keeper's bubble from criterion 8 is closed, THE Crossroads_Screen SHALL show a Story_Bubble of the Dragon with the text "From the Magician: lemon, flaxseed oil and honey. And the warm water — leave that to me!"
10. WHEN the Dragon's bubble from criterion 9 starts, THE Crossroads_Screen SHALL draw in code a small smoke ring that rises from the Dragon's snout.
11. WHEN the Dragon's bubble from criterion 9 is closed, THE Crossroads_Screen SHALL close the Recipe_Page and fly the closed book into the Book_Button with the Book_Fly_Animation, aimed at the Book_Button in the top bar.
12. WHEN the Book_Fly_Animation completes, THE Camera SHALL glide back to the whole crossroads.
13. WHEN the Camera has returned to the whole crossroads, THE Crossroads_Screen SHALL show a small Story_Bubble of Vodyanoy near his waiting place with the text "Please hurry… brrr…"
14. WHEN the Vodyanoy bubble from criterion 13 is closed, THE Crossroads_Screen SHALL show a Story_Bubble of the Apprentice with the text "Hm… I can see the recipe. Where shall I go first?" and play the voice sound `apprentice_hm` once when the bubble starts typing.
15. THE Crossroads_Screen SHALL play the lines of criteria 1, 8, 9, 13 and 14 one speaker at a time, each with the timing, typewriter and voice rules of `dialogue.md`, and the Story_Bubbles SHALL NOT overlap each other, the Recipe_Page or any speaker's face.
16. THE Crossroads_Screen SHALL read every line of this requirement from `assets/data/crossroads_story.json` and SHALL NOT hard-code any of them in a widget.
17. THE Crossroads_Screen SHALL ignore taps on the Signposts and the Centre_Sign from the start of Scene 6 until the Apprentice's bubble from criterion 14 is closed.

### Requirement 2: Recipe data and the book's Tonight page

**User Story:** As a player, I want my book to remember the recipe and let me open it at any moment, so that I can check what I still need.

#### Acceptance Criteria

1. THE Game SHALL provide the file `assets/data/recipes.json` with the recipe `vodyanoy_elixir`, listed in `pubspec.yaml` assets.
2. THE Recipe_Data SHALL hold for `vodyanoy_elixir`: a `title` ("Vodyanoy's Morning Elixir"); two groups, one with `source` "yaga" and heading "From Baba Yaga:" and one with `source` "magician" and heading "From the Magician:"; for each group a list of ingredients, each with an `id` and a `name`; and a field `card` that is empty for now and reserved for the full recipe card.
3. THE Recipe_Data SHALL list the `yaga` group as aloe gel, ginger, turmeric, thyme, marjoram, rosemary and the `magician` group as lemon, flaxseed oil, honey, with the names written as in Requirement 1 criterion 6.
4. THE Recipe_Page and the Tonight_Page SHALL read the title, the group headings and the Ingredient names from the Recipe_Data and SHALL NOT hard-code them.
5. WHEN the Recipe_Page has finished writing, THE Recipe_Store SHALL mark the recipe `vodyanoy_elixir` as known.
6. WHILE the recipe `vodyanoy_elixir` is known, THE Tonight_Page SHALL show the title "Vodyanoy's Morning Elixir" and the nine Ingredients grouped under "From Baba Yaga:" and "From the Magician:", each with its Checkbox.
7. WHILE the recipe `vodyanoy_elixir` is known, THE Book_Overlay SHALL show the recipe on the Tonight_Page whenever the player opens the Book_Overlay, at any moment of the game, in the same way the spell can be opened.
8. WHEN the Recipe_Store marks an Ingredient as ticked, THE Tonight_Page SHALL draw that Checkbox ticked.
9. THE Recipe_Store SHALL save the known recipe and the ticked Checkboxes with `shared_preferences` and SHALL restore them on the next start.
10. IF the recipe is not yet known, THEN THE Tonight_Page SHALL show no recipe section.

### Requirement 3: Journal tasks added once

**User Story:** As a player, I want two clear tasks in my journal, so that I can follow what to do next.

#### Acceptance Criteria

1. THE Game SHALL add two entries to `assets/data/journal.json`: id `yaga_base` with the text "Find the herbal base at Baba Yaga's" and id `magician_essence` with the text "Find the essence at the Magician's".
2. WHEN the Camera has returned to the whole crossroads at the end of Requirement 1 criterion 12, THE Journal SHALL open `yaga_base` and `magician_essence` as open Journal_Tasks, each with `announce: true` so that the Plus_Animation plays.
3. WHEN Scene 6 is played again and a task is already in the Journal, THE Journal SHALL NOT add that task a second time and the Plus_Animation SHALL NOT play for it.
4. THE Journal SHALL keep both Journal_Tasks across restarts through its existing saved state.
5. WHILE both Journal_Tasks are open, THE Tonight_Page SHALL list each of them once.

### Requirement 4: Scene 6 can be replayed

**User Story:** As the author and as a returning player, I want Scene 6 to play again when I replay, so that the recipe is shown every time.

#### Acceptance Criteria

1. WHEN the player starts the story again and reaches Scene 6, THE Crossroads_Screen SHALL play the full Scene 6 of Requirement 1 again, including the opening book, the Book_Open_Sparkles and the Typewriter writing.
2. WHEN Scene 6 is replayed and the recipe is already known, THE Recipe_Store SHALL keep the recipe known and SHALL keep the Checkboxes the player has already ticked.
3. WHEN Scene 6 is replayed, THE Recipe_Page SHALL show each Checkbox in its saved state.

### Requirement 5: The player chooses the path — no hints

**User Story:** As a player, I want to decide myself whether to go to Baba Yaga or to the Magician, so that the choice feels mine.

#### Acceptance Criteria

1. WHEN the Apprentice's bubble from Requirement 1 criterion 14 is closed, THE Crossroads_Screen SHALL show no further speech, text, arrow or other hint about where to go.
2. WHILE the Crossroads_Screen waits for the choice, THE Signposts SHALL sway gently and glow with a soft pulse, drawn in code, without arrows and without added text.
3. WHEN the Signposts start to sway, THE Crossroads_Screen SHALL start to preload the frames of both Path_Clips in the background, loaded a few frames at a time with `preloadFrames`.
4. WHEN the player taps the Signpost "To Baba Yaga" (`sign_yaga`), THE Crossroads_Screen SHALL lift that sign a little and draw a Light_Path that runs from the sign along the right path into the forest.
5. WHEN the Light_Path from criterion 4 has reached the forest, THE Crossroads_Screen SHALL play the Path_Clip `path_yaga_01.webp` to `path_yaga_30.webp` at 6 frames per second, in which the Dragon and the Forest_Keeper point to the right.
6. WHEN the `path_yaga` Path_Clip has played its last frame, THE Crossroads_Screen SHALL fade to `Routes.yaga`.
7. WHEN the player taps the Signpost "To the Wizard" (`sign_wizard`), THE Crossroads_Screen SHALL lift that sign a little and draw a Light_Path that runs from the sign along the left path into the forest.
8. WHEN the Light_Path from criterion 7 has reached the forest, THE Crossroads_Screen SHALL play the Path_Clip `path_wizard_01.webp` to `path_wizard_30.webp` at 6 frames per second, in which the Dragon stands and breathes fire towards the left path.
9. WHEN the `path_wizard` Path_Clip has played its last frame, THE Crossroads_Screen SHALL fade to `Routes.wizard`.
10. WHEN a Path_Clip starts, THE Crossroads_Screen SHALL crossfade from the live scene into the clip in about 300 ms, and SHALL crossfade out of the clip in about 300 ms when the clip ends.
11. WHILE a Path_Clip plays, THE Crossroads_Screen SHALL hide all Code_Overlays, because the clip already contains Vodyanoy, the candle, the pumpkins and the signs.
12. WHEN the player taps a Signpost or the Centre_Sign while a Light_Path or a Path_Clip is running, THE Crossroads_Screen SHALL ignore the tap.
13. WHEN the player taps one Signpost more than once, THE Crossroads_Screen SHALL start exactly one Light_Path, one Path_Clip and one route change.
14. WHEN the route change has been started, THE Crossroads_Screen SHALL evict the decoded frames of both Path_Clips from the image cache.
15. IF a frame of a Path_Clip is missing, THEN THE Crossroads_Screen SHALL skip that frame and continue to the route at the end of the clip.
16. THE Crossroads_Screen SHALL NOT draw any arrow or hint text on the Signposts, and the labels of the Signposts SHALL be the texts stored in `dialogue.json` under the keys `crossroads.wizard_sign` ("To the Wizard") and `crossroads.yaga_sign` ("To Baba Yaga"), translated like all other text.

### Requirement 6: Path data in the scene file and the centre path

**User Story:** As the author, I want clip names, speed and light-path points in the scene file, so that I can swap clips without touching code.

#### Acceptance Criteria

1. THE Crossroads_Scene_File SHALL hold, for `path_yaga` and `path_wizard`, the frame pattern (`assets/images/crossroads/path_yaga_{01..30}.webp` and `assets/images/crossroads/path_wizard_{01..30}.webp`), `fps` 6 and the target route (`/yaga` and `/wizard`).
2. THE Crossroads_Scene_File SHALL hold, for each of `path_yaga` and `path_wizard`, the Light_Path points as fractions of the backdrop image (x, y in 0..1), running from the Signpost along the path into the forest.
3. THE Crossroads_Screen SHALL read the frame pattern, `fps`, the route and the Light_Path points only from the Crossroads_Scene_File and SHALL NOT hard-code them in code.
4. THE Crossroads_Scene_File SHALL replace the existing `assets/images/intro/path_yaga_*` and `assets/images/intro/path_wizard_*` patterns with the patterns of criterion 1, because the clip files are in `assets/images/crossroads/`.
5. WHEN the player taps the Centre_Sign, THE Crossroads_Screen SHALL behave as it does today: `path_wrong` leads back to the title screen (Play) with the navigation stack cleared, with no clip and no Light_Path added by this spec.
6. WHILE the story is active before the end of Scene 6, THE Crossroads_Screen SHALL keep ignoring taps on the Centre_Sign as it does today.

### Requirement 7: Text keys never show

**User Story:** As a player, I want to see real words on the signs after a hot restart, so that I never see internal keys.

#### Acceptance Criteria

1. WHEN the Crossroads_Screen builds a Signpost, THE Crossroads_Screen SHALL wait until the Text_Loader has loaded the texts before showing the label.
2. IF the texts are not loaded or a key is missing when a label is needed, THEN THE Text_Loader SHALL return the English text from the data files and SHALL NOT return the key.
3. THE Game SHALL NOT show any string that contains "crossroads." to the player.
4. WHEN a Signpost is built before the texts are loaded, THE Signpost SHALL show the English label ("To the Wizard", "To Baba Yaga") from the data files.
5. WHEN the texts finish loading after a Signpost was built, THE Signpost SHALL update its label from the loaded texts.
6. THE Game SHALL apply criteria 1 to 5 to every screen that shows labels from `DialogueService` (title, academy, intro, crossroads), not only to the Signposts.

### Requirement 8: A livelier crossroads (ambient, last task)

**User Story:** As a player, I want the crossroads to feel alive, so that it is cozy while I decide.

#### Acceptance Criteria

1. THE Crossroads_Screen SHALL draw in code, over the painting, a jack-o'-lantern at each position listed under `pumpkins` in the Crossroads_Scene_File, covering the two small ones on the Stump and the big ones at the bottom.
2. THE Crossroads_Scene_File SHALL hold the `pumpkins` anchors per layout (`phonePortrait`, `tabletPortrait`, `landscape`, `phoneLandscape`) as fractions of the backdrop image, with a size for each.
3. WHILE Ambient_Life runs, THE light inside each code-drawn jack-o'-lantern SHALL flicker softly.
4. WHILE Ambient_Life runs, THE Crossroads_Screen SHALL pick one jack-o'-lantern at random every 6 to 10 seconds (the interval chosen at random each time), change its face briefly (one eye closes or the grin widens), and return it to its normal face.
5. WHILE Ambient_Life runs, THE Crossroads_Screen SHALL fly 2 to 3 small bats across the sky from time to time, drawn in code as silhouettes with wing flaps, on random paths inside the upper third of the screen.
6. WHILE Ambient_Life runs, THE Crossroads_Screen SHALL draw one small ghost, in code and semi-transparent, that drifts slowly between the far trees and fades in and out.
7. THE code-drawn candle on the Stump SHALL use a creamy, warm ivory wax colour like the painting, not pure white.
8. WHILE a Path_Clip plays, THE Crossroads_Screen SHALL stop all Ambient_Life.
9. WHILE the Book_Overlay is open, THE Crossroads_Screen SHALL stop all Ambient_Life.
10. WHEN the Book_Overlay closes and no Path_Clip is playing, THE Crossroads_Screen SHALL resume Ambient_Life.
11. THE Ambient_Life widgets SHALL ignore pointer events so that taps reach the Signposts, the Centre_Sign, the Story_Bubbles and the buttons.
12. THE Ambient_Life widgets SHALL stay out of the face rectangles of the Dragon and the Forest_Keeper (`faces` in the Crossroads_Scene_File), out of the Story_Bubble areas and out of the face of Vodyanoy.
13. THE Ambient_Life SHALL use only code drawing, simple transforms and fades, with no image assets and no particle system of hundreds of items.

### Requirement 9: Tests

**User Story:** As the author, I want tests for the new flow, so that I can trust it after later changes.

#### Acceptance Criteria

1. THE Game SHALL provide a widget test that plays Scene 6 and then opens the Book_Overlay on the Tonight_Page and checks that it shows "Vodyanoy's Morning Elixir" with nine unticked Checkboxes.
2. THE widget test of criterion 1 SHALL replay Scene 6 and check that `yaga_base` and `magician_essence` each appear in the Journal exactly once.
3. THE Game SHALL provide a widget test that taps each Signpost and checks that the tap starts the matching Path_Clip (`path_yaga_*` for Baba Yaga, `path_wizard_*` for the Wizard) and that the Crossroads_Screen ends on the matching route (`Routes.yaga` or `Routes.wizard`).
4. THE Game SHALL provide a property test over random tap sequences during Scene 6 (taps on Signposts before line g, double taps, taps during a clip) that checks that exactly one Path_Clip plays and exactly one route is opened per run.
5. THE Game SHALL provide a test that builds a Signpost before the texts are loaded and checks that it shows English text and that no shown string contains "crossroads.".
6. THE tests SHALL read no real network and SHALL use `SharedPreferences.setMockInitialValues` where preferences are needed.
7. WHEN `flutter analyze` is run, THE Game SHALL show no errors, warnings or infos.
8. WHEN `flutter test` is run, THE Game SHALL pass all tests, existing and new.

### Requirement 10: Build log entry

**User Story:** As the author, I want a short factual entry for 9 November in the build log, so that the judges can see what was built.

#### Acceptance Criteria

1. THE Build_Log SHALL get a new section for 9 November in English, in the same table format as the existing sections, containing facts only.
2. THE 9 November entry SHALL state that the voice sounds are made in code, with a start sound and a quiet loop, and that the Apprentice uses the human sounds "hm", "oh" and "sigh".
3. THE 9 November entry SHALL state that Vodyanoy was made in 3D from the author's video, with 40 frames and the background removed.
4. THE 9 November entry SHALL state that the guest card, the candle and the pumpkins are drawn in code in front of the guest.
5. THE 9 November entry SHALL state that the recipe is written into the book.
6. THE 9 November entry SHALL state that the path choice uses the author's Canva clips.
7. THE 9 November entry SHALL state that the signposts are drawn in code so that they translate.

### Requirement 11: Constraints

**User Story:** As the author, I want the work to follow the project rules, so that I can review it safely.

#### Acceptance Criteria

1. THE Game SHALL use only Dart 3.1 language features and the packages already allowed (`shared_preferences`, `audioplayers`, `google_fonts`, `http`), without adding any package.
2. THE Game SHALL contain no Russian text in code, comments, asset names or data.
3. THE Game SHALL contain no API keys, tokens or secrets.
4. WHERE an image or text needed by this spec is missing, THE Game SHALL show a coloured labelled placeholder for the image and the English text from the data files for the text.
5. THE work SHALL end without a commit and without a push.
