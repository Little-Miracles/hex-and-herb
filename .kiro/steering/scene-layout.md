---
inclusion: always
---

# Scene layout rules (every game screen)

Every scene must look right on a laptop, a tablet and a phone — no black
bars, nothing stretched. A scene works like a theatre stage.

## 1. Backdrop
- One **square** backdrop per scene (1:1, as large as available, ~2048 px),
  scaled with `BoxFit.cover` to fill the **whole screen**. Never letterboxed,
  never stretched; the outer forest/sky is simply cropped.
- The **heart of the scene** (road fork, stumps, card table) is inside the
  **central safe square ≈ 40% × 40%** of the image. It stays visible on every
  screen shape from phone portrait (~9:19.5) to phone landscape (~19.5:9).
- Everything outside the safe square is "extra" scenery (forest, sky, grass):
  more of it shows on wide screens, less on narrow ones.
- **No characters baked into the backdrop** — they are separate layers.

## 2. Layouts and anchors
- **Four layouts**, chosen by screen aspect ratio (width / height):
  - `phonePortrait`   — ratio < 0.65
  - `tabletPortrait`  — 0.65 … < 1.0
  - `landscape`       — 1.0 … < 1.9 (tablet landscape, laptop)
  - `phoneLandscape`  — ≥ 1.9
- Anchors are invisible points where things stand ("Baba Yaga sits on this
  stump"). Positions are **fractions of the backdrop image** (x, y in 0..1),
  converted to screen coordinates with the same cover transform as the
  backdrop, so anchors stay glued to their spot on the picture.
- **Each layout has its own anchors and sizes** — characters can stand in
  different places on a phone and on a laptop.

## 3. Characters and props
- Stand on their anchor: the anchor is the **bottom-center** (feet) unless
  the scene file says otherwise.
- **Never stretched.** Only scaled uniformly, keeping proportions.
- Size = a fraction of the backdrop's displayed height (e.g. 0.35).

## 4. Floating things (ghosts, bats, stars)
- Attached to an anchor, drift gently around it (small offsets, slow
  sine motion). Same uniform scaling.

## 5. UI (buttons)
- Sound, globe, Skip, Back, Play live in the **screen corners / edges**,
  not on the stage. Fixed comfortable size (min 44×44 px), respect safe
  areas. They do not scale with the scene.
- The globe, sound and book controls share **one thin top bar** across the top
  of the screen (globe + sound at the left, the book button at the right end of
  the top bar; on the Academy screen the Continue button sits just left of the
  book button). Nothing of the game UI sits at the bottom of the screen.

## 5a. Panels, pages, cards, dialogs (rubber)
- Everything inside a panel that opens over the scene (book pages, task
  cards, tables, dialogs) is **rubber**: picture sizes, font sizes, paddings
  and gaps are **fractions of the panel width** (the panel itself is a
  fraction of the screen, with a max width). No fixed pixel sizes for
  pictures or text.
- Rows and grids of pictures **reflow**: use `Wrap` / a column count from the
  width, so a phone shows fewer per line and more lines. Long names wrap to
  a second line, never overflow.
- Only tap targets keep a minimum of 44×44 px.

## 6. Scene files (data, not code)
- Each scene is described in `assets/data/scenes/<scene>.json`: the
  backdrop file, and for each of the four layouts a list of items:
  `id`, `image` (or frames), `anchor` {x, y}, `size` (fraction of height),
  `pivot` (default bottom-center), `z` order, optional `float` and `onTap`.
- Code reads the file; **positions and sizes are changed only in JSON**,
  never hard-coded in widgets.
- One shared widget renders any scene from its JSON (`SceneStage`), so new
  scenes need no new layout code.
- Missing image → the same colored labeled placeholder, drawn at the
  item's anchor and size (so the layout is visible before the art exists).
