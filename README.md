# Hex & Herb: The Spellbound Kitchen

![Hex & Herb cover](devpost/images/cover.jpg)

A cozy Halloween brewing game for **Kiroween 2026** (Costume Contest).

**In 30 seconds.** You are an apprentice of a magic Academy. At a Halloween
crossroads you choose Baba Yaga's forest hut or the Wizard's star tower,
search the room for the right ingredients (decoys cost stars), brew an
elixir for a shivering Water Spirit, and take home a **real, simple recipe**
you can make in your kitchen. It is for adults who like cozy games, herbs and
a little Halloween magic, never horror. The spooky game is the costume; the
recipe card at the end is the real value.

## Play
- In the browser, nothing to install: **https://hexherb.craftaxi.com**
  (the release web build below, hosted as static files).
- English by default; the globe button translates every text on the fly
  (kept in memory only, no translation files, no key).
- Progress is saved only on your device. No accounts, no tracking, no ads.

## Run locally
Flutter 3.13.9 (Dart 3.1), Chrome.

```sh
flutter pub get
flutter run -d chrome          # debug
flutter test                   # all tests
flutter analyze                # must be clean
flutter build web --release --base-href /   # the build at hexherb.craftaxi.com
```

## How Kiro built it
All code was written during the hackathon (from 30 October 2026) with Kiro.
Every new screen, mechanic and system went in as a **spec** (requirements →
design → tasks, all ticked), with tests; the author's rules live in
**steering** files; four **hooks** guard the rules while we work.

**Specs** (`.kiro/specs/`, one per feature):
- `game-start` — the title screen, the crossroads intro sequence and the first path choice, light enough for an old laptop.
- `academy-and-translator` — the Academy screen and the on-the-fly translator on every screen (plus a bugfix spec for five Academy defects).
- `crossroads-intro-and-spell` — the dark crossroads and the candle spell mini-game.
- `satchel-and-candle` — the satchel, gathering things in the Academy, lighting the candle at the crossroads.
- `book-journal-artifacts` — the book: Tonight (journal and points), Artifacts, Recipes.
- `rules-and-first-guest` — the rules scene, the first guest, voice sounds for every speaker.
- `guest-card-and-voices` — Vodyanoy in frames, his guest card, the Dragon's answer, his waiting place, voice sounds.
- `recipe-and-path-choice` — the Morning Elixir written into the book, then the free choice of road with the author's clips.
- `yaga-road` — Baba Yaga's road: fog, ropes, the hut spell cards.
- `yaga-kitchen` — the hut: herb hunt, decoys, mortar, Baba Yaga as a guide.
- `wizard-road` — the Wizard's road: fixed star gates, the tower, the spell cards.
- `wizard-lab-play` — the lab as a search game, the telescope with a timer, trap jars.
- `play-clear` — every room says its goal, shows the next thing, hints when idle and says when it is done.
- `storeroom-bubbles-polish` — the Academy storeroom and speech bubbles after a full playthrough.
- `playthrough-polish` — the author's 14–15 Nov playthrough, fixed by hand and recorded.
- `pause-save-revisits` — pause, Continue, short revisits of finished scenes.
- `crossroads-revisit` — the road keepers turn the player away from a road already done.
- `finale-vodyanoy` — the first guest's story to its end: the lab tasks, the brew at the crossroads, the recipe card.
- `academy-return` — the Academy after the quest: the book onto its shelf, cards bought with stars.
- `the-end` — keepsakes (print, save), the treasures plate, the last scene with the typed manuscript.
- `points-balance` — one action, one number; stars carried to the next journey; the best run (278).
- `exit-door` — leave from any scene, with or without the progress.
- `demo-end` — one run is the story; after it the title offers My treasures and Replay the demo with the Academy shop closed, and the treasure vault is kept.

**Checkpoints and a self-repairing save.** If the power goes out in the middle of a scene, the game comes back to the last finished step: Play and Continue mark the game open, the exit door and the last scene take the mark off, and an interrupted run is offered "Continue from the last finished step?" at the next start. Before the crossroads goes on, the satchel is checked against the saved step and anything missing is put back, so a save never waits for nothing. Play with a saved run asks before it erases anything.

**The demo ending.** One run is the story. After the last scene the title no longer offers Play: it offers "My treasures" and "Replay the demo" (the Academy shop is closed in a replay, so no card can be printed twice).
**Hooks** (`.kiro/hooks/, report-only; scripts in `tool/hooks/`):
- `author-text-guard` — on saving `assets/data/*.json`: valid JSON, no Cyrillic, no player-facing text changed against the last commit (the texts are the author's, word for word).
- `analyze-on-save` — on saving a Dart file in `lib/`: `flutter analyze`.
- `asset-budget-check` — on adding or changing an image: backgrounds ≤ 400 KB, sprites and frames ≤ 150 KB, WebP/PNG/JPEG (the game must run on a 2014 laptop).
- `no-secrets-no-russian` — on demand: no API keys or tokens and no Cyrillic in `lib/`, `assets/`, `web/`, `.kiro/` (language names in the picker allowed). On 27 Nov we found that macOS `grep` has no `-P`, so the Cyrillic check had silently found nothing; it now uses `perl` and really scans.

**Steering** (`.kiro/steering/`): `product.md` (the game, the recipe rules, the author's texts are never rewritten), `tech.md` (stack, performance, safety rules), `structure.md` (folders, naming, art ownership), `scene-layout.md` (square backdrops, anchors, four layouts, rubber panels), `dialogue.md` (bubbles, voice blips, one speaker at a time), `drawing.md` (one light source, gradients, highlight, rim, shadow for code-drawn objects), `no-secrets-no-russian.md` (the manual scan).

**Tests**: 169 test files; **63 of them are property-based** (171 properties), written with a tiny helper (`test/helpers/prop_test.dart`: each property runs many seeded iterations and names the seed that fails; no extra package). They guard the rules that are easy to break by accident: points (every pair symmetric, every touch counts, the score equals the journal, stars carried once), the translator (English is identity, sentences stay whole, a failure falls back to English), bubbles (never overlap, never cover a face, stay on screen, stay 5 s), sound (one voice at a time, sound off means silence, an effect never cuts a voice), the road and lab rules (one right creature, fixed gates, a right item pays once), scene mapping on every screen shape, and the data files (round trips, no `TODO` left, the author's texts kept).

**Who did what**
- **Kiro**: the specs, the systems (rules in `lib/game/`, data loading, screens), the tests and the reviews.
- **Claude** (an AI assistant, by hand): small fixes after each playthrough, the sounds (synthesised in code), preparing the pictures and frames, and planning the Kiro tasks. Every hand fix is in `devpost/build-log.md`.
- **The author**: the story, the characters, the game design and art direction, the texts, the pictures (Gemini and ChatGPT from her descriptions) and their animation in Canva, and every playthrough.

The code follows one split everywhere: rules without a screen in `lib/game/`
(plain Dart, tested without a screen), numbers, positions and the author's
texts in `assets/data/*.json`, and screens that only draw what the rules say.

More: [the build log](devpost/build-log.md), [how we used Kiro](devpost/kiro_usage.md), [the scope](devpost/scope.md).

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

## License

- **Code:** Apache 2.0 — see [LICENSE](LICENSE).
- **Art, characters and story** (pictures in `devpost/images/` and any
  images, characters and texts of the game): © 2026 Nataliia Kuzmenko,
  all rights reserved. They are not covered by the Apache license.
