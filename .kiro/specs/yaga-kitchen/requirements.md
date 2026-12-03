# Requirements Document
## Change of 12 November (evening): Baba Yaga leads, a way out, the score on screen
This section extends the requirements below; where it differs it wins. The old single order bubble is removed. Texts are the author's, word for word, in `yaga_kitchen.json`.
- **R-C1. Baba Yaga is in the hut.** THE hut SHALL show her (`yaga_guide_point.webp`, `yaga_guide_herbs.webp`) near the left or right edge (the one where she covers less of what can be tapped on that screen size), 45 to 55% of the screen height (`guide.heightFraction`), with a soft warm shadow under her feet. SHE SHALL breathe (scale 1.00 to 1.015, slowly) and tilt a little toward the player while she speaks. HER bubble tail SHALL stop at the edge of her face (`faceW` / `faceH`). SHE takes no taps.
- **R-C2. Steps.** SHE SHALL lead in five steps, one short line each, said when the step before is done: (1) the three ceiling herbs, (2) ginger and turmeric, (3) the aloe, (4) chopping, (5) the vessels; then the existing base or borscht lines. THE step SHALL only move forward, in order; a step the player already did is skipped. SHE uses the pointing picture while she gives an order and the herbs picture while she says step 2 (the three herbs are found).
- **R-C3. Idle.** WHEN the player does nothing for `guide.idleSec` (12 s), SHE SHALL say the current step in other words (`stepN_again`).
- **R-C4. Glow of the step.** THE place of the current step SHALL glow softly and slowly (a breathing outline) until the step is done: the ceiling bundles, the shelves, the aloe, the cutting board, the vessels.
- **R-C5. Sway.** EVERY bundle that can be picked SHALL sway gently on its string (2 to 4 s a swing, a few degrees, each its own rhythm): the clip of its picture rectangle turned around its top point. SIX more bundles are drawn in code (mint, dill, St John's wort, nettle, wild garlic, hop cones), all wrong, with their own lines.
- **R-C6. Jars around the room.** BESIDES the cupboard THE hut SHALL have eight code-drawn jars, pots and sacks standing on surfaces of the picture (sink counter, table, window sill, stove mantel, hearth floor, lower shelf, floor by the basket, the skeleton's lap) and the wooden bucket (`trash_bucket.webp`) with rubbish. Each visit, ginger and turmeric SHALL stand on two different places out of the nine (the cupboard counts once); every other jar is a decoy with the author's line. Jar spots SHALL keep clear of the bundles.
- **R-C7. Try me.** EVERY jar that can be picked SHALL have a soft, slowly breathing warm rim along its edge; WHEN tried and wrong, THE rim SHALL dim; WHEN right, THE jar SHALL fly to the satchel (+5) and its place SHALL stay empty. A tap SHALL bring the jar closer, show its ingredient and name, and then: right flies to the satchel; wrong shakes, says its line, costs 1 point once and goes back.
- **R-C8. Vessels.** WHEN chopping is done, THE three vessels SHALL slide onto the table one by one, each with a soft "tock" (`tock.mp3`, made in code by `tool/make_tock.py`), and she says step 5.
- **R-C9. List.** A narrow list of the six ingredients (thyme, marjoram, rosemary, ginger, turmeric, aloe) SHALL be visible: grey until found, in colour with a small tick when found (in the middle of the top bar, or in a thin row under it on a narrow screen). It takes no taps.
- **R-C10. Door.** THE hut door (picture rectangle `door.rect`) SHALL be tappable at any time. A tap SHALL ask "Back to the crossroads?" with "Yes" and "Stay"; Yes SHALL go back to the crossroads with all progress kept, Stay closes the question. WHEN the base is made, THE door SHALL glow softly, and at the crossroads THE Dragon or the Leshy SHALL say one line (`back_from_yaga_base`) before the signs work again.
- **R-C11. Score.** THE top bar of every game screen SHALL show a small glowing score counter with a star. EVERY change of the score SHALL show "+N / -N" where it happened, fly it to the counter, and tick the counter to the new number with a short pulse (green-gold for plus, red for minus). The counter reads only `JournalState.score`; it works with the sound off and on every screen size.
- **R-C12. No unfinished texts.** NO scene file SHALL contain `TODO: text from author`; a test scans `assets/data`.

## Introduction

The inside of Baba Yaga's hut (`YagaHutScreen`) becomes the first real cooking scene. The apprentice gathers Baba Yaga's part of the recipe `vodyanoy_elixir` (group `yaga`: aloe gel, ginger, turmeric, thyme, marjoram, rosemary). Three herbs hang from the ceiling (picture hit areas), two sleep in jars (a cupboard overlay), the aloe lies on the table. When all six are gathered the apprentice chops them on a cutting board and puts them into the right vessel: the carved box ("where magic keeps"). A wrong vessel makes borscht. The hut is alive: a spider, a skeleton that peeks, and a skeleton that points at every mistake.

All positions, names, points, timings and texts live in `assets/data/yaga_kitchen.json`. Player-facing texts are copied word for word from the author's task. A text the author has not given yet is the visible marker `TODO: text from author`. Everything that works stays. Dart 3.1, no new package, nothing is committed or pushed.

## Glossary

- **Hut_Screen**: `YagaHutScreen`.
- **Kitchen_Config**: `assets/data/yaga_kitchen.json`, read by `YagaKitchenConfig`.
- **Picture**: `yaga_hut_inside.webp`, 1536 x 719 pixels. "Picture pixels" are measured on it.
- **Picture_Map**: the picture-to-screen mapping of the hut (`BoxFit.cover` plus the gliding alignment).
- **Hit_Area**: a rectangle in picture pixels that can be tapped: a hanging bundle, a shelf, the aloe.
- **Bundle**: one of the 12 herb bundles under the ceiling. 3 are right, 9 are wrong.
- **Kitchen_Game**: the UI-free rules class (`lib/game/yaga_kitchen.dart`).
- **Gathered_Set**: the ingredient ids the apprentice already has.
- **Ledger**: the journal (`JournalState`) through the `KitchenLedger` interface.
- **Cupboard**: the overlay with eight code-drawn jars.
- **Board**: the code-drawn cutting board.
- **Vessel**: the clay pot, the wooden bowl or the carved box.
- **Skeleton_Pop**: `skeleton_point.webp` appearing at a screen edge after a wrong choice.

## Requirements

### Requirement 1: Data-driven scene

**User Story:** As the author, I want positions, names, points, timings and texts in a data file, so that I can tune the kitchen without code.

#### Acceptance Criteria

1. THE Kitchen_Config SHALL define the 12 Bundles (id, ingredient, name, right or wrong, rectangle, line), the two shelves, the eight jars, the aloe, the points, the chopping, the spider, the skeleton peeks and walk, the timings and the texts.
2. THE parser SHALL reject a rectangle outside the Picture, an unknown required ingredient, and a missing field, naming the field.
3. THE required ingredients SHALL equal the group `yaga` of `recipes.json`.
4. THE widgets SHALL hold no hard-coded position, point value, timing or text.

### Requirement 2: Hanging herbs

1. WHEN the player taps inside a Bundle's rectangle, THE Hut_Screen SHALL map the tap through the Picture_Map, also while the picture glides, and on phone and wide screens.
2. WHERE Hit_Areas overlap, THE smaller one SHALL win; equal areas are decided by the one whose centre is nearer the tap.
3. WHEN a Bundle is tapped, it glows softly and its name appears under it.
4. WHEN the Bundle is right, THE clip of that rectangle of the picture SHALL lift, swing once and fly to the book button; a dark gap SHALL stay on the string; the player gets the points for a right ingredient.
5. WHEN the Bundle is wrong, it SHALL sway on its string, code-drawn dust SHALL fall, its line SHALL be shown, and one point SHALL be taken. A wrong Bundle can be tapped again but costs a point only once.
6. THE marjoram picture SHALL be drawn in code.

### Requirement 3: Jars

1. THE two shelves SHALL glow faintly; a tap SHALL open the Cupboard.
2. THE Cupboard SHALL show eight jars drawn in code with the ingredient picture inside; ginger and turmeric are right; paprika, cinnamon, nutmeg, black pepper, bay leaf and oregano are decoys.
3. THE order of the jars SHALL be shuffled at every visit.
4. A right jar SHALL send its ingredient to the book (right points); a wrong jar SHALL rattle and cost a point once.
5. THE close button SHALL return to the hut.

### Requirement 4: Aloe

1. THE aloe leaf SHALL lie on the table; a tap SHALL add it to the Gathered_Set and send it to the book.

### Requirement 5: Chopping

1. WHEN all six ingredients are gathered, THE Board SHALL appear over the table.
2. THE player SHALL swipe or tap the Board 5 times; each stroke makes the pieces smaller and sends small bits jumping; the aloe becomes `aloe_gel_cubes.webp`.
3. EACH stroke SHALL play a chopping sound made in code (`tool/make_chop.py`).

### Requirement 6: Vessels

1. AFTER the fifth stroke THE three Vessels SHALL stand on the table; the player drags the chopped herbs onto one or taps one.
2. THE carved box SHALL be correct: lid closes, glows green through the cracks, opens, a vial rises and flies to the book; the base points are awarded; Yaga says the base line.
3. THE clay pot and the wooden bowl SHALL be wrong: steam bursts, a bowl of borscht appears, Yaga laughs and says the borscht line, one point is taken (once per Vessel), the borscht fades and the chopped herbs return to the Board.

### Requirement 7: Life in the hut

1. A spider SHALL go down on a thread from time to time in the top right web and climb back.
2. A skeleton SHALL peek from behind the stove edge or the door and hide; sometimes `skeleton_walk.webp` crosses the floor and leaves.
3. ON every wrong choice THE `skeleton_point.webp` SHALL pop up at a screen edge for about 1.5 s with the skeleton giggle.
4. THE life SHALL NOT take taps.
5. THE existing bats, ghost, fire and steam stay.

### Requirement 8: Score, journal and memory

1. EACH event (right ingredient, wrong ingredient, base made, borscht) SHALL be one journal entry with its points, written in one place (`JournalState.record`).
2. THE score SHALL never go below 0; a point is taken only once per wrong item.
3. THE gathered ingredients, the paid penalties, the chopping strokes and the base SHALL be kept when the player leaves and comes back, and saved locally.
4. A gathered ingredient SHALL tick its box in the recipe.

### Requirement 9: Reusable vessels and glow

1. `lib/widgets/kitchen_vessels.dart` SHALL hold the jars, pot, bowl, box, board, marjoram bundle, vial, and the flaxseed oil bottle and the maple syrup jar (not placed in any scene yet).
2. THE ingredient picture widget SHALL have `glow: true` (violet-blue outline), off by default and not used in the hut.

### Requirement 10: Tests and documents

1. THE project SHALL have unit tests for the rules, a property test (the score never counts the same wrong item twice; the Gathered_Set only grows), and widget tests (hut opens, hit map on two screen sizes, cupboard opens and closes, vessels paint, both new bottles).
2. `devpost/build-log.md` SHALL get the 12 November entry; the README sections "How it is built" and "Property-based testing" SHALL be updated.

## Part D: Entrance and task note (18 November)
Source: the author's screen recordings of the hut. The hut started in the middle, the apprentice was invisible, and the goal line and herb strip covered the bundles.

### Requirement 11: The entrance (first visit)
1. WHILE `introSeen` is false, WHEN the hut opens, THE hut SHALL be empty (no Baba Yaga, no task note) and the cat's eyes SHALL keep blinking.
2. WHEN `entrance.startMs` has passed, THE door SHALL creak (`creak`) with a short soft flash at `door.rect`, and Baba Yaga SHALL appear at the door and glide to her place facing the player.
3. THE stop of Baba Yaga SHALL NOT intersect `tableBook.rect` mapped to the screen, and the book SHALL be fully on the screen, for every screen from 0.45 to 2.2 aspect ratio; WHERE nothing fits she MAY shrink down to `entrance.minScale`.
4. WHEN she has arrived, she SHALL say `enter_yaga_who`; WHEN it ends, THE apprentice's hands (`hands_book_sleeves.webp` with the hands picture) SHALL slide in from the bottom edge and the apprentice SHALL say `enter_apprentice_reply` with the bubble tail at the hands; WHEN it ends, THE hands SHALL slide out.
5. THEN Baba Yaga SHALL say `enter_yaga_book` in the pose `point`; WHEN it ends, THE book on the table SHALL pulse with the hint `book_tap_hint`.
6. WHEN the book is tapped, THE task note SHALL open, `introSeen` SHALL become true and the herb hunt SHALL start; BEFORE that, taps on bundles SHALL do nothing and the view SHALL NOT be dragged.
7. WHILE `introSeen` is true, THE hut SHALL skip the entrance: Baba Yaga stands in her place and the task note is there, folded.
8. THE debug jump to the hut SHALL also mark the satchel packed (debug builds only), so the top bar shows the satchel as in the real game.

### Requirement 12: The task note
1. THE hut SHALL show a parchment note with `task_title`, the text of the step (`task_herbHunt`, `task_mortar`, `task_done`) and, during the hunt, the herb strip; THE old goal line and top herb strip SHALL be gone.
2. THE player SHALL be able to drag the note; its rectangle SHALL always lie fully inside the screen and below the top bar.
3. THE player SHALL be able to fold the note to a tab and open it again; its place and folded state SHALL be kept for the visit.
4. THE first time the note is open, `task_window_hint` SHALL show once and fade.
5. THE note SHALL NOT take taps outside its own rectangle.
6. ON a screen with an aspect ratio below 0.65 the note SHALL first appear near the bottom.
7. WHEN the hut is done, THE note SHALL say `task_done` and the door button in the top bar SHALL pulse.

### Requirement 13: One bubble of Baba Yaga
1. AT any time at most one bubble of Baba Yaga SHALL be on the screen (a new line replaces her older bubble).

## Part E: One scene from door to door (18 November, evening)
The author's playthrough showed holes in the logic: Baba Yaga helped for free, the gifts flew in by themselves (35 of 50 points for nothing), a pointing hand gave the answer away, "go back" was shown as a task, and the way out was a small icon plus a question.

### Requirement 14: Baba Yaga's deal
1. AFTER `enter_yaga_book`, Baba Yaga SHALL say `enter_yaga_deal` (half of the herbs for her back, half for the Water Spirit) before the book pulses.
2. WHEN the book on the table is tapped, THE Herbarium page SHALL open with "Find them".
3. ON the first visit the apprentice's hands with the book SHALL be on screen from the first line.

### Requirement 15: The hunt without a pointing hand
1. DURING the hunt no pointing hand SHALL show; the cat and the herbal are the hints.
2. Baba Yaga's idle line SHALL come only after `idleMs` (20 s) without input and SHALL take turns over three lines.
3. ALL bundles under the ceiling SHALL sway; five more bundles (`other1..5`) answer as wrong with `decoy_other`, −1 once each.

### Requirement 16: Gifts and the yarn ball
1. AFTER the mortar, ginger, turmeric (table) and the aloe pot SHALL glow and the apprentice's open hands SHALL wait; each gift SHALL be taken by a tap, once, for 0 points.
2. WHEN all gifts are taken, Baba Yaga SHALL give the locked yarn ball (`yarn_bubble`), +`pointsYarn` (10) once; it SHALL go into the satchel (`yarn_ball`).
3. THE mortar SHALL pay `pointsBase` (10); the hut maximum SHALL be 35.
4. A reload in the middle of the gifts SHALL offer the gifts again; nothing SHALL be paid twice.

### Requirement 17: The way out
1. WHEN the yarn ball is given, THE task note SHALL disappear, a golden arrow SHALL bob over the door and Baba Yaga SHALL say `exit_go`.
2. THEN a tap on the door (picture or top bar) SHALL leave at once, without the exit question.

## Part F: Baba Yaga alive, the door at her finger (19 November; by Claude, verified by Kiro)
Requirements 16.2 (the yarn ball goes to the satchel at once) and 17.1 (a golden arrow over the door) are replaced by 21 and 22 below.

### Requirement 18: The entrance order
1. ON the first visit Baba Yaga SHALL speak first (`enter_yaga_who`); the apprentice's hands SHALL slide in and answer only after her words.
### Requirement 19: Her poses
1. THE guide SHALL have the poses `point` (entrance, gifts), `sit`, `herbs` (mortar), `angry` and `point_left`.
2. DURING the herb hunt she SHALL sit on an upturned mortar (`sit`, 55 frames played once, the last frame stays); the picture SHALL be mirrored at the right edge (`mirrorSide`) and her body SHALL stay at `anchorX` so the move does not jump.
3. AFTER a wrong bundle or a circle faster than 260 ms she SHALL show `angry` for 1.5 to 2 s.
4. WHEN the hut is finished she SHALL show `point_left` (38 frames, once); the picture SHALL be mirrored at the left edge and `tip` SHALL name her fingertip in the last frame.
5. A pose SHALL accept `frames` (dir, prefix, count, fps), `fps`, `tip`, `mirrorSide` and `anchorX` in `yaga_kitchen.json`; a pose without `frames` stays a still picture.
6. THE hut SHALL preload the frames of her poses when it begins; while frames load, the first frame (or nothing) SHALL show, never a coloured box (`FrameAnimationWidget.loading`).
### Requirement 20: Visitors
1. EVERY 6 to 14 s one of bat, pumpkin, ghost or cat SHALL cross the hut (never the same one twice in a row); it SHALL take no taps and SHALL stop with the pause.
### Requirement 21: Gifts and the yarn ball stay in the palms
1. A taken gift SHALL land and stay in the open palms.
2. THE yarn ball (`held_yarn`) SHALL lie in the palms, glowing, until the apprentice taps it; only then it and the gifts SHALL fly to the satchel and `giveYarn()` SHALL run.
3. THE hands pictures SHALL be wide with sleeves drawn on: `hands_book_wide`, `hands_open_wide` (`ApprenticeHands.sideExtra`), `hands_grip_wide` (mortar).
### Requirement 22: The golden door
1. WHEN her arm is up (the length of `point_left`), a round golden door (`hut_finger_door`) SHALL come down from the top bar to her fingertip, grow and pulse; the door in the top bar SHALL hide.
2. A tap on it SHALL leave the hut at once. Bubbles SHALL keep off it (`_avoid`).
3. A visit to a finished hut SHALL show the same door.
### Requirement 23: Cat texts
1. THE cat hint SHALL be the line "Listen to the cat: it purrs near the right ones"; no visible hint SHALL be added (the author's choice).
### Requirement 24: Small fixes
1. BOOK ribbons SHALL stop before the close button; `wizard_road.json` SHALL say "someone new"; the kick scene SHALL show Baba Yaga at `heightFraction` 0.84; four satchel pictures SHALL live in `assets/images/finale/`.
### Requirement 25: The aloe is ticked, the aloe tip fits (2 December)
1. THE gift `aloe` SHALL tick the recipe line `aloe_gel` in the book (`KitchenStore._recipeIds`).
2. THE line `gift_aloe_tip` SHALL NOT say to cut the leaf; the author's new text is in `yaga_kitchen.json`. The printed card still says how to cut it at home.
