# Requirements: guest-card-and-voices

Builds on `rules-and-first-guest`. Everything that already works stays as it is. Player-facing text stays word for word (it lives in `assets/data/`). The glass look of the bubbles does not change. No art is created; the frames and sounds named here are already in the repo.

## Requirements

### 1. Vodyanoy in 3D (frames)
1.1 The code-made "card flip" turn (scale X with `vodyanoy_ask` / `vodyanoy_side`) is removed.
1.2 In the window he rises from the whirlpool on frame `vodyanoy_turn_01`, then frames 01 to 40 play once at 8 fps (5 s).
1.3 While he waits (in the window after the turn, and at his waiting place) frames 33 to 40 and back to 33 loop (ping-pong) at 8 fps.
1.4 The 40 frames are preloaded before the window opens and evicted when the scene is left.
1.5 `vodyanoy_shiver`, `vodyanoy_ask`, `vodyanoy_side` stay in the project (fallbacks); `vodyanoy_happy_back` stays for later.

### 2. Guest card
2.1 After the turn a frosted-glass card (same glass as the bubbles, teal rim) slides in beside him inside the window: to his right on landscape layouts, below him on portrait layouts, never over his face. It stays until the window closes.
2.2 Its content comes from `assets/data/guests.json` (one entry per guest): name (bold), "Trouble:" with the trouble, a stat row (label and the icon repeated `stat` times), "Needs:" with the needs, "Reward: +<reward>". Labels and values go through the translator.
2.3 Order in the window: whirlpool and frames 01 to 40, card slides in, Vodyanoy's bubble, window closes.

### 3. The Dragon answers after the window
3.1 Vodyanoy's bubble, then the window closes and he shrinks to his waiting place, THEN the Dragon says his line beside the Dragon, tail on the Dragon.

### 4. Waiting place on the stump
4.1 `guest_wait` anchor x 0.515, y 0.545, size 0.18 in every layout; mist spot y 0.50.
4.2 A code-drawn candle (our flame widget, flame on the wick, gentle flicker) and two small glowing jack-o'-lanterns are drawn IN FRONT of him. Their anchors are in `crossroads.json` (`stump_props`). The small glowing pumpkin by the ghost is unchanged.
4.3 He does not cover the faces of the Dragon or the Forest Keeper.

### 5. Voice sounds
5.1 `voices` in `dialogue.json` is `{ "<speaker>": { "start": "...", "loop": "..." } }` (loop optional).
5.2 Dragon, Forest Keeper, Vodyanoy: when the bubble starts the start sound plays once, then on the SAME player the loop plays at about 0.5 volume while the bubble is on screen. The loop stops when the bubble closes, is skipped or the next speaker starts. Never two sounds at once.
5.3 The apprentice has no loop. `lineSounds` in `dialogue.json` maps a line key to one human sound; lines without an entry play nothing.
5.4 The distant bubbling at the start of Scene 5 plays at volume 0.8.
5.5 With sound off nothing plays.

### 6. Tests
6.1 Property test: at most one sound at any moment; a loop never outlives its bubble; with sound off nothing plays.
6.2 Widget tests: the card shows the name, the icons and "+30"; the Dragon's answer appears only after the window is gone with the tail tip on the Dragon; the code candle's flame sits on its wick (within 3 px) on landscape and phone portrait.
6.3 `flutter analyze` is clean and `flutter test` passes. Nothing is committed or pushed.
