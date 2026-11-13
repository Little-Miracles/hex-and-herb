# Hex & Herb: The Spellbound Kitchen

![Hex & Herb cover](devpost/images/cover.jpg)

A cozy Halloween brewing game: choose Baba Yaga's forest hut or the Wizard's
star workshop, gather herbs, brew potions — and take home a real recipe you
can make yourself.

Built for **Kiroween 2026** on Devpost. Work in progress.

- Scope (draft): [devpost/scope.md](devpost/scope.md)
- Build log: [devpost/build-log.md](devpost/build-log.md)

## How it is built

The app is built with **Kiro**, from specs to code: the scope becomes Kiro
requirements and design specs, the author's design rules live in steering
docs, and hooks run the checks. All code is written during the hackathon
(from 30 October 2026).

**Why not Kiro alone.** The game is big and full of small details: dozens
of scenes, hundreds of animation frames, sounds, texts in many languages and
a lot of fine-tuning after every playthrough. The hackathon gave us a fixed
budget of Kiro credits, and a Kiro spec run for one changed number would
spend credits and half an hour of waiting on something that takes a minute
by hand. So we split the work:

- **Kiro** builds the game: every new screen, mechanic and system goes in as
  a spec (requirements → design → tasks) with tests, and Kiro updates the
  specs when we change our minds.
- **By hand** (the author with an AI assistant): tuning numbers in the scene
  files, preparing pictures and sounds (cut-outs, frames, sizes), moving a
  bubble, removing a stray glow. Every such fix is listed in
  `devpost/build-log.md`.
- **Other tools** for what Kiro is not made for: pictures, animation and
  sounds (see below).

This keeps the credits for the work that needs Kiro, and lets us use Kiro
the way a real team would: as the builder, not as a remote control for
every small change.

**What the code looks like.** Every scene follows the same split:

- **Rules without a screen** live in `lib/game/` (for example
  `yaga_kitchen.dart`: what is gathered, what a mistake costs, chopping, the
  vessels). They are plain Dart, so they are tested without a screen.
- **Numbers, positions and the author's texts** live in `assets/data/*.json`
  (for example `yaga_kitchen.json`: the 18 hanging bundles as rectangles in
  picture pixels, the points, the timings). A text the author has not written
  yet reads `TODO: text from author`; we never invent it.
- **Screens and widgets** (`lib/screens/`, `lib/widgets/`) only draw what the
  rules say. Taps on a picture are mapped back through the same transform the
  picture is drawn with (`lib/game/hut_hit.dart`), so they stay correct on a
  phone, on a laptop and while the picture glides.
- **Vessels, jars, the board and bottles are drawn in code**
  (`lib/widgets/kitchen_vessels.dart`), so both kitchens share one set and no
  picture is needed. Every event of the game is one journal entry
  (`JournalState.record`).

## Pre-existing work

The idea was born when I decided to take part in Kiroween. Before the
hackathon officially opened (30 October 2026), I made concept art for this
specific project: five states of the herb hut and the characters,
including the ghosts, bats and skeleton sheets (25–28 October 2026),
generated in Gemini from my own descriptions. The cover and the app icon were made on 2 November 2026, also in Gemini
from my descriptions. No code of this game existed before the hackathon.

### Where this game comes from

We are also making a cooking game, **Ember & Bloom**. Its first part, a
kitchen with everyday recipes, is almost finished. For the second part there
was only an empty place in the plan: no story, no characters, no pictures,
no code. We did not know what it would be. We even agreed that if nothing
came, we would close that part and send only the kitchen to the stores.

It was like looking at a landscape and thinking "I should paint this", and
never picking up the brush.

Then we read the Kiroween brief and knew at once: this is it. **Hex & Herb
was made from scratch during the hackathon**: a new game with a new story,
new characters and new code, built with Kiro.

A few ready-made components come from our earlier apps, and we list them
here:

- **Ingredient pictures** (`assets/images/ingredients/`): made for Ember &
  Bloom in autumn 2026, used unchanged (converted to WebP).
- **The bowl of borscht** (`borscht_bowl.webp`): cut out of a soup photo made
  for our nutrition app Smart Body Life.
- **The on-the-fly translator idea** (English text → online translation →
  kept in memory only, no translation files): from Ember & Bloom. Kiro
  rebuilt it for this game from a spec
  (`.kiro/specs/academy-and-translator`), with new tests.
- **Drawing kitchen vessels in code**: an idea from Ember & Bloom. The jars,
  pots, bottles and the board in this game are new code.

After the hackathon we will keep Hex & Herb, polish it and add more
characters. One day it may become that missing second part. It will stay
Halloween, even though we had first imagined something quite different. And
what we learn working with Kiro, we may bring back to the kitchen too.

Thank you, Kiroween. Without this brief, this game would not exist.

## Other tools

- **Art and animation:** Gemini and ChatGPT (images from my descriptions),
  Canva (animating the pictures). Videos are cut into WebP frames with
  ffmpeg — the game plays frames, not video.
- **Sounds and music:** made in code with Python (`tool/make_*.py`), no
  samples and no third-party music.
- **Fonts:** Pirata One and Cormorant Garamond (Google Fonts, OFL).
- **AI assistant (Claude):** helped me plan the story, write the Kiro task
  texts, prepare assets, test the game in Chrome, and made a few small
  manual code fixes. Every manual fix is listed in `devpost/build-log.md`.

## Kiro agent hooks

Four Kiro agent hooks live in `.kiro/hooks/` and show up in the Agent Hooks
panel. They are report-only guards: they describe problems in the chat but
never change files or texts. The command hooks call small shell scripts in
`tool/hooks/`.

- **Author text guard** — runs when a file in `assets/data/` (`*.json`) is
  saved. Checks that the JSON is valid, that it contains no Cyrillic
  characters, and that no player-facing text changed versus the last git
  commit. We use it because the game texts are the author's and must not be
  edited, shortened or paraphrased by mistake.
- **Analyze on save** — runs when a Dart file in `lib/` is saved. Runs
  `flutter analyze` and reports any errors or warnings. We use it so analysis
  stays clean as the code grows, without remembering to run it by hand.
- **Asset budget check** — runs when an image under `assets/images/` is added
  or changed. Checks the size limits from `tech.md` (backgrounds ≤ 400 KB,
  sprites/frames ≤ 150 KB) and the WebP/PNG/JPEG format. We use it to keep
  the game light on an old laptop and the repo small.
- **No secrets, no Russian** — an on-demand scan of `lib/`, `assets/`, `web/`
  and `.kiro/` for API keys/tokens and for Cyrillic text (the language-picker
  names in `lib/data/languages.dart` and runtime translations are allowed).
  We use it to enforce two hard safety rules: no secrets in the app, and no
  Russian text anywhere. It is also available as the `/no-secrets-no-russian`
  slash command.

## Property-based testing

Alongside the example-based unit tests, some behaviour is checked with
property-based tests: a small helper (`test/helpers/prop_test.dart`,
`propTest(name, body, {iterations = 100, seed = 42})`) runs each check many
times with a fresh seeded `Random`, and reports the failing iteration and the
seed that reproduces it. It uses only `dart:math` and `flutter_test` — no
extra packages.

Property-based test files (one line each; each runs 100 seeded iterations):

**Translator and text**

- `test/services/translation_service_prop_test.dart` — English is identity with no network call; the brand name survives; paragraphs keep their order; an all-caps label stays all-caps; bad responses fall back to English.
- `test/widgets/typewriter_prop_test.dart` — a typewriter text always ends equal to its full target, at any speed.
- `test/data/dialogue_fallback_prop_test.dart` — a label never shows a raw key.

**Data files**

- `test/data/academy_prefs_prop_test.dart` — the Academy-completed flag is monotonic.
- `test/data/recipe_data_prop_test.dart` — recipe page lines come only from the data.
- `test/data/scene_paths_prop_test.dart` — frame patterns expand to the numbered files.
- `test/data/yaga_road_config_prop_test.dart` — the Yaga road config round-trips, names a broken field, and keeps the author's texts.
- `test/data/wizard_road_config_prop_test.dart` — the same for the Wizard road config, including non-JSON content.

**Journal, recipe and items**

- `test/game/journal_state_prop_test.dart` — the score never goes down; each entry is added once; the spell gives 30 / 20 / 10.
- `test/game/journal_tasks_prop_test.dart` — the two recipe tasks are added once and announced once.
- `test/game/recipe_store_prop_test.dart` — ticks survive a restart and a replay, change only their id, and bad saved data gives an empty store.
- `test/game/artifacts_state_prop_test.dart` — nothing is collected twice or lost; Continue never appears too early.
- `test/game/storeroom_state_prop_test.dart` — the satchel check, Continue and the item guard behave for any sequence of moves.

**Speech, sound and layout**

- `test/game/bubble_layout_prop_test.dart` — bubbles stay 5 s or more, never overlap, never cover a face and stay on screen.
- `test/game/pull_bubble_place_prop_test.dart` — a "pull me" bubble sits beside its creature, off the rope.
- `test/game/voice_service_prop_test.dart` — at most one voice plays; sound off means silence; a loop never outlives its bubble.
- `test/game/road_sfx_prop_test.dart` — sounds on the Yaga road obey the sound toggle.
- `test/game/cover_mapping_prop_test.dart` — a picture drawn to cover the screen keeps one scale, covers it, and maps points back and forth.
- `test/game/ambient_rules_prop_test.dart` — ambient winks come every 6–10 s and run only when no clip or book is open.
- `test/game/star_layout_prop_test.dart` — the star layout always fits the screen.

**Crossroads and signs**

- `test/game/path_choice_prop_test.dart` — exactly one path, one clip and one route; taps are ignored until the story unlocks the choice.
- `test/game/path_choice_shortcut_prop_test.dart` — the Baba Yaga shortcut starts exactly one route and the other signs stay quiet.
- `test/game/path_choice_wizard_shortcut_prop_test.dart` — the same for the Wizard's shortcut.

**Baba Yaga's road**

- `test/game/road_plans_prop_test.dart` — walking steps, fog, hand prints and lightning plans stay inside their limits.
- `test/game/rope_body_prop_test.dart` — rope bodies stay on their rope and climb smoothly; three different lengths.
- `test/game/rope_hint_prop_test.dart` — the hint appears only after enough wrong pulls and marks the right rope.
- `test/game/rope_round_prop_test.dart` — one right creature per round; points never negative; the glade opens at most once.
- `test/game/spell_game_prop_test.dart` — spell progress, decoys, the seven shown lines and the candle penalty.
- `test/game/spell_choice_prop_test.dart` — random card taps: one turn only after the right card, exact loss.
- `test/game/kick_plan_prop_test.dart` — Baba Yaga's kick timeline, pop scale, burst rays and jolt.
- `test/game/yaga_trip_prop_test.dart` — on one trip the Moon gate reaches Baba Yaga's hut at most once, and every wrong gate is counted for the whole trip.

**The Wizard's road and lab**

- `test/game/round_logic_prop_test.dart` — the gates are fixed (Star opens the castle, Moon goes to Baba Yaga at most once per trip, Comet to the crossroads, every wrong hold costs exactly 1, for any order of holds), and hold progress follows time.
- `test/game/tower_spell_choice_prop_test.dart` — the tower spell choice rules.
- `test/widgets/wizard_road_tower_test.dart` — the order of the Wizard's road (veil, footprints, star space, castle and spell cards, door, lab) is pinned; the veil covers every point of the castle on every screen shape; the door can be tapped only after the right words.
- `test/widgets/yaga_road_walk_fixes_test.dart` — for any number of steps the fog strength never goes up; at the start the fog fully covers the far part of the road.
- `test/game/lab_plans_prop_test.dart` — bat flights and pumpkin hops never overlap; hop pose and ping-pong frames stay in range.
- `test/game/wizard_return_plan_prop_test.dart` — the helper and the line belong to the exit.
- `test/widgets/spell_prompt_prop_test.dart` — first-tap and busy guards let exactly one action through.

**Baba Yaga's kitchen**
- `test/game/kitchen_guide_prop_test.dart` — the guide's steps only move forward and in order for any taps; the glow of each step; ginger and turmeric land on two different places every visit; each bundle sways 2–4 s a swing; no `TODO: text from author` is left in any JSON.
- `test/widgets/score_counter_test.dart` — the top-bar counter equals the journal score after any events, on every game screen.

- `test/game/yaga_kitchen_prop_test.dart` — for any order of taps a wrong item is paid once and the gathered set only grows; save and restore give the same kitchen; the smaller overlapping hit area wins; the picture map round-trips on any screen.
- `test/game/journal_record_test.dart` — for any events the score never goes below zero and equals the sum of the entries; life pauses and skeleton peeks stay in their limits.
**Game start (the first spec)**
- `test/data/dialogue_service_test.dart` — a stored text is always returned; a missing key gives the fallback and never the key; broken or missing `dialogue.json` leaves the game in English.
- `test/game/audio_state_test.dart` — toggling twice leaves the sound setting unchanged; the setting survives a restart; sound is on by default.
- `test/game/audio_service_test.dart` — nothing plays before Play is tapped or while sound is off (20 iterations); a playback error is caught and does not crash.
- `test/screens/intro_screen_test.dart` — Skip is present and tappable in every step the intro reaches and leads to the crossroads; the party animation lasts at least 3500 ms.
- `test/widgets/sound_toggle_test.dart` — the sound toggle is present on every screen with the top bar: title, intro, Academy, crossroads, Yaga road, Yaga hut, Wizard road and lab.

## License

- **Code:** Apache 2.0 — see [LICENSE](LICENSE).
- **Art, characters and story** (pictures in `devpost/images/` and any
  images, characters and texts of the game): © 2026 Nataliia Kuzmenko,
  all rights reserved. They are not covered by the Apache license.
