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

## Pre-existing work

The idea was born when I decided to take part in Kiroween. Before the
hackathon officially opened (30 October 2026), I made concept art for this
specific project: five states of the herb hut and the characters
(25–27 October 2026), generated in Gemini from my own descriptions. The
cover and the app icon were made on 2 November 2026, also in Gemini from my
descriptions. No code of this game existed before the hackathon.

One idea is reused from my own earlier app (Ember & Bloom): the on-the-fly
translator (English text → online translation → kept in memory only, no
translation files). Kiro rebuilt it for this game from a spec
(`.kiro/specs/academy-and-translator`), with new tests.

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

Properties checked:

- **English is identity** — for any string, language `en` returns it unchanged
  and makes no HTTP request.
- **Brand is never translated** — any text containing `Hex & Herb` still
  contains `Hex & Herb` verbatim after translation.
- **Paragraph breaks preserved** — for 1–8 paragraphs joined with blank lines,
  the result has the same number of paragraphs in the same order.
- **All-caps round trip** — an all-caps label comes back equal to its own
  upper-case form.
- **Response parsing** — both `["x"]` and `[["x","en"]]` parse to `x`; a
  malformed body falls back to English and caches nothing.
- **Never throws** — for any input and any simulated failure (error, timeout,
  bad status), `translate()` completes with a string.
- **Academy flag is monotonic** — for any sequence of open/close/continue
  actions, the completed flag is false until Continue and true ever after, and
  never goes back to false.
- **Typewriter completes fully** — for any text and any speed in 10–60 cps,
  after completion (natural or `completeNow`) the shown text equals the full
  target.

## License

- **Code:** Apache 2.0 — see [LICENSE](LICENSE).
- **Art, characters and story** (pictures in `devpost/images/` and any
  images, characters and texts of the game): © 2026 Nataliia Kuzmenko,
  all rights reserved. They are not covered by the Apache license.
