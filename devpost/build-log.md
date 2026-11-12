# Hex & Herb — Build Log

How the game changed while we built it, and why. The commit history has the
matching code.

The rule that never changes: **every magic potion hides a real recipe.**

## 2 November — name, cover, icon, story

| What we decided | What we noticed | Why it matters |
|---|---|---|
| Name **Hex & Herb**, subtitle **The Spellbound Kitchen** | We dropped names with "Kiro" or "Wicked" in them (other people's brands) and "Witching Hour" (used by many games). "Hex & Herb" was free: no game, app, shop or GitHub repository with that name | A short name that is only ours: magic (Hex) and herbs (Herb) |
| Subtitle "Spellbound" instead of "Witching" | "Witching" speaks only of a witch, but our second mentor is a Wizard | The subtitle covers both kitchens |
| Cover 3:2: the **Wizard under the violet "Hex"**, **Baba Yaga under the green "Herb"** | In the first version they stood on the wrong sides | Each mentor stands under their own kind of magic |
| App icon: one cauldron with green potion, a wooden spoon, a pumpkin and potions, no frame, no letters | The first icon had its own metal frame with white corners and a big letter "R" on the cauldron | Stores round the corners themselves, Android cuts icons to a circle, and a letter would suggest a different name. We checked the icon in a circle and at 48 px |
| Story draft: two paths (Baba Yaga / Wizard), one chapter each, a real recipe at the end | The full story had many mini-games — too much for the time we have | MVP: one chapter per path and one shared brewing mechanic |
| Companions react to the player **by game rules** | Kiro is a tool for building the app, not a part of the running game | We describe Kiro honestly: specs, steering docs and hooks |
| Recipes **without medical promises**, essential oils only diluted, allergy note | Herbal recipes are real things people will try | The magic stays in the game; the recipes stay safe |
| Devpost draft created, GitHub repository started | — | The project has a home |

## 3 November — Kiro arrives, the first screens

| What we decided | What we noticed | Why it matters |
|---|---|---|
| Kiro IDE **1.1.70** on our laptop | The newest Kiro needs macOS 13; our laptop runs macOS 12 | We build with the hardware we have |
| Started `.kiro/` with **steering docs** (product, structure, tech) | Kiro writes better code when the rules are written down first | Our rules (real recipes, no medical promises, English in the game) live inside the project |
| Intro: cover → dark forest, footsteps, fireflies, an owl → the crossroads | Characters were animated in Canva, then cut into frames | The game opens like a story, not like a menu |
| Three paths at the crossroads, a "wrong way" path with laughter | A dead end is more fun when it laughs at you | Mistakes are part of the game |

## 4 November — the whole story, before the code

| What we decided | What we noticed | Why it matters |
|---|---|---|
| We wrote the **full script first** (12 scenes, all lines in English) | The first screens were built before we knew the whole game, and we had to redo parts | Kiro's work goes into building, not into guessing. While we wait for the hackathon credits, we prepare everything Kiro needs |
| The player is a **first-year apprentice of Hex & Herb Academy** who must create their own recipe book | "An empty family book" did not explain why the book is different for every player | Everyone gets their own book; the motivation is clear in one sentence |
| Story order: Academy → dark forest with glowing footprints → empty crossroads → a spell → the veil "wipes away" like a misty mirror → Dragon and Forest Keeper play cards → Baba Yaga flies by and drops her tablecloth on their game → the book appears | The card players needed a reason to stop and notice you | The first joke ("My winning hand! Under a tablecloth!") happens before any rules |
| Main loop: a guest arrives at the crossroads → **the player decides** where to take them: Baba Yaga (forest folk) or the Wizard (Halloween spirits) → search the cupboards against a timer while a skeleton or a bat steals things → brew → the guest changes from "before" to "after" → a recipe card | Guests do not say where to go; the player must read the trouble | The choice is the game. A wrong door costs points and a grumpy line |
| MVP guests: **Vodyanoy + Kikimora** (Baba Yaga), **Mummy + Ghost** (Wizard). 12 more guests are drawn for later | 16 guests do not fit into the hackathon time | Two guests per path are enough for the choice to matter |
| The Dragon is the crossroads guard, not a guest; the right-hand guard is the **Forest Keeper** | The guard and a guest were both called "Leshy" | One name, one character |
| Vodyanoy's elixir is **Nataliia's real morning drink**: blended, not boiled, rested 10–15 minutes, strained; a spoon of flaxseed oil first | The first draft boiled the herbs and used "carrier oil", which is a cosmetic oil | A real recipe must be exactly what a real person makes |
| Aloe is prepared the real way: side edges cut 5–7 mm deep, top and bottom skin removed, only the clear gel used. This becomes a cutting mini-step | Leaf skin makes the drink bitter | A real kitchen skill turns into a game move |
| Mistakes get their own **funny recipe cards** (forgot the oil, aloe with skin, sand in the oil) | A failed brew should teach, not just punish | The printed book shows what went right and what went wrong |
| Measurements in **grams and millilitres**; every card says "A home recipe, not a medicine…" | The draft used ounces and words like "heals" | Safe and clear for players anywhere |
| Canva videos: AI text on scrolls and pages is fake letters (and once Chinese characters), so we **cut videos before the text appears** and cleaned one scroll by hand | Fake text would look broken next to our real text | Our own words go on the scroll, typed by the game |
| Book-opening clips were reused from our earlier app, cut **before** any Russian text appears | The game is in English only | One language on screen |

## 5 November — the Academy, the book and the translator

| What we decided | What we noticed | Why it matters |
|---|---|---|
| The game now opens in the **Hex & Herb Academy of Magic**: a scroll unrolls (frames cut from my Canva video) and my text types onto it | The player needs to know *why* they go into the forest before the darkness starts | One page explains the whole quest: your own book, Hallowe'en night, the veil closes at dawn |
| The player is **"young master" / apprentice**, not "student" | Anyone can play — also people who are not young | Nobody feels the game is "not for me" |
| **Dawn is the timer** of the whole game | Timers in the cupboard search needed a reason | The story explains the clock |
| **No voice-over.** Each character will have its own short "talk sound" made in code; text appears in speech bubbles that never vanish by themselves and never overlap | Text is translated on the fly; a recorded voice would stay English, and eyes read faster than any voice | Written into steering (`dialogue.md`) so Kiro follows it in every scene |
| A **globe** on every screen: 10 languages, translated online, kept only in memory | I can only test the game properly when I can read it in my own language | The brand "Hex & Herb" is protected from translation (Polish turned it into "Klątw i Ziół") |
| Text is stored **paragraph by paragraph, without line breaks** | Line breaks made the translator cut sentences (Polish "does the veil" → the question word "czy") | Found by testing real translations before writing code |
| **The book is the player's helper**: it flies out of the scroll to the corner, opens with sparkles; two ribbons — *Tonight* (the journey) and *Recipes*. At dawn the ink of the night fades and only the recipes stay | The player must know from the first minute where their notes live | The book is drawn **in code** (spread going off the screen edge, spine, cover, page thickness) so anything can be written into it later |
| **Music made in code**: a 34-second haunted-library track (wind, creaks, a door, page rustle, a ghostly "oo", an old detuned piano) that plays once and fades out | Bells sounded like Christmas; low bass is lost on phone speakers | Re-mastered for small speakers: no sub-bass, no harsh top |
| **Glowing footprints** walk away into the dark, synced with 8 footsteps that get quieter, an owl on cue | The old footsteps were coming *closer* | Sound and picture tell the same story |
| Kiro features added: **4 agent hooks** (author text guard, analyze on save, asset budget, no secrets / no Russian), a bugfix spec, **property-based tests** (22 tests in total) | The rules list hooks and PBT as Kiro skills | Rules now check themselves while we work |
| One rule for Kiro: **never write or change player-facing text** — copy it word for word or write `TODO: text from author` | Kiro once put its own sample sentences into the scroll | Steering `product.md` |
| **Manual fixes** (by my AI assistant, not by Kiro): Play button made smaller; top controls without a background bar and Continue centred; the Academy no longer fades out the next screen's footsteps; the scroll text no longer flashes in a fallback font before the backdrop (found from a phone video of the screen) | Small visual fixes were faster by hand than a new Kiro spec | Listed here so judges see exactly what Kiro built and what was tuned by hand |


## 6 November — the crossroads becomes a game

| What we decided | What we noticed | Why it matters |
|---|---|---|
| The intro is now a story with a real mini-game: footprints → a ghost guide flies into the distance → a drop and ripples reveal the quiet crossroads → the player arrives ("Phew… I made it…") → the player's hands rise with a candle, "Tap the candle" lights it → the Crossroads Spell game → the veil folds like an accordion → the Dragon and the Forest Keeper at their card game → speech bubbles → the player's hands offer the book → Baba Yaga flies by → her tablecloth falls → the path choice | The crossroads used to be a picture to look at | The player does something before the story moves on |
| **The Crossroads Spell game**: 5 spell lines plus 2 random decoys from 4 funny ones, on frosted-glass plaques. The candle is the timer (60 s). Each correct line wakes the crossroads one second further (skeletons climb out, the moon turns red); a wrong line rolls it back. A scroll button, and the player's own hint after two mistakes. Spell lines stay English with a small translation underneath | The first version was unwinnable: only 35 s, and the reminder covered the plaques. The author found it in her own playthrough | Fixed after her playthrough. A game that cannot be won is not a game |
| **The book has three ribbons**: *Tonight* (a journal with points: +10 forest, +10 crossroads, +30/20/10 for the spell by attempt), *Artifacts* (containers like the satchel; later baskets of ingredients and big artifacts like a broom), *Recipes* (only the finished recipes) | Notes, tools and recipes were getting mixed up | The recipes stay the real prize; nothing else clutters that page |
| **The Academy storeroom**: the player packs the satchel. Needed: book, spell scroll, candle. Decoys: raw chicken for a barbecue, frying pan, slippers, teddy bear, umbrella, apple. A wrong item makes a skeleton giggle; the satchel shows a check or a cross | Packing gives the later items a reason to be in the player's hands | A small, funny choice before the forest |
| **Speech bubbles are frosted glass**, next to the speaker, with a coloured rim per character. The player (first-person view, no body on screen) speaks from the bottom with a small book emblem. Each line stays at least 5 s | Bubbles needed one clear look for every scene | The rule lives in steering (`dialogue.md`), updated by the author today, so Kiro follows it everywhere |
| **The candle flame was offset from the wick twice.** Fix: the picture and the flame are laid out as one widget, and the flame is placed by the wick's fraction of the image. A widget test checks it across screen sizes | A fix for one screen size broke another | The flame stays on the wick on a phone and on a laptop |
| **Kiro features used today**: four new specs (`crossroads-intro-and-spell`, `satchel-and-candle`, `book-journal-artifacts`, `storeroom-bubbles-polish`); the "Analyze on save" hook ran on every save; property-based tests for the spell game, the satchel, the journal and the score | — | 63 tests in total |
| **Art and sound made outside Kiro (disclosed)**: the crossroads waking up (Canva); the hands with the book and the hands with the candle (Gemini + Canva, background removed by the author by hand); items (Gemini/Canva); Baba Yaga flying and the laughter (Gemini video; six laugh variations made in code from one AI laugh track); all other sounds made in code (Python) | The author's AI assistant cut frames, removed green backgrounds and made the sounds | Judges can see what Kiro built and what came from other tools |
| **One manual code fix** by the author's AI assistant, not by Kiro: the owl's eyes made three times bigger | A small visual fix was faster by hand than a new spec | Listed so the split between Kiro and hand work stays honest |

## 9 November — the recipe goes into the book, the path choice gets clips

| What we decided | What we noticed | Why it matters |
|---|---|---|
| **Voice sounds are made in code.** Each speaker has a start sound that plays once, and some speakers also have a quiet loop while their bubble is on screen. The apprentice uses the human sounds "hm", "oh" and "sigh" | No voice-over, so every character needs its own sound | Sounds stay original and the speaker is clear without a recorded voice |
| **Vodyanoy was made in 3D from the author's video**: 40 frames, background removed | — | The first guest has his own look |
| **The guest card, the candle and the pumpkins are drawn in code** in front of the guest | — | They are part of the scene, not baked into a picture |
| **The recipe is written into the book** | — | The real recipe is the prize, and it lives in the player's own book |
| **The path choice uses the author's Canva clips** | — | The choice of path plays as a short film made by the author |
| **The signposts are drawn in code** so that they translate | — | The signs follow the language the player picked |

## 10 November — the road to Baba Yaga

| What we decided | What we noticed | Why it matters |
|---|---|---|
| **The road to Baba Yaga**: fog and darkness are drawn in code | — | The forest stays light for an old laptop |
| **Glowing hand prints** mark the way | — | The player sees where to go |
| **Three creatures on ropes**: the player pulls one with a drag gesture, and a candle is the timer | — | The choice has a clock |
| **The right creature is random** | — | Every playthrough is different |
| **The hut walks and turns.** It is made from the author's images, animated in Canva, with frames matched in brightness | Frames with different brightness flickered | The steps look smooth |
| **Sounds are made in code**: wind, creaks, squeaks, chicken-leg steps and thunder | — | Sounds stay original |
| **A wrong turn leads back to the crossroads** | — | Mistakes are part of the game |
| **A wrong turn can also lead onto the Wizard's road** | — | The two paths connect |

## 11 November — the author plays it, we fix what she sees

| What we decided | What we noticed | Why it matters |
|---|---|---|
| **The spell is a choice of four similar lines**; a wrong line costs a point and the hut only shakes | One spell bubble was too easy | The player has to know the words |
| **The hut waits for its frames only up to a limit** | The hut never turned: it waited forever for 50 frames | The scene can't get stuck |
| **Short lightning flashes and a dark swirl** instead of a white screen | The screen went pure white for about 2 s | No flash that hurts the eyes |
| **The darkness is short and alive**: glowing eyes, fireflies, swaying trees | 10 s of plain black looked like a hole | The dark stays scary, not empty |
| **A whispered hint and a one-time hand gesture** before the ropes | The author didn't know what to do with the creatures | The player understands the game at once |
| **The ropes screen is rebalanced**: creatures in the middle, hint and candle at the bottom | Everything sat at the top, the candle looked like a fourth creature | The screen reads at a glance |
| **The kitchen fills the screen height** and the player drags to look around; Halloween version of the room | On a narrow window only the middle was visible | The whole kitchen is seen |
| **Full restart after data changes** | After a hot restart the browser kept the old settings file and the road closed at once | We test what the player will really get |
| **The road to the Wizard** (new spec `wizard-road`): the Wizard greets the apprentice from his tower, four spell cards ("a friend has come to stay"), a flash and a mist hide him, footprints turn left into a code-drawn star sky with **three gates** | The direct path to the Wizard was a "coming soon" screen | Both mentors now have their own road with their own kind of magic: the hut answers to words, the tower to starlight |
| **Hold a gate until 100%** (the percent counts up in steps of 10) instead of tapping or dragging | Pulling ropes belongs to Baba Yaga's road; the Wizard's road needed its own gesture | A new gesture for a new place, and the counter tells the player how long to hold |
| **The Wizard's laboratory**: a wide painted room, the Wizard steps out of a mist on the rug; candles, cauldron, moonbeam, ghosts, bats and jack-o'-lanterns are alive in code | One still picture felt empty | The room breathes without new pictures from the generator |
| **A wrong gate goes to Baba Yaga at most once per trip**, otherwise back to the crossroads | In the first test the player landed at Baba Yaga's twice in a row | Surprise once, not a loop |
| **Baba Yaga's hit is cartoon, not magic**: 37 frames of her swinging a wooden spoon (animated in Canva, cut out by us), a comic "BAM!" burst and a wooden "bonk-boing" sound | A still figure that only leaned forward was not funny; the first sound was a crackle like an electric short | Each mentor has a different temper: the Wizard throws lightning, Baba Yaga throws a spoon |
| **A hint after two wrong ropes in a row**: the right creature glows softly (stronger after four) | The author pulled seven wrong creatures in a row and never reached the hut | Luck stays in the game, but nobody gets stuck |
| **Real pictures instead of code-drawn bits**: a jack-o'-lantern with a flickering candle (Canva clip, 70 frames), purple bats that hang upside down and fly with open wings, the Wizard with his whole head | Code-drawn pumpkins looked like orange balls, a bat flew upside down with folded wings, the first cut-out of the Wizard lost the top of his head in the generator's mist | Small things decide whether a scene looks alive |
| **No white sheet between scenes**: the chosen gate's own colour spreads and the lab appears through it | The screen went black, grey, then flat white before the lab | Same rule as for the lightning: nothing should blind the player |
| **Small fixes by hand, big features by Kiro**: we changed numbers in the scene files (thicker fog), prepared pictures and sounds, and moved a speech bubble ourselves; new screens and mechanics went to Kiro as specs | Waiting half an hour for Kiro to rerun everything for one number slowed the day | Kiro builds the game; we tune it |
| **Next: the book becomes the game's diary** — score always on screen, every event written into the book with its points, ingredients turn from grey to colour, the spell scroll can be peeked at for −5 points | The player could not see how the game remembers what they did | Games show progress; ours should too |

## 12 November — Baba Yaga's kitchen (spec `yaga-kitchen`)

| What we decided | What we noticed | Why it matters |
|---|---|---|
| **The hut becomes the first cooking scene.** Three herbs hang from the ceiling, two sleep in jars, the aloe lies on the table; then chop and choose a vessel. The rules live in one UI-free class (`KitchenGame`) | The hut screen was only a picture with one line | Rules can be tested without a screen; the screen only draws what the rules say |
| **The hanging bundles are parts of the picture itself.** The 12 rectangles are in `assets/data/yaga_kitchen.json` in picture pixels; a tap is mapped back through the same cover transform the picture uses. A right bundle is a clip of the picture that lifts, swings and flies to the book, and a dark gap stays on the string | Some bundles are only 28 px wide on a phone, and the picture glides while the player looks | Taps stay glued to the picture on a phone, a laptop and while it moves; no new pictures were needed |
| **Where hit areas overlap, the smaller one wins** | Neighbouring bundles overlap by a few pixels | The player gets the bundle they pointed at |
| **A wrong item costs one point, once.** The same wrong bundle, jar or vessel can be tapped again for free | A game that takes a point on every tap would punish a curious player | Never frustrating; also a clean rule to test |
| **Every event is one journal entry** (`JournalState.record`, the one place that writes events). The base completes the existing `yaga_base` task; gathered ingredients tick the recipe | The journal could only add points | The book can show the whole story later; negative entries show in red |
| **The cupboard is drawn in code**: eight jars (cork or cloth lids, tints, dust, a cobweb), shuffled at every visit. All vessels live in one file, `kitchen_vessels.dart`, so the Magician can reuse them; the flaxseed oil bottle and the maple syrup jar are drawn there already | The ingredient photos already have a transparent background, so a glass jar over the photo is enough | One file for every code-drawn vessel keeps the style the same in both kitchens |
| **Marjoram has no picture, so it is drawn in code**, and the ingredient picture widget got an optional violet-blue glow for the Magician's world (off by default) | The photo set has thyme and rosemary, but no marjoram | The same widget works for every ingredient |
| **Chopping: swipe or tap five times.** Pieces get smaller and more numerous, bits hop, the aloe turns into cubes; the chop sound is made in code (`tool/make_chop.py`) | A swipe on the board must not pan the room | The board takes its own gestures, the room keeps the rest |
| **The wrong vessels make borscht.** Steam (the cauldron's steam code, now shared), a bowl of borscht, the herbs come back. The carved box closes, glows green through its cracks, opens and a vial flies to the book | — | A mistake is funny and costs little |
| **The hut is alive**: a spider on a thread, a skeleton that peeks from behind the stove or the door, one that hobbles across the floor, and a skeleton that points at every mistake. All of it ignores taps | — | The room is never still while the player thinks |
| **Texts the author has not written yet show `TODO: text from author`** (the lines for eight wrong bundles and six wrong jars) | Only the wormwood line was given | We do not invent the author's texts; the gaps are visible instead of hidden |
| **Pictures were checked by rendering the screen in a test** (cupboard, board, borscht, glowing box) | The aloe leaf was too big for the table, and a board with no size crashed a `FittedBox` | Problems found before the author plays |
| **The Wizard's road changes order (spec `wizard-road`).** Now: veil → footprints → star space with three gates → the castle opens → the Wizard asks and four spell cards → the door blinks → the lab. The castle is hidden under a slowly turning violet-blue starry veil (drawn in code, fully opaque in the middle) until the right gate | Playing it, the old order felt like a glitch: the player already stood at the door and had said the magic words, and then was suddenly thrown into space. On the road to Baba Yaga the hut is seen only after the trial, so the Wizard's road now works the same way | The reward comes after the trial, in both roads. The order is a list in code (`kWizardStageOrder`) and a test pins it |
| **The door is the hut door.** After the right words a pop of light, the Wizard hides in a puff of mist, and the castle door blinks; only a tap on it opens the lab. The glow is shared code (`blinking_door.dart`), used by both roads | The Wizard is a part of the backdrop picture, so he cannot really leave the balcony | The puff of mist covers him for now; a second backdrop without the Wizard would make it cleaner. The footprints now follow the road toward the castle (picture fractions, not screen fractions) |
| **The Wizard's bubble at the balcony stops at his face**, the same `faceW` / `faceH` fix that was made by hand in the lab. The new line says "Read the spell" instead of "Say the magic words" | The tail ran across his face | One more debug icon jumps straight to the open castle and the spell cards |
| **Real fog on the road to Baba Yaga.** Four layers of soft billows (light and shaded, overlapping, rolling at different speeds) over a dark body, drawn with radial gradients, no blur. The cap of 0.9 is gone: the fog starts at 1.0. The fog does not just fade: the billows part to the sides and a clearing opens near the road, so the far hut shows bit by bit and is still only a ghost after the three steps | Even at the maximum numbers the old fog looked like "lost focus": the same strength was spread over the whole picture as one flat haze, and fading it as a whole made the hut visible after the very first step | A thick fog needs shape (billows) and a way to open (parting), not only a number. We looked at the fog painted over the real picture at each step, and changed the billows twice: the first ones looked like rings |
| **Soft green steam over the cauldron.** Semi-transparent wisps that rise, sway, widen and fade, with a green tint near the pot; the kitchen's steam is not touched | A stack of white circles looks like a column of balls | Same number of particles as before, only the shapes changed |

| **By hand: the Wizard really leaves the balcony.** I erased the Wizard from the tower picture in Canva (Magic Eraser) → `wizard_road_bg_empty.webp`; it matches the old picture pixel for pixel except the balcony. Under the puff of mist the empty tower fades in (`tower.backdropEmpty`, optional in the config), and it is preloaded while the player holds the gates | Kiro pointed out that a second backdrop would be cleaner | A picture edit was faster by hand than any code; one line added to the tower test |
| **By hand (lab): the painted moonbeam stays alone.** The code drew a second, pale wedge right over the stained glass ("a V"); the wedge is removed, its sparkles moved into the painted beam. The Wizard's bubble in the lab now stops at the edge of his face (`faceW` / `faceH`) | Seen while playing | Small fixes by hand, big work by Kiro |

## 12 November, evening — the author plays again (specs `wizard-road`, `yaga-kitchen`)
| What we decided | What we noticed | Why it matters |
|---|---|---|
| **The three gates are fixed.** Moon always leads to Baba Yaga (the hut still happens once per trip, then the crossroads), Comet to the crossroads, Star to the Wizard. The table is in `wizard_road.json` (`gates`), and the random draw is gone | In the video the author missed three times in a row and never reached the Wizard: the right gate was drawn by luck and nothing said which one it was | A choice the player can think about, like the ropes on the road to Baba Yaga. One line above the gates, and after two misses on the trip the Star gate is outlined softly; the miss count belongs to the trip, not to one visit |
| **Baba Yaga stands in the hut and leads.** One short line per step (ceiling herbs, jars, aloe, chopping, vessels), in order and only forward; the figure changes between pointing and holding herbs; after 12 s of waiting she says the step in other words | The single order bubble hung at the screen edge and the author tapped around at random; she never reached the vessels, so she did not find the carved box | A guide who says one thing at a time is easier than one long order |
| **What can be picked shows itself.** Bundles sway on their strings; jars, pots and sacks have a soft warm rim that dims once tried; the place of the current step glows; a list of the six ingredients goes from grey to colour | Nothing in the picture said which part was a thing to touch | Sway and rim light mean "try me" without any text |
| **Ginger and turmeric hide in two random places** out of nine (the cupboard and eight more jars around the room); the bucket holds rubbish. A tapped jar comes closer, then flies to the satchel or shakes and goes back | The cupboard was the only jar place | Looking around is part of the game; the other jars are decoys with the author's lines |
| **Six more hanging bundles are drawn in code** (mint, dill, St John's wort, nettle, wild garlic, hop cones) | The beam had free parts | The room feels fuller, and there are more wrong things to try |
| **A way out.** The hut door (and a small door button in the laboratory) asks "Back to the crossroads?"; progress stays. After the base is made the door glows and the Dragon or the Leshy says one line at the crossroads | The author left through the debug arrow, which a player will not have | Nobody should be stuck in a room |
| **The score is always in the top bar.** "+N / -N" still pops up, then flies to a small glowing counter that ticks to the new total; it reads only from `JournalState` | The total was never visible | First part of the book-diary; the rest comes next |
| **By rendering the screen in a test** we found that the glow under the swaying bundles made every clip look like a dark rectangle: the glow was painted under the clips. It now lies over them, and the clips have soft edges | The first picture showed boxes around the bundles | Checking the real picture, not just the numbers, found it in minutes; jar spots were moved the same way until each stood on a surface |

| **By hand: no shelf glow on step 2; labels "Exit" and "Score".** Ginger and turmeric can stand anywhere, so a glowing shelf could point at an empty cupboard; each pickable jar keeps its own rim glow. Kiro left the exit tooltip and the score label out so as not to invent text; the author approved "Exit" and "Score" for screen readers | Answers to Kiro's open questions | Small by hand; tests updated |
| **By hand: an exit button in the hut.** In the test play the author could not find a way out of Baba Yaga's hut: the door in the picture is a tap target, but nothing says so. The hut now has the same door button in the TopBar as the Wizard's lab, with a test | Seen in the test play | The same exit everywhere |
| **Baba Yaga in true size, jars on real surfaces.** Her height is now 0.74 of the PICTURE height (the door is about 600 of 719 px), her feet stand at picture y 696, and her place follows `PictureMap` (only her x is kept inside the screen). She picks the edge where fewer places are mostly hidden. Every jar gets a soft contact shadow, and the six code-drawn bundles hang from a `beam` line in `yaga_kitchen.json` | The author saw a tiny Baba Yaga (0.46 of the screen height, so she changed with the screen, not with the room) and jars hanging in the air | **Real cause of the jars:** the picture-to-screen transform was already shared and exact (a test now pins it). The drawn jar, pot and sack had empty space under their painted bottom (3 to 5 percent of their height), there was no contact shadow, and a few spots were 5 to 15 picture pixels off their surface (mantel, basket, lower shelf). The painted bottom is now the foot of the box, spots were moved after looking at rendered screenshots at 390x844, 820x1180 and 1280x800. Two bundles hung in the middle of the wall (y 200); they now hang from the beam. Also found: Yaga's side was chosen before the jars were known, so she stood in front of the mantel and the hearth |
| **By hand: no roulette on the ropes either.** The rope game drew the right creature at random every round and sent a wrong pull 50/50 to the crossroads or the Wizard's road; in the test play the author pulled every rope and twice ended up at the Wizard's. Now each creature always leads to its own place: the spider to Baba Yaga's hut (a web hangs in her corner), the bat onto the Wizard's road (bats live in his lab), the ghost back to the crossroads. Two property tests now pin the fixed routes instead of the old "uniform" draws | The author's rule from 11 November: one rope, one road, like the gates | A choice the player can learn, not a guess |
