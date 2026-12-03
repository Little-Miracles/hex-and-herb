# Requirements Document

## Introduction

Today the game stops before its main action. Two book tasks ("Warm up the Water Spirit", "Find the essence at the Magician's") open but can never be completed, the Wizard's laboratory has nothing to do, and there is no ending. This feature closes the story of the first guest, Vodyanoy, from start to end: the player gathers the Magician's part in the laboratory, brews the elixir at the crossroads, gives it to Vodyanoy, and receives a finished book with the real recipe to print.

Scope limits: no new characters; the Academy, intro, spell game, ropes, gates and Baba Yaga's kitchen stay unchanged except where a requirement names them. The quest chain (what the guest needs, where it is gathered, how it is brewed, the recipe card) is keyed by the guest id `vodyanoy`, so later guests can be added as data plus pictures. The telescope belongs to Vodyanoy's quest only.

All player-facing texts in this document are the author's. They are copied word for word into data and config files, in English only, and are never rewritten, shortened or paraphrased. Existing code that this feature builds on: `lib/screens/wizard_lab_screen.dart`, `lib/widgets/lab_life.dart`, `lib/game/yaga_kitchen.dart`, `lib/screens/yaga_hut_screen.dart`, `assets/data/yaga_kitchen.json`, `lib/widgets/kitchen_vessels.dart`, `lib/widgets/ingredient_image.dart`, `lib/game/journal_state.dart`, `assets/data/journal.json`, `lib/game/recipe_store.dart`, `assets/data/recipes.json`, `lib/widgets/recipe_page.dart`, `lib/widgets/journal_page.dart`, `lib/widgets/book_overlay.dart`, `lib/game/artifacts_state.dart`, `lib/screens/crossroads_screen.dart`, `lib/widgets/guest_stage.dart`, `lib/game/wizard_return_plan.dart`, `lib/game/hut_exit.dart`, `lib/widgets/points_float.dart`, `lib/widgets/score_counter.dart`.

## Glossary

- **Game**: The Hex & Herb Flutter web application.
- **Journal**: The game component in `journal_state.dart` that is the only place that writes events and points.
- **Ledger**: The record of point events kept by the Journal.
- **Book**: The overlay in `book_overlay.dart` with the tabs Tonight, Artifacts and Recipes.
- **Tonight_Tab**: The Book tab that lists tasks and events with the score.
- **Recipes_Tab**: The Book tab that shows recipe cards.
- **Points_Float**: The floating award widget near the Book button (`points_float.dart`).
- **Progress_Chip**: A small chip under the top bar that shows the count of a running gathering step.
- **Completion_Banner**: A non-blocking banner that announces a completed task.
- **Gold_Seal**: A seal drawn in code and shown on a completed task in the Tonight_Tab.
- **Laboratory**: The Wizard's laboratory screen (`wizard_lab_screen.dart`).
- **Wizard**: The Magician character who speaks in the Laboratory.
- **Magician_Item**: One of the six items placed in the Laboratory: three right items and three decoys.
- **Right_Item**: Lemon, flaxseed oil or honey.
- **Decoy_Item**: Olive oil, lime or maple syrup.
- **Lab_Items_Config**: The config file with the rectangles (in picture pixels) of the six Magician_Items, in the style of `yaga_kitchen.json`.
- **Name_Tag**: A small label that shows an item name for 2 seconds after the first tap.
- **Telescope**: The telescope in the Laboratory picture.
- **Telescope_View**: The close-up of the Telescope drawn in code.
- **Ring**: One of two brass rings around the lens, each with a mark.
- **Constellation**: The Water Bearer pattern of 5 to 6 stars in the Telescope_View.
- **Starlight_Vial**: The crystal vial on the table that fills when the Telescope_View is solved.
- **Satchel**: The inventory in `artifacts_state.dart`.
- **Herbal_Base**: The satchel item made in Baba Yaga's kitchen.
- **Magician_Part**: The Satchel item `magician_part`: the three Right_Items plus the Starlight_Vial, one card.
- **Elixir**: The Satchel item `elixir` made at the brew.
- **Flaxseed_Oil_Spoon**: The Satchel item `flaxseed_oil_spoon`.
- **Crossroads**: The crossroads screen (`crossroads_screen.dart`).
- **Brew**: The three-step sequence at the Crossroads: Dragon's warmth, then the Forest Keeper's mix.
- **Cauldron**: The cauldron on a small tripod in front of the stump.
- **Warmth_Gauge**: The vertical gauge beside the Cauldron with a green "warm" zone in the middle and a red "too hot" zone on top.
- **Needle**: The indicator of the Warmth_Gauge.
- **Forest_Keeper**: The Crossroads character who guides the mix.
- **Dragon**: The Crossroads character who warms the water.
- **Vodyanoy**: The Water Spirit guest, shown in his window with the guest card and shiver frames.
- **Give_Step**: The scene in which the Flaxseed_Oil_Spoon and the Elixir glass appear in front of Vodyanoy.
- **Finale_Book**: The Book opened automatically on the Recipes_Tab after the Give_Step.
- **Recipe_Card**: The `card` text of `vodyanoy_elixir` in `recipes.json`.
- **Print_Page**: The clean printable page produced by the Print / Save as PDF button.
- **Dawn_Crossroads**: The existing Crossroads picture with a warm dawn tint applied in code.
- **Drawing_Rules**: The rules for code-drawn objects stored in `.kiro/steering/drawing.md`.
- **Code_Drawn_Object**: Any new object drawn in code: cauldron, vial, spoon, glass, Telescope_View, Warmth_Gauge, Gold_Seal.
- **Debug_Jump**: A debug menu entry that moves the Game to a given state.
- **Picture_Slot**: An optional picture path in the config for one Code_Drawn_Object.
- **Slot_Config**: The data file that lists all Picture_Slots (`assets/data/finale_slots.json`).

## Requirements

### Requirement 1: Feedback that names the reason of every award

**User Story:** As a player, I want to see why points were given or taken, so that I understand what happened in every scene.

#### Acceptance Criteria

1. WHEN the Journal records an event with points, THE Points_Float SHALL show the sign (`+` for gains, `−` for penalties), the absolute number of points, the separator " · " and the text the event was recorded with, for example `+5 · Herb found: Thyme`, `−1 · Not this one: Dill` and `+20 · Herbal base ready`.
2. WHEN the Journal records an event with points, THE Points_Float SHALL stay visible for 2 seconds and SHALL NOT block player input while visible.
3. WHEN a new task is added to the Journal, THE Points_Float SHALL show `New task: ` followed by the task text, for 2 seconds, without blocking input.
4. WHILE a gathering step is running in Baba Yaga's kitchen, THE Progress_Chip SHALL show the label `Herbal base` followed by a space, the found count, a slash and the total, for example `Herbal base 4/6`, and SHALL update the found count within 500 ms of each correct item being found.
5. WHILE a gathering step is running in the Laboratory, THE Progress_Chip SHALL show the label `The Magician's part` followed by a space, the found count, a slash and the total, for example `The Magician's part 1/3`, and SHALL update the found count within 500 ms of each correct item being found.
6. THE Progress_Chip SHALL be placed directly under the top bar, SHALL NOT overlap the top bar controls, and SHALL remain fully visible on every layout from phone portrait to landscape.
7. WHEN a gathering step is done, THE Progress_Chip SHALL hide within 500 ms.
8. WHEN a task is completed, THE Completion_Banner SHALL show `Task completed: ` followed by the task text for 2 seconds without blocking input, and SHALL then disappear.
9. WHEN a task is completed, THE Tonight_Tab SHALL show a Gold_Seal on that task, and the Gold_Seal SHALL remain shown for as long as the Tonight_Tab lists that task.
10. IF a recorded penalty would bring the score below 0, THEN THE Journal SHALL set the score to 0, and THE Points_Float SHALL still show the penalty entry with its original number.
11. THE Journal SHALL record the penalty of each wrong item once per item, so that tapping the same wrong item again leaves the score unchanged and shows no second Points_Float for that item.

### Requirement 2: Laboratory gathering of the Magician's part

**User Story:** As a player, I want to search the Wizard's shelves for the right items, so that I can gather the Magician's part of the elixir.

#### Acceptance Criteria

1. WHEN the Wizard's greeting in the Laboratory ends, THE Wizard SHALL say: "Lemon, flaxseed oil and honey — they are somewhere on my shelves. Bring them to the table."
2. WHILE the gathering step is active, WHEN 20 seconds pass since the later of the gathering step start and the most recent Right_Item taken, THE Wizard SHALL say once: "Look where the light is warm. My shelves keep the honest things." and THE Laboratory SHALL restart the 20-second count only after the next Right_Item is taken.
3. WHEN the gathering step starts, THE Laboratory SHALL show exactly six Magician_Items (lemon, flaxseed oil, honey, olive oil, lime and maple syrup) at the rectangles stored in the Lab_Items_Config.
4. THE Lab_Items_Config SHALL define one rectangle in picture pixels for each of lemon, flaxseed oil, honey, olive oil, lime and maple syrup, each placed on a free spot of a shelf or the table, with no two rectangles overlapping and each rectangle at least 44×44 screen pixels when displayed on a 1280×800 screen.
5. THE Laboratory SHALL draw each Magician_Item with the ingredient picture and the violet-blue glow, and SHALL draw the flaxseed oil bottle and the maple syrup jar with the vessels in `kitchen_vessels.dart`.
6. IF an ingredient picture is missing, THEN THE Laboratory SHALL draw a colored labeled placeholder at the item's rectangle and keep the item tappable.
7. WHEN the player taps a Magician_Item that has not been tapped before, THE Laboratory SHALL sway the item and show its Name_Tag for 2 seconds without any point change.
8. WHEN the player taps the same Magician_Item within the 2 seconds its Name_Tag is shown, THE Laboratory SHALL take the item and hide the Name_Tag.
9. WHEN the 2 seconds of a Name_Tag end without a second tap, THE Laboratory SHALL hide the Name_Tag, leave the item in place and require a new first tap before the item can be taken.
10. WHEN a Right_Item is taken, THE Laboratory SHALL fly the item to the Book and THE Journal SHALL record 5 points once for that item with the text `Found: ` followed by the item name, for example `+5 · Found: Lemon`.
11. WHEN a Decoy_Item is taken for the first time, THE Journal SHALL record −1 point once for that item and THE Laboratory SHALL show a Wizard bubble for 2 seconds that needs no closing.
12. WHEN the olive oil is taken, THE Wizard bubble SHALL say: "Olive oil? Good for a salad, not for this elixir."
13. WHEN the lime is taken, THE Wizard bubble SHALL say: "A lime is not a lemon, apprentice. Look again."
14. WHEN the maple syrup is taken, THE Wizard bubble SHALL say: "Sweet, but the recipe asks for honey."
15. WHEN a taken Decoy_Item has already been paid, THE Journal SHALL record no further penalty for it.
16. WHEN the lemon, flaxseed oil and honey are all found, THE Wizard SHALL say: "Good. Now they need starlight. Come to the telescope." and THE gathering step SHALL end.
17. WHEN the gathering step ends, THE Laboratory SHALL ignore further taps on Magician_Items and THE Journal SHALL record no further points from them.
18. THE Laboratory gathering SHALL reuse the rules and the Ledger of `yaga_kitchen.dart`.

### Requirement 3: The telescope and the starlight

**User Story:** As a player, I want to turn the telescope rings to catch starlight, so that I can complete the Magician's part.

#### Acceptance Criteria

1. WHEN the Wizard has finished saying the telescope line, THE Laboratory SHALL make the Telescope glow softly within 1 second, with the glow pulsing in a cycle of 2 seconds until the player taps the Telescope.
2. WHEN the player taps the glowing Telescope, THE Laboratory SHALL open the Telescope_View within 500 milliseconds.
3. THE Telescope_View SHALL show a round night sky in a brass rim, the Constellation drawn faint, and two Rings around the lens, each with a mark.
4. WHEN the player drags horizontally on a Ring, THE Telescope_View SHALL rotate that Ring in the direction of the drag by an angle proportional to the drag distance, and SHALL rotate only the Ring that was touched at the start of the drag.
5. WHEN the marks of both Rings are within ±8° of the top position, THE Telescope_View SHALL light up the Constellation, draw a silver-blue beam into the Starlight_Vial and fill the Starlight_Vial labelled `Starlight vial`, completing the beam and fill within 3 seconds.
6. WHEN the Starlight_Vial is filled, THE Wizard SHALL say: "Starlight caught. The essence is yours — the Water Spirit is waiting."
7. THE Telescope_View SHALL treat the result as solved when both marks are within ±8° of the top position, regardless of the order in which the two Rings were dragged and regardless of how many drags were made.
8. THE Telescope_View SHALL deduct 0 points for wrong turns and SHALL NOT limit the number of turns.
9. WHEN the Starlight_Vial is filled, THE Journal SHALL complete the task `magician_essence` with 20 points.
10. THE file `journal.json` SHALL contain `"points": [20]` for the task `magician_essence` and keep its existing text.
11. WHEN the Starlight_Vial is filled, THE Satchel SHALL receive the item `magician_part` as exactly one card.
12. IF the player taps the Telescope before the Wizard has finished saying the telescope line, THEN THE Laboratory SHALL NOT open the Telescope_View and SHALL keep the Telescope without a glow.
13. IF the Starlight_Vial is already filled, THEN THE Laboratory SHALL NOT award the points for `magician_essence` a second time and THE Satchel SHALL NOT receive a second `magician_part` card.
14. WHEN the player closes the Telescope_View before the Starlight_Vial is filled, THE Laboratory SHALL return to the scene with the Telescope still glowing, and the Telescope_View SHALL show both Rings at their last positions when reopened.

### Requirement 4: Leaving the laboratory

**User Story:** As a player, I want to leave the laboratory and return to the crossroads with the essence, so that the brew can start.

#### Acceptance Criteria

1. THE Laboratory SHALL provide a door hit zone with a minimum tappable size of 44×44 px that, when tapped, shows a confirmation prompt with the text "Back to the crossroads?" and a confirm choice and a cancel choice.
2. WHEN the player cancels the confirmation prompt, THE Laboratory SHALL close the prompt, remain on the Laboratory screen, and leave the Satchel contents and the gathering state unchanged.
3. WHEN the player confirms the exit and the Magician_Part is in the Satchel, THE Laboratory SHALL return the exit result `leftWithEssence` to the Crossroads, in the style of `hut_exit.dart`, and close the Laboratory screen.
4. WHEN the player confirms the exit and the Magician_Part is not in the Satchel, THE Laboratory SHALL return a different exit result than `leftWithEssence` (in the style of `hut_exit.dart`), and the Crossroads SHALL NOT start the brew.
5. WHEN the Crossroads receives `leftWithEssence`, THE Crossroads helper SHALL say, word for word and with the same punctuation: "Starlight in a bottle! Now let us see what the old book says."
6. WHEN the player returns to the Laboratory after `leftWithEssence` has been returned, THE Laboratory SHALL show the finished state, with the Magician_Part kept as collected, and SHALL NOT show the gathering step a second time.

Texts note: the door prompt text and the helper line are the author's. The confirm and cancel labels are the existing `Yes` and `Stay` (`exit_yes`, `exit_stay` in `wizard_road.json`).

### Requirement 5: Brew start and guidance at the crossroads

**User Story:** As a player, I want the brew to begin by itself when I hold both parts, so that I am not asked to do anything extra.

#### Acceptance Criteria

1. WHEN the player arrives at the Crossroads with both the Herbal_Base and the Magician_Part in the Satchel, THE Crossroads SHALL start the Brew within 1 second of the Crossroads becoming interactive, without requiring any button press or tap.
2. IF the player is at the Crossroads with the Herbal_Base and without the Magician_Part, THEN THE Forest_Keeper SHALL say: "You have Baba Yaga's herbs. The Magician still owes you his part." AND THE Crossroads SHALL NOT start the Brew.
3. IF the player is at the Crossroads with the Magician_Part and without the Herbal_Base, THEN THE Forest_Keeper SHALL say: "Starlight, yes — but the herbs are still at Baba Yaga's." AND THE Crossroads SHALL NOT start the Brew.
4. WHEN the Brew starts, THE Crossroads SHALL show the Cauldron on a small tripod in front of the stump, fully visible within the screen on every layout (phonePortrait, tabletPortrait, landscape, phoneLandscape).
5. WHERE the picture of the cauldron Picture_Slot (`assets/images/crossroads/cauldron.webp`, see Requirement 15) exists, THE Crossroads SHALL draw the Cauldron with that picture, scaled uniformly without stretching.
6. IF the picture of the cauldron Picture_Slot is missing or fails to load, THEN THE Crossroads SHALL draw the Cauldron in code following the Drawing_Rules, and THE Brew SHALL still start and remain playable.
7. WHEN the Brew starts, THE Forest_Keeper SHALL say: "Back with both hands full! Herbs from the hut and starlight from the tower."
8. WHEN the Forest_Keeper has finished the start line (the text has finished typing and the bubble has been closed, skipped or advanced), THE Dragon SHALL say: "And the warm water is mine. Warm, not boiling — this is a morning drink, not a soup!" AND THE Crossroads SHALL NOT play the Forest_Keeper and Dragon voice sounds at the same time.
9. WHEN the player re-enters the Crossroads after the Brew has already started, THE Crossroads SHALL show the Cauldron without repeating the start lines from criteria 7 and 8.

### Requirement 6: Dragon's warmth

**User Story:** As a player, I want to warm the water with the Dragon's breath, so that the elixir is warm and not boiling.

#### Acceptance Criteria

1. WHEN the Dragon has said the warm-water line, THE Crossroads SHALL show the Warmth_Gauge beside the Cauldron within 500 ms, with the Needle at 0 on a scale of 0 to 100, a green zone from 40 to 60 in the middle, and a red zone from 85 to 100 on top.
2. WHILE the player presses and holds on the Dragon, THE Dragon SHALL breathe a thin golden flame and THE Warmth_Gauge SHALL raise the Needle at 25 units per second, up to a maximum of 100.
3. WHILE the player does not press the Dragon, THE Warmth_Gauge SHALL lower the Needle at 10 units per second, down to a minimum of 0.
4. WHILE the Needle stays in the green zone, THE Brew SHALL count the continuous time in the green zone.
5. WHEN the Needle leaves the green zone, THE Brew SHALL reset the continuous green time to 0.
6. WHEN the continuous green time reaches 3 seconds, THE Brew SHALL end the warmth step, THE Dragon SHALL stop the flame, and THE Warmth_Gauge SHALL ignore further presses on the Dragon.
7. WHEN the Needle enters the red zone, THE Crossroads SHALL show a steam burst lasting 1 second and THE Warmth_Gauge SHALL move the Needle to 50 within 500 ms.
8. WHEN the Needle enters the red zone, THE Forest_Keeper SHALL say: "Too hot! Aloe does not like boiling."
9. WHEN the Needle enters the red zone, THE Journal SHALL record no point change.
10. WHEN the warmth step ends, THE Dragon SHALL say: "Just warm. Like a summer morning." and THE Journal SHALL record 10 points once, with the text `The water is warm`.

### Requirement 7: The Forest Keeper's mix

**User Story:** As a player, I want to add the herbs, stir and add the starlight in the right order, so that I brew the elixir myself.

#### Acceptance Criteria

1. WHEN the warmth step ends, THE Crossroads SHALL show the Satchel strip with the Herbal_Base card and the Magician_Part card within 500 ms.
2. WHEN the player releases the Herbal_Base card over the Cauldron, THE Cauldron SHALL turn the water emerald within 1 second and THE Satchel SHALL remove the Herbal_Base card from the strip.
3. IF the player releases the Herbal_Base card outside the Cauldron, THEN THE Satchel SHALL return the card to the strip within 500 ms and THE Crossroads SHALL keep the current step unchanged.
4. WHILE the Herbal_Base is in the Cauldron and the stir count is below 3, THE Crossroads SHALL show a circular arrow over the Cauldron that guides a stirring motion.
5. WHEN the player draws one full circle (at least 330 degrees of continuous rotation in either direction) over the Cauldron, THE Crossroads SHALL turn the ladle once and increase the stir count by 1.
6. IF the player draws less than a full circle and lifts the pointer, THEN THE Crossroads SHALL keep the stir count unchanged.
7. WHEN the stir count reaches 3, THE Brew SHALL accept the Magician_Part and THE Crossroads SHALL hide the circular arrow.
8. IF the player drops the Magician_Part into the Cauldron before the Herbal_Base is added or before 3 stirs are counted, THEN THE Brew SHALL return the card to the Satchel strip within 500 ms and keep its step and stir count unchanged.
9. WHEN the player releases the Magician_Part within the centre of the swirl (within the central 50% of the Cauldron's width) after 3 stirs, THE Cauldron SHALL play bells, gold and violet sparks and glow for 2 seconds.
10. WHEN the Magician_Part is added, THE Forest_Keeper SHALL say: "By root, warm breath and starlight — the elixir is ready." and THE Journal SHALL record 10 points with the text `The elixir is ready` exactly once.
11. WHEN the Magician_Part is added, THE Satchel SHALL remove the Herbal_Base and the Magician_Part and add the Elixir and the Flaxseed_Oil_Spoon.

### Requirement 8: Giving the elixir to Vodyanoy

**User Story:** As a player, I want to give Vodyanoy the oil and the elixir in the right order, so that he is warm again.

#### Acceptance Criteria

1. WHEN the Satchel holds the Elixir, THE Crossroads SHALL open the Vodyanoy window with the same window and guest card as at the start, and Vodyanoy SHALL loop the shiver frames until the Elixir is given or the window closes.
2. WHEN the Vodyanoy window is open, THE Give_Step SHALL show the Flaxseed_Oil_Spoon and the Elixir glass in front of Vodyanoy, both tappable, with neither of them given yet.
3. WHEN the player taps the Elixir glass while the Flaxseed_Oil_Spoon has not been given, THE Give_Step SHALL keep both items visible and tappable and SHALL NOT give the Elixir, and Vodyanoy SHALL say: "Brrr… the old book says — a spoon of oil first. Turmeric loves a little fat."
4. WHEN the player taps the Elixir glass while the Flaxseed_Oil_Spoon has not been given, THE Journal SHALL record a point change of 0 and SHALL leave the task `guest_vodyanoy` incomplete.
5. WHEN the player taps the Flaxseed_Oil_Spoon, THE Give_Step SHALL mark the oil as given, keep the Elixir glass tappable, and keep Vodyanoy on the shiver frames.
6. WHEN the player taps the Elixir glass after the Flaxseed_Oil_Spoon has been given, THE Give_Step SHALL play the shiver frames once through to the last shiver frame and then hold the warm frame until the Vodyanoy window closes.
7. WHEN the warm frame is first shown, Vodyanoy SHALL say: "Warm again! I feel the river in me. Thank you, student — your book has earned its page."
8. WHEN the warm frame is first shown, THE Journal SHALL complete the task `guest_vodyanoy` and add exactly 30 points once, regardless of how many times the Elixir glass is tapped afterwards.
9. WHEN the thanks line has finished typing and has stayed on screen for its reading time (at least 5 seconds) or the player has skipped it, THE Crossroads SHALL close the Vodyanoy window.
10. WHEN the Vodyanoy window has closed, THE Dragon SHALL say: "Dawn is coming, student. Open your book."

### Requirement 9: The finished book

**User Story:** As a player, I want a finished book with the real recipe, so that I can make the elixir at home.

#### Acceptance Criteria

1. WHEN the Dragon has said the dawn line, THE Game SHALL open the Finale_Book on the Recipes_Tab within 1 second and without any player input.
2. THE Recipe_Card of `vodyanoy_elixir` in `recipes.json` SHALL contain exactly the following text in its `card` field:

```
Vodyanoy's Morning Elixir

A home recipe, not a medicine. Test for allergies; ask your doctor if pregnant, on medication or have a health condition.

Room-temperature or warm water (200 ml) · Aloe vera gel, clear inner gel only (1 tbsp / 15 g) · Juice of ½ small lemon (~15 ml) · Fresh ginger, 1 thin slice (~1 g) · Fresh turmeric root, 2–3 cm (~2–3 g) · Thyme, 1 small sprig (3–4 cm) · Marjoram, 2–3 leaves · Rosemary, a tiny piece (1–1.5 cm) · Honey, optional (½ tsp) · Flaxseed oil (1 tbsp / 15 ml)

No boiling — a cold-blended elixir.
0. Prepare the aloe: cut off both spiky side edges, 5–7 mm deep. Then slice away the top and bottom skin. Use only the clear inner gel — never the skin or the yellow layer under it.
1. Rinse the herbs. Put everything except the oil into a drink blender, pour in the water and blend.
2. Let it rest for 10–15 minutes.
3. Blend once more, then strain through a sieve.
4. Turmeric's secret: take a spoon of flaxseed oil first, then drink the elixir. Turmeric loves a little fat.

Tip: keep rosemary and ginger tiny — they quickly take over the taste.
```

3. WHEN the Finale_Book shows the Recipe_Card, THE Recipes_Tab SHALL show every ingredient of the recipe in full colour (none greyed out), each with a tick, above the Recipe_Card text, and the full Recipe_Card text SHALL be reachable by scrolling.
4. THE Tonight_Tab SHALL show every journal entry with exactly one marker: its Gold_Seal or its red minus, and no entry SHALL be shown without a marker.
5. THE Tonight_Tab SHALL show the total score at the bottom of its content in the form `Score: ` followed by a whole number of 0 or more.
6. THE Book SHALL show a button labelled `Print / Save as PDF` with a tap target of at least 44×44 px.
7. WHEN the player presses `Print / Save as PDF` on web, THE Game SHALL open the browser print dialog showing the Print_Page within 2 seconds.
8. THE Print_Page SHALL contain the Recipe_Card first, then the Tonight journal entries in the same order as the Tonight_Tab, then the score, on a light background with dark text and with no buttons.
9. THE Game SHALL produce the Print_Page without sending any network request to an external service, so that it works with no internet connection.
10. WHEN the player closes the Finale_Book, THE Game SHALL show the Dawn_Crossroads with no characters on stage and a button labelled `Play again` within 1 second.
11. WHEN the player presses `Play again`, THE Game SHALL clear the saved progress and show the title screen.
12. IF the browser print dialog cannot be opened, THEN THE Game SHALL keep the Finale_Book open on the same tab and show the message: "Printing is not available here. Open the game in a web browser to save your book."
13. IF clearing the saved progress fails when the player presses `Play again`, THEN THE Game SHALL still show the title screen and SHALL NOT show an error to the player.

### Requirement 10: Recipe progress from grey to colour

**User Story:** As a player, I want to see which recipe ingredients I have found, so that I see the recipe fill with colour as I play.

#### Acceptance Criteria

1. WHEN the Recipes_Tab is opened, THE Recipes_Tab SHALL show exactly one picture for every ingredient listed in the recipe, with no ingredient missing and no ingredient shown twice.
2. THE Recipes_Tab SHALL draw the pictures for marjoram and the flaxseed oil bottle in code, and every other ingredient picture SHALL come from the existing ingredient images.
3. IF an ingredient picture file is missing, THEN THE Recipes_Tab SHALL show a colored labeled placeholder with the ingredient name at the same size as the picture, and the other ingredients SHALL still be shown.
4. WHILE an ingredient has not been found, THE Recipes_Tab SHALL show its picture in greyscale (no colour saturation) at 40% opacity or lower, without a tick.
5. WHEN an ingredient has been found in Baba Yaga's kitchen or the Laboratory, THE Recipes_Tab SHALL show its picture in full colour at 100% opacity with a tick, no later than 500 ms after the Recipes_Tab is next shown or, if the tab is already open, after the item is recorded.
6. THE Recipes_Tab SHALL read the found state only from the gathered items already recorded by the kitchen and the Laboratory, and SHALL NOT keep a separate found list.
7. IF an ingredient has been found in either the kitchen or the Laboratory, THEN THE Recipes_Tab SHALL treat it as found in the shared recipe, so that a single find is enough for full colour and one tick.
8. IF the recorded gathered items cannot be read, THEN THE Recipes_Tab SHALL show every ingredient as not found (greyscale, faded, no tick) and SHALL NOT show an error screen or close.

### Requirement 11: Drawing rules for code-drawn objects

**User Story:** As the author, I want code-drawn objects to look solid, so that they do not look flat on a large screen.

#### Acceptance Criteria

1. THE Game repository SHALL contain the file `.kiro/steering/drawing.md` that states the Drawing_Rules, written in English only, with each of criteria 2 to 8 stated as its own separately identifiable rule.
2. THE Drawing_Rules SHALL state one light source for the whole Game, positioned at the top-left and warm in tone, with the lit side of every Code_Drawn_Object lighter than its base colour and the opposite side darker than its base colour.
3. THE Drawing_Rules SHALL state that a body uses a gradient with at least 2 colour stops across its form, linear for flat sides and radial for round bodies, and never a single flat colour.
4. THE Drawing_Rules SHALL state that every Code_Drawn_Object has 1 specular highlight on the lit side, with higher opacity for glass and metal and lower opacity for wood and cloth.
5. THE Drawing_Rules SHALL state that every Code_Drawn_Object has a thin rim, darker than the base colour, on the shadow side, and that glass also has a thin rim, lighter than the base colour, on the lit side.
6. THE Drawing_Rules SHALL state that every Code_Drawn_Object standing on a surface has a soft dark contact shadow ellipse beneath it and a darkened strip where it touches the surface.
7. THE Drawing_Rules SHALL state that a liquid is lighter at its top surface than in its body, has a thin bright meniscus line at the top surface, and that glow effects use additive soft radial gradients that fade to fully transparent at the edge instead of hard-edged circles.
8. THE Drawing_Rules SHALL state that each Code_Drawn_Object is viewed at its largest displayed size on a wide screen of at least 1280 px width and checked against criteria 2 to 7 before its task is marked done.
9. WHEN a Code_Drawn_Object is added by this feature, THE Game SHALL render it so that each of the rules in criteria 2 to 7 that applies to that object is visibly satisfied when viewed at its largest displayed size on a screen of at least 1280 px width.
10. IF `.kiro/steering/drawing.md` is missing or omits any of the rules in criteria 2 to 8, THEN THE Game repository SHALL be treated as not meeting this requirement and the task that adds Code_Drawn_Objects SHALL NOT be marked done.

### Requirement 12: Texts, data and language

**User Story:** As the author, I want all texts in data files exactly as I wrote them, so that the story stays mine and translatable.

#### Acceptance Criteria

1. THE Game SHALL store every player-facing text of this feature in data or config files, with each text matching the source text of this document character for character, including punctuation and capitalisation. The only permitted difference is the removal of line breaks inside a paragraph.
2. THE Game SHALL write all texts of this feature in English only, with 0 Cyrillic characters in code, comments, assets, asset names, data files and commit messages.
3. WHEN a player-facing text of this feature is about to be shown, THE Game SHALL pass the full text, as whole sentences, to the existing on-the-fly translator.
4. IF the translator is unreachable or returns an error, THEN THE Game SHALL show the English source text without an error dialog, and SHALL keep no translated text in files or saved caches.
5. IF a player-facing text is missing from this document, THEN THE Game SHALL show the placeholder `TODO: text from author` in its place, AND the task notes SHALL list each missing text.
6. THE Game SHALL keep the positions (anchor x and y as fractions from 0 to 1 of the backdrop image) and sizes (fraction of the backdrop's displayed height) of all Magician_Items in the Lab_Items_Config, with 0 position or size values hard-coded in widget code.
7. THE Game SHALL key the quest chain of Vodyanoy by the guest id `vodyanoy` in data files, so that a later guest can be added by adding data entries and pictures only, with 0 changes to widget or game-logic code.
8. IF a picture is missing, THEN THE Game SHALL draw a coloured placeholder showing the item's label at the item's configured anchor and size, AND the task notes SHALL list each missing picture.

### Requirement 13: Debug jumps

**User Story:** As the author, I want debug jumps to the new states, so that I can test each part quickly.

#### Acceptance Criteria

1. WHEN the author activates any Debug_Jump that existed before this feature, THE Game SHALL open the same target state with the same preconditions as before this feature, with no change in behavior.
2. WHEN the author activates the Debug_Jump `Lab: gathering`, THE Game SHALL open the Lab in its gathering state within 2 seconds, without requiring any earlier state to have been played in the current session.
3. WHEN the author activates the Debug_Jump `Crossroads: brew (both parts in the satchel)`, THE Game SHALL open the Crossroads in its brew state within 2 seconds, with both required parts already in the satchel and without requiring any earlier state to have been played in the current session.
4. WHEN the author activates the Debug_Jump `Vodyanoy: give`, THE Game SHALL open the Vodyanoy give state within 2 seconds, with all items needed to give already in the satchel and without requiring any earlier state to have been played in the current session.
5. WHEN the author activates the Debug_Jump `Final book`, THE Game SHALL open the Final book state within 2 seconds, without requiring any earlier state to have been played in the current session.
6. IF a Debug_Jump cannot open its target state, THEN THE Game SHALL remain on the current screen, keep the current progress unchanged, and show an indication that the jump failed.
7. WHEN the author activates a Debug_Jump, THE Game SHALL list each Debug_Jump under the exact name given in this requirement, and SHALL NOT change the saved progress stored in shared_preferences beyond what the target state itself sets during normal play.

### Requirement 14: Verification and documentation

**User Story:** As the author, I want tests and a build log, so that the finale stays correct and the decisions are recorded.

#### Acceptance Criteria

1. THE test suite SHALL contain a property test (`propTest`) that runs at least 100 random tap sequences (length 0 to 50 taps, on any item or empty space, repeats allowed) in the laboratory gathering and asserts that: each wrong item is paid exactly once (a repeated tap on the same wrong item changes the score by 0), the found set never shrinks, and the step is marked complete exactly when all three Right_Items are in the found set (and not before).
2. THE test suite SHALL contain a property test that runs at least 100 random drag sequences (0 to 30 drags, any Ring, any order, angles 0° to 360°) on the Telescope_View and asserts that the view is solved if and only if both Rings are within ±8° of the top (the ±8° boundary included), regardless of drag order.
3. THE test suite SHALL contain a property test that runs at least 100 random sequences of green-zone and red-zone time steps for the warmth step and asserts that: the step is done if and only if the green zone was occupied for 3.0 seconds of continuous time (leaving the green zone resets the continuous time to 0), and time spent in the red zone never changes the score.
4. THE test suite SHALL contain a property test that runs at least 100 random orderings of Herbal_Base addition, stir events and Magician_Part addition and asserts that the Brew accepts the Magician_Part if and only if the Herbal_Base has been added and 3 or more stirs have been counted; otherwise the Magician_Part is rejected and the Brew state is unchanged.
5. THE test suite SHALL contain a property test that runs at least 100 random event sequences (0 to 100 events, including all point-deducting events) and asserts that the score is never below 0 after any event in the sequence.
6. THE test suite SHALL contain unit or widget tests that each assert at least one expected value for: the Points_Float reason text, the Progress_Chip counts, the Completion_Banner, the Gold_Seal, completion of `magician_essence` awarding 20 points, completion of `guest_vodyanoy` awarding 30 points, the oil-first rule, the Recipe_Card text, the grey-to-colour state change, the Print_Page content (recipe, journal and score all present), and the Laboratory return line and Crossroads return line.
7. WHEN the work is finished, THE project SHALL pass `flutter analyze` with 0 errors and pass the full test suite with 0 failing tests in a single run.
8. IF any test in the full test suite fails or `flutter analyze` reports an error, THEN THE project SHALL be treated as not finished, and the failing test or error SHALL be fixed and both checks rerun before the task is marked done.
9. THE file `devpost/build-log.md` SHALL contain an entry in English, with no Russian text, that records each decision made in this feature.
10. THE project SHALL add no package beyond those allowed by the tech rules (`google_fonts` 6.1.0, `shared_preferences`, `audioplayers`, `http`), and `pubspec.yaml` SHALL show no new dependency entries compared with its state before this feature.

### Requirement 15: Picture slots for code-drawn objects

**User Story:** As the author, I want every code-drawn object to have an optional picture slot, so that I can add generated pictures later without code changes.

#### Acceptance Criteria

1. THE Slot_Config SHALL define one Picture_Slot for each Code_Drawn_Object of this feature: the cauldron, the Starlight_Vial, the Flaxseed_Oil_Spoon, the Elixir glass, the Telescope_View, the Warmth_Gauge and the Gold_Seal.
2. THE Slot_Config SHALL store for each Picture_Slot an id and an optional picture path, for example `assets/images/finale/vial.webp`, `assets/images/finale/spoon.webp`, `assets/images/finale/elixir_glass.webp` and `assets/images/finale/telescope_view.webp`; the cauldron keeps `assets/images/crossroads/cauldron.webp`.
3. WHEN the picture file of a Picture_Slot exists, THE Game SHALL show that picture instead of the code drawing, at the same size and position as the code drawing, scaled uniformly without stretching.
4. IF the picture file of a Picture_Slot is missing or fails to load, THEN THE Game SHALL draw the code drawing, without an error message and without a placeholder.
5. THE Game SHALL decide between picture and code drawing in one shared widget, so that adding a picture needs no code change.
6. THE Game SHALL keep the interaction of the object (taps, drags, glow, fill level, needle) unchanged whether the picture or the code drawing is shown.
7. WHERE a Picture_Slot picture is shown, THE Game SHALL keep animated parts (liquid level, beam, glow, needle) drawn in code over or under the picture so the object stays alive.
8. WHERE a slot has no path in the Slot_Config, THE Game SHALL always draw the code drawing.
9. THE design document SHALL list all Picture_Slots with id, path, size and position.
10. THE picture files of Picture_Slots SHALL follow the size limits of the tech rules (at most 150 KB per sprite), and the Game SHALL need no `pubspec.yaml` change beyond listing the folder `assets/images/finale/`.

## Part F: Telescope hint, idle texts, straight exit (19 November; by Claude, verified by Kiro)

### Requirement 15: Telescope hint
1. WHILE the Telescope_View is open and not revealing, one line (`telescope_hint` in `finale_lab.json`) SHALL show over the lens; an empty text SHALL show no line.
2. A finger icon SHALL slide on the first ring that is not at the top, towards the notch (the direction the drag turns it); it SHALL slide 4 times, then rest, and SHALL be gone after the first touch of a ring.
### Requirement 16: Idle texts
1. AFTER a quiet time the Wizard SHALL say `idle_table`, `idle_telescope` or `idle_done` for the current step; none SHALL stay `TODO: text from author`.
### Requirement 17: The straight exit
1. WHEN the Starlight_Vial is full, the door in the top bar SHALL leave the laboratory at once, without the question; before that it SHALL still ask.
2. THE door in the picture SHALL do the same as the door in the top bar.

## Part G: The crossroads finale becomes a game (25 November; by Claude, by hand; tests by Kiro)
Written from the author's playthrough videos. All texts are in `assets/data/finale_brew.json` and are the author's.

### Requirement 18: Arrival with both halves
1. WHEN both halves are carried and the brew starts, a keeper (the Dragon or the Keeper, by chance) SHALL greet (`arrive_greet`) and the apprentice's open palms SHALL rise holding everything gathered.
2. THEN the apprentice SHALL ask for help (`arrive_ask`), the Keeper SHALL take the herbs and the starlight (`arrive_take`; they glow), the Dragon SHALL send the stones and the yarn ball into the satchel (`arrive_later`), Vodyanoy SHALL beg (`arrive_vodyanoy`) and the palms SHALL go down.
3. THE starlight line `back_with_essence` SHALL NOT be said when both halves are in.
4. THE goal line SHALL start with `Task: ` (`task_title`); the old ticks line ("Bring ☐ herbs and ☐ starlight") SHALL NOT come back while the keepers talk.
5. ONE bubble per speaker: a new line from the same speaker closes the old bubble. Two voices never overlap.
6. THE idle repeat SHALL say the goal line of the current step and SHALL be silent when no step waits (no `TODO: text from author`).

### Requirement 19: Water first
1. Vodyanoy SHALL give his spring-water bottle (`water_give`); it stands by the cauldron; the player drags it over the cauldron, a ring shows, and the player turns it along the ring until a drop falls in. THEN the Dragon speaks.

### Requirement 20: The Dragon's warmth is a rhythm
1. THE Dragon SHALL show a pattern of dots and dashes (data: `rhythm.patterns`, default `...`, `---`, `...---...`); the player repeats it on the Dragon: a press shorter than `long_ms` is a spark (dot), a longer one a flame (dash).
2. A wrong beat SHALL show "Pfft" (`rhythm_wrong`), cost 1 point and show the same round again; it SHALL NOT lose finished rounds.
3. THE last round SHALL be named by the Dragon (`rhythm_sos`); after it the water is warm (+10 once).
4. THE old needle, red zone, burst, hold time and "too hot" SHALL be gone (`WarmthGauge` is deleted).

### Requirement 21: The bench by the cauldron
1. Baba Yaga's pot and the Wizard's pouch SHALL stand on a bench by the cauldron instead of the card strip; the hand points at the cauldron.
2. THE pot SHALL be poured like the bottle (drag, ring, turn); the six herbs fall in one by one (`BrewGame.dropBase`).
3. AFTER three stirs the pouch SHALL be tapped open; the lemon, the honey and the starlight SHALL be dragged into the cauldron; a crystal SHALL be refused (`pouch_crystal`, −1) and go back. With all three in, the elixir is ready.

### Requirement 22: Pour and pepper
1. THREE glasses (Vodyanoy, the Leshy, the Dragon): hold to pour, let go at the golden line; above the band the glass spills (−1) and is emptied; below it the player pours on.
2. THE Dragon's line SHALL jump (sine around the line).
3. THEN three shakes of pepper; a fourth is a sneeze (−1) and the count starts again. `PourGame` SHALL be pure Dart (no UI, no clock).

### Requirement 23: Points
1. POINTS SHALL be given for the water (5), the herbs (5), each rhythm round (5; the last round is the warm water, 10), each pouch item (3), each glass (5) and the pepper (5); each mistake takes 1 away. Every award counts once.

### Requirement 24: The farewell
1. WHEN the finished book closes (it opened and leafed through by itself, three pages) the keepers SHALL say `farewell_1` to `farewell_4`.
2. DURING `farewell_4` the Dragon and the Leshy SHALL stand up and wave (`kPartyFrames`).
3. THEN a string snaps (`string_snap.mp3`), a golden sun flash (0.45 s) covers the screen and, under it, the empty crossroads shows (`kWakeFrames.first`); the flash fades in 1 s.
4. THE palms SHALL hold the yarn ball, the clear crystal and the moonstone; the apprentice says `farewell_go`; a drop falls and the Academy opens.
5. `DawnOverlay`, `PlayAgainButton` and the `Play again` button SHALL be gone.

### Requirement 25: Other changes of the day
1. THE Wizard SHALL cough after both blasts (`wizard_cough.mp3`); a few lab lines are removed from `finale_lab.json`.
2. THE title screen SHALL keep a debug jump straight to the brew (fire icon) with the tooltip `Crossroads: both halves in, the arrival and the brew`.

### Requirement 26: Tests of Part G
1. `WarmthGame` SHALL be tested without UI (pattern, dot or dash by `long_ms`, wrong beat, rounds, one payment, random presses against a plain model).
2. `PourGame` SHALL be tested without UI (fill at the line, short, spill, jumping line, three glasses, three shakes, sneeze).
3. THE screen tests SHALL cover the arrival order and one voice at a time, the water bottle, the rhythm through the screen, the bench (pot, ring, stirs, pouch, crystal refused, points), the `Task: ` goal lines and the idle repeat.
## Part H: Vodyanoy's goodbye, a real sunrise, translation retry (26 November)
### Requirement 27: Vodyanoy says goodbye and leaves in a small drop
1. AFTER `thanks` the guest card SHALL slide down and fade (0.4 s) first; Vodyanoy SHALL stay.
2. HE SHALL then say goodbye where he stands. WHEN `kVodyanoyByeFrames` is not empty it SHALL play once and hold its last frame (`kVodyanoyByeFps`). WHILE it is empty the warm frame SHALL cross-fade (0.3 s) into `vodyanoy_happy_back.webp`, which moves a little up and back and shrinks to 85 % over 1.2 s.
3. A SMALL drop SHALL fall at his feet (the drop and rings of `DropRipples`, no darkness, rings up to about 1.2 times his figure width) with `drop_ripple.mp3` (only when the sound is on). WHILE the rings grow he SHALL fade out completely (0.6 s).
4. THEN the window closes and the Dragon says the dawn line, as before. Total about 3 to 4 s with the fallback. A tap SHALL NOT skip it; a pause stops it (tickers).
5. EVERY size and position SHALL be a fraction of the screen or of his figure.
### Requirement 28: The sunrise instead of the yellow flash
1. THE order of the farewell SHALL stay: `farewell_4` with the keepers waving, `string_snap.mp3`, the light, the empty crossroads under it, the light fades, the palms.
2. THE light SHALL be a sun disc (white-gold core, soft halo) rising from just under the moon (`Alignment(0, -0.55)` mapped with the cover transform of the backdrop), growing a little.
3. THIN soft rays SHALL turn slowly around it, fading in after the disc.
4. THE sky SHALL warm from the sun outward (gold near it, pink-peach far out); the lower part gets only a light warm tint.
5. AT the peak a bloom SHALL be bright enough to hide the swap to the empty crossroads; then everything fades, the disc last. 1.5 s up, 0.7 s hold, 1 s down. Code only, sizes relative to the screen height.
### Requirement 29: Translation retry
1. A FAILED translation SHALL be retried after 2 s, 5 s and 10 s; a success bumps `revision`, so the waiting text swaps by itself. The cache stays in memory only.
## Part I: The glasses go to their owners (26 November, evening)
### Requirement 30: After the pepper each glass flies to its owner
1. WHEN the Dragon's `pepper_ok` line is over, the three glasses SHALL leave ONE BY ONE: the Dragon's first, then the Leshy's, then the Water Spirit's. A glass SHALL NOT start before the one before it is gone.
2. EACH flight SHALL take 1.4 s on a soft arc with `easeInOut`, then the glass SHALL shrink a little more and dissolve (0.4 s). It is clearly slower than the book's jump to the top. A tap SHALL NOT skip it; a pause stops it (controllers).
3. THE Dragon's glass (`goblet_dragon_full.webp`) SHALL fly to his face rectangle (`faces.dragon`, the anchor of his bubbles); the Leshy's (`goblet_leshy_full.webp`) to `faces.keeper`; the Water Spirit's (`goblet_vodyanoy_full.webp`) to where the shivering Vodyanoy stands (`guest_wait`), and then his window opens as before.
4. ON arrival the Dragon gets a short puff of warm smoke rings and a few embers rising from his snout (1.4 s). The Leshy gets a few small green leaves and tiny blossoms that swirl up around him and fall away (1.4 s). THERE SHALL BE no glow, halo or pulse: in this game a pulsing glow means "tap me".
5. WITH the effect the Dragon says `glass_dragon` and the Leshy `glass_leshy` (in `finale_brew.json`, words of the author's task). The third glass waits until both lines are over.
6. EVERY size and position SHALL be a fraction of the screen, of the glass or of the face rectangle.
### Requirement 31: The same glass in Vodyanoy's window
1. THE glass of elixir in the give step SHALL be `assets/images/finale/brew/goblet_vodyanoy_full.webp` (the one the player filled), with the aspect of the goblet pictures. While the picture is missing the old drawing in the `elixir_glass` slot stands in.
2. THE spoon, the "oil first" rule, the tilt to him and the points SHALL stay as they were.
### Requirement 32: His goodbye on the crossroads
1. AFTER `thanks` the card SHALL slide away (0.4 s); then the window and the card close and he SHALL fly back to his waiting place (`closeAndWait`, 1 s), staying on the warm frame. He is not part of the background pictures, so he can be hidden there.
2. THERE the goodbye frames SHALL play once (79 frames at 8 fps), their last frame held.
3. THEN he SHALL walk away into the picture for 1.5 s (`easeInOut`): his feet go to the far end of the road (the `mist` item) and his size to 0.22 of the waiting size.
4. THEN the small drop falls where he vanished (as in part H) and he fades out in its rings; then the Dragon says the dawn line.
### Requirement 33: Nothing pulses that cannot be tapped (2 December)
1. WHEN the Keeper takes the herbs and the starlight on arrival, they SHALL NOT pulse in the palms (a pulse means "tap me" in this game). They SHALL fly to the stump (`_heldTarget`, `BrewRects.cauldron.center`). The stones and the yarn ball SHALL still fly into the book.
### Requirement 34: The save repairs itself (2 December)
1. BEFORE every finale step the crossroads SHALL check the satchel against the last finished finale phase (`repairFinaleSatchel`): both halves while brewing, the elixir and the spoon before the give, the elixir only after the oil. Anything missing SHALL be put back (`ArtifactsState.restoreItem`); a satchel that agrees SHALL be left alone.
2. WITH the finale phase saved (the dawn line was said), THE finished book and the farewell SHALL open again, so the scene never waits for nothing.
### Requirement 35: Bubbles keep off the play (2 December)
1. DURING the Dragon's rhythm, the pour and the pepper, speech bubbles SHALL keep off the play areas (`BrewLayer.patternArea`, `PourLayer.playArea`); they join the crossroads' `_avoidRects` and go up to the sky.
