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
