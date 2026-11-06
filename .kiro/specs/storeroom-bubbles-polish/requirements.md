# Requirements: storeroom-bubbles-polish

Fixes and the Academy storeroom after the author's full playthrough. All player-facing text is the author's and lives in `assets/data/` (`storeroom.json`, `crossroads_story.json`). It is copied word for word. No new art is created; the art and sounds named here are already in the repo.

Follows `steering/dialogue.md` (updated 6 Nov: reading time, frosted-glass bubbles next to the speaker). Everything not listed here stays as it is.

## Requirements

### 1. The Academy storeroom (packing the satchel yourself)

1.1 The Artifacts page shows small cards. Now there is one card: the satchel. The duplicate big satchel picture above the cards, and the loose glowing items next to it, are removed.
1.2 Tapping the satchel card (while the Academy asks the player to gather) opens a window "The Academy storeroom" with the line "Pack your satchel: take only what you will need at the crossroads."
1.3 The window shows many items mixed together: "Your book", "The Crossroads Spell", "A candle" (needed now) and "Raw chicken for a barbecue", "Frying pan", "Fluffy slippers", "Teddy bear", "Umbrella", "Apple" (not needed now; the apple may be needed later in the story).
1.4 Tapping an item makes it jump into the satchel (arc + sparkle). A not-needed item also jumps in, but `laugh_skeleton_giggle` plays. Tapping an item inside the satchel takes it back out (arc back).
1.5 "Your book" starts already in the satchel.
1.6 The satchel card shows a green check when the satchel holds exactly the needed items, otherwise a red cross and the hint "Hmm… something in your satchel will not help at the crossroads."
1.7 Continue appears only with the green check, and disappears again if the satchel becomes wrong. It is never available with a wrong item inside.
1.8 The item list and which items are needed for the step are data (`assets/data/storeroom.json`), not code.
1.9 When the check turns green, the needed items count as collected in the real satchel (`ArtifactsState`), so the spell and candle exist at the crossroads as before. A returning visit starts with the correct satchel and Continue visible.

### 2. Speech bubbles (dialogue.md)

2.1 Frosted-glass bubbles (translucent blurred panel, light silver text) sit next to the speaker with a tail pointing at them, with a thin coloured rim per speaker: Dragon purple, Forest Keeper green, Baba Yaga red, Wizard blue, player gold.
2.2 The player's bubble sits at the bottom centre with the tail pointing down and a small glowing book emblem. If that spot holds something to tap (plaques, candle), it sits just above it, tail still down.
2.3 No bottom strip with a portrait on any screen shape; a phone portrait bubble stays next to the speaker, at most ~80% of the width. Landscape bubbles are at most ~40% of the width.
2.4 Each line stays at least 5 s from when it appears; longer lines stay about 2 s + 0.06 s per letter. Then the next line follows (or the bubble closes after the last page). Tap while typing shows all text; tap again or ▶ goes on at once; ✕ closes. At most 2 short sentences per page; longer text is split into pages by the space available.
2.5 A bubble never covers the speaker's face, and bubbles never overlap each other (rule 7): when a new bubble appears, those already shown move aside and reshape with a short animation, tails still pointing at their speakers. If there is truly no room, the oldest one shrinks to a "…" chip that reopens on tap.
2.6 The timer keeps running while a bubble is shown.

### 3. Pacing

3.1 Short calm pauses of about 1 s (0.8–1.2 s) are added: after the ripples, before the candle appears, after the spell succeeds, before the card players notice the player, and after they notice. The pause lengths are data.
3.2 Skipping the intro skips the pauses.

### 4. The candle

4.1 The flame sits exactly on the wick tip of `hands_candle.webp` and of the timer candle (`candle.webp`), also while the timer candle melts. The wick position comes from the image (a fraction of the image, measured once and stored as data) mapped through the image's real layout in its box, never from a fixed screen offset.
4.2 Lighting: on tap a small spark appears at the wick, then the flame grows from tiny to full in about 0.6 s.

### 5. Spell plaques

5.1 When a correct line flies away, its slot disappears: the remaining plaques slide together (animated). No empty plaque space is left.
5.2 The spell panel (scroll button) must not cover the top half of the crossroads. It opens at the side of the screen when the side scenery is wide enough, otherwise over the plaque area; never over the top half.

### 6. Baba Yaga flies by

6.1 After the player's book falls and before the tablecloth, Baba Yaga flies across the moonlit sky (`yaga_fly_01…42`, 6 fps) with `laugh_witch_cackle`; then the tablecloth falls as now.

### 7. Points

7.1 "+10" etc. are larger, golden, clearly readable (dark outline), float up from the centre-top of the screen and fade.

### 8. Tests

8.1 Property tests for the satchel: the check is shown only when the satchel holds exactly the needed items; adding then removing an item returns the same state; Continue is never available with a wrong item inside.
8.2 Further tests for the pure helpers: reading time, bubble layout (no overlap, speaker face free, inside the screen), wick position mapping, scroll panel placement.
8.3 All earlier tests stay green. `flutter analyze` is clean and `flutter test` passes.

## Notes for the author

- The old line "Before you go into the forest, take what you will need." stays at the top of the Artifacts page while gathering; say if the storeroom line should replace it.
- Frosted glass uses a blur behind each bubble. It is small and only while a bubble is shown, but check it on the old laptop.
- The Dragon, Keeper and player rim colours are brighter than the old brown so they read on the dark scenes; they are data in `intro_speakers.json`.
- Once the check turned green the spell and candle stay in the real satchel even if the player later takes one out in the storeroom; Continue is gated by the storeroom check only.
