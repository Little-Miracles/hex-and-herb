---
inclusion: always
---

# Tech rules

## Stack
- **Flutter web**, single code base. The game runs in the browser from a
  link (GitHub Pages), judges install nothing.
- **Flutter 3.13.9 / Dart 3.1** — the version installed on this Mac
  (macOS 12, Intel). Do **not** run `flutter upgrade`, do not change the SDK
  constraint `>=3.1.5 <4.0.0`, do not use language features newer than
  Dart 3.1.
- Packages: keep it minimal. Allowed now: `google_fonts` (pinned 6.1.0),
  `shared_preferences`, `audioplayers` only if needed for sound,
  `http` (approved 5 Nov 2026 — for the on-the-fly translator only). **Ask before
  adding any other package**, and only versions that work with Dart 3.1.
- Build: `flutter build web --release --base-href /hex-and-herb/`.
- Check: `flutter analyze` must show no errors before a task is done.

## Performance (old laptop, 2014 Intel)
- Animations = swapping prepared frames, fades, simple transforms. No video
  backgrounds, no heavy shaders, no particle systems with hundreds of items.
- Images compressed: backgrounds ≤ 400 KB, sprites/frames ≤ 150 KB
  (WebP or JPEG for backgrounds, PNG/WebP with transparency for characters).
- Preload the images of the next scene; show a simple loading state.
- Target: smooth in Chrome on a 1280×800 laptop screen; also usable on a
  phone in portrait (layout scales, no cut-off buttons).

## Safety rules (never break)
- **No API keys, tokens or secrets in the app code or assets.** If AI or any
  paid service is ever needed, it goes through a server proxy (Cloudflare
  Worker) — ask first.
- **No built-in translation files.** The source text is English. A globe
  button lets the player pick a language; every text is translated **on the
  fly** over the internet, kept **in memory only** while the app is open
  (no files, no saved caches). No internet → the game stays in English.
  The endpoint needs no key (no secrets in the app).
- **No Russian text anywhere in the app**, in code comments, asset names or
  commit messages. Everything in English.
- No tracking, no ads, no accounts, no collecting personal data. Progress is
  saved only locally (`shared_preferences`).
- No real brands, no copyrighted music or images. Sounds and music are
  original (made in code or generated and disclosed in the README).

## Code style
- Small widgets, one screen per file, clear English names.
- Game texts (dialogue, recipes) in data files (`assets/data/*.json`), not
  hard-coded inside widgets — easy to edit without touching code.
- Colors and fonts in one theme file (see structure.md).
- Comments short and only where the "why" is not obvious.

## Git
- Commit after each finished task with a short English message.
- **Never push.** The author reviews and pushes herself.
- Keep the repo small: no `build/` folder, no raw/unused images, no huge
  audio files (compress to OGG/MP3, ≤ 300 KB each).
