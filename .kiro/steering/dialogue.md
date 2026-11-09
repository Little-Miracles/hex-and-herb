---
inclusion: always
---

# Dialogue rules (every scene with talking characters)

## No voice-over
- Characters are **not voiced** and the scroll text is **not read aloud**.
  Reasons: text is translated on the fly into many languages (a recorded
  voice would stay English); browser speech sounds robotic and the same
  for every character; players read faster than any voice.
- Instead, each character has a short **voice sound** made in code
  ("talk blips"), played while their text types out:
  Baba Yaga — a grumbly "hm-hm"; Dragon — a low rumble; Ghost — a soft
  "oo-oo"; Wizard — a bright chime-like mutter; others get their own.
- Update (9 Nov): the voice sound is a short clip (0.6 to 0.9 s) that plays
  **once** when the speaker's bubble starts typing, not looped. Which sound
  belongs to which speaker is data (`voices` in `assets/data/dialogue.json`).
  Baba Yaga uses `laugh_witch_cackle`, the skeletons `laugh_skeleton_giggle`.
- Update (9 Nov, later): `voices` is `{ "<speaker>": { "start", "loop" } }`.
  The start sound plays once; a speaker with a `loop` (Dragon, Forest Keeper,
  Vodyanoy) then hears it quietly (~0.5) on the SAME player for as long as the
  bubble is on screen; it stops when the bubble closes, is skipped or the next
  speaker starts. The apprentice (human) has no loop: `lineSounds` in
  `dialogue.json` gives some lines one human sound ("hm", "oh", a sigh).
- All voice sounds obey the sound on/off toggle.
- **One speaker at a time.** A character's voice sound plays only while
  their text is typing and stops when it finishes. The next character
  starts typing (and sounding) only after the previous one has finished or
  was skipped by a tap. Two voice sounds must **never overlap** (overlapping
  sounds once made the audio go silent altogether).

## Speech bubbles
1. A bubble appears **next to the speaking character**, its tail pointing
   at them.
2. Text **types out letter by letter** with the character's voice sound.
3. Reading time (author's decision, 6 Nov): each line stays on screen for
   **at least 5 seconds** (longer lines longer: ~2 s + 0.06 s per letter),
   then the next line follows. The player can go faster:
   - tap while typing → the whole text shows at once;
   - tap again or ▶ → next line right away;
   - ✕ in the corner → close the bubble.
4. **At most 2 short sentences per bubble.** Longer text is split into
   pages (▶). Translations are often longer than English (German ~+30%),
   so the bubble splits the text into pages by the space it has — it does
   not keep growing.
5. A bubble **must not hide the scene**:
   - laptop / landscape: max ~40% of the screen width, beside the speaker;
   - phone portrait: bubbles stay next to the speaker too, just narrower
     (max ~80% of the width), and the shared-space rule 7 applies.
6. Style (author's decision, 6 Nov): **frosted glass** — a translucent
   blurred panel (like Apple's glass buttons), light silver text that reads
   well on the dark scenes, a thin coloured rim per speaker: Dragon purple,
   Forest Keeper green, Baba Yaga red, the Wizard blue, the player (the
   apprentice) gold. The bubble sits NEXT TO the speaker with a tail pointing
   at them — never a strip at the bottom with a portrait.
   The player has no body on screen (first-person view): the player's
   bubble sits at the bottom centre with its tail pointing down (towards
   the viewer) and a small glowing book emblem, so it is clear "this is me".

## Several bubbles at once — they never overlap
7. Bubbles **share the screen and never cover each other.** When a new
   character starts talking, the bubbles already on screen **move aside
   and reshape** (narrower/wider, higher/lower) to make room, with a short
   smooth animation. Each bubble keeps its tail pointing at its speaker.
   - Layout: place each bubble in the free space near its speaker; if it
     would overlap another bubble, push the older one away (up, down or
     sideways) and/or reflow its text to a different width.
   - Never place a bubble over the speaker's own face or over the
     interactive part of the scene (stumps, shelves, cauldron) if there is
     any other free space.
   - If there is truly no room, the oldest bubble shrinks to a small
     "…" chip that reopens on tap.

## During the timed search
- Hints from the Skeleton (Baba Yaga) and the Bat (Wizard) are **small
  bubbles at the side** with ✕. The timer does **not** stop for them.
