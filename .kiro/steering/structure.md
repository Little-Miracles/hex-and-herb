---
inclusion: always
---

# Project structure

```
hex-and-herb/
├── .kiro/                 Kiro specs, steering, hooks (must stay public)
├── devpost/               scope, build log, images for the Devpost page
├── lib/
│   ├── main.dart          app start, routes
│   ├── theme.dart         colors, fonts, shared styles
│   ├── screens/           one file per screen (intro_screen.dart, ...)
│   ├── widgets/           reusable pieces (frame_animation.dart, ...)
│   ├── game/              game logic without UI (brewing, timer, stars)
│   └── data/              loading recipes/dialogue from assets/data
├── assets/
│   ├── images/
│   │   ├── intro/         crossroads intro frames
│   │   ├── yaga/          Baba Yaga's hut, her characters and guests
│   │   ├── wizard/        the Wizard's workshop, his characters and guests
│   │   ├── shared/        ingredients, ghosts, pumpkins, UI pieces
│   │   └── certificates/  recipe certificate backgrounds
│   ├── audio/             sounds and music (original)
│   └── data/              recipes.json, dialogue.json, scenes/<scene>.json
├── web/                   index.html, icons, manifest
├── test/                  unit tests for game logic
├── LICENSE                Apache 2.0 (code only)
└── README.md
```

## Naming
- Files and folders: `snake_case`, English.
- Animation frames: `<name>_<number>.webp`, e.g. `ghost_glow_01.webp`.
- Every new asset folder must be listed in `pubspec.yaml`.

## Art ownership
All images, characters and story are © Nataliia Kuzmenko, not Apache.
Do not generate, replace or redraw the author's art. If an image is missing,
use a simple placeholder (colored shape with a label) and list it in the
task notes so the author can supply the real picture.
