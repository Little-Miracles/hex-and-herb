---
inclusion: always
---

# Product: Hex & Herb — The Spellbound Kitchen

A cozy Halloween brewing game for Kiroween 2026 (category: Costume Contest).
The player chooses Baba Yaga's forest hut or the Wizard's star workshop,
gathers herbs, brews a potion — and takes home a **real recipe** they can
make at home.

## The core idea
Every magic potion hides a real, simple home recipe. The spooky game is a
costume; the recipe card at the end is the real value.

## Who it is for
Adults who love cozy games, herbs and home recipes, and a little Halloween
magic — cozy and funny, never horror or gore.

## Start: the Halloween party at the crossroads (intro)
1. Total darkness. Footsteps on a forest path.
2. A ghost floats in and its glow slowly reveals the scene.
3. The crossroads: all the characters are celebrating Halloween — candy,
   pumpkins, and they are playing cards. Laughter.
4. The player comes closer; a dragon flies up and shows the way:
   - **Left — to the Wizard** (sign "To the Wizard").
   - **Right — to Baba Yaga** (sign "To Baba Yaga").
   - **Straight on** — a glowing pumpkin far away. It is the **wrong path**:
     tapping it brings the player back to the title screen (Play).
The intro must be light for an old laptop: frame swaps and simple fades,
no heavy video. It can be skipped.

## Two kitchens
- **Baba Yaga's Hut** — wild forest magic. Her guests are **forest
  creatures** (the Water Spirit first; later maybe a young hero who needs
  healing). Companions: a black cat with a sharp grin (a thief), bats, an
  old skeleton in a hat who sits and watches. A good brew makes old Baba
  Yaga young again; a failed one leaves her old and grumbling (funny, never
  cruel).
- **The Wizard's Workshop** — star alchemy and precise formulas. His guests
  are **magical creatures**: a fairy with a broken wing, gnomes, small
  dragons. Companions: a cat, a purple bat, ghosts. A mistake leaves the
  Wizard with hair on end and a smoking robe; a good brew makes the robe
  shine.

## Same recipes, different magic
- Both kitchens use **the same real recipes**.
- Baba Yaga brews from **natural herbs** (bunches, roots, leaves).
- The Wizard uses **extracts and essences** (vials, glowing drops) — the
  exact style is still to be decided.
- **Different special effects** in each kitchen (forest smoke and sparks vs.
  starlight and glowing vials).
- **Different recipe certificates**: Baba Yaga — an old paper scroll with a
  seal; the Wizard — his own style (to be decided). The recipe text inside
  is the same.

## Core loop (shared by both kitchens)
Guest arrives with a problem → read the recipe → **search the room** for
ingredients (decoys included) → grind in the mortar → brew in the cauldron
(balance mini-game: don't let it boil over) → result: success or a funny
fail → **recipe certificate** to make at home.

## MVP for the hackathon (must ship by 4 Dec 2026)
1. The crossroads intro (darkness → ghost light → party → dragon) and the
   choice of path.
2. **Baba Yaga — chapter 1: the Water Spirit (Vodyanoy) asks for a morning
   drink.** Recipe: aloe gel, lemon, ginger, turmeric, herbs + a spoon of oil.
   Game rule: turmeric needs the oil — forget the oil and the potion
   "doesn't work", Baba Yaga grumbles.
3. **Wizard — chapter 1**: a magical creature as the guest (to be decided;
   e.g. the fairy with a broken wing), the same morning drink made from
   extracts.
4. Room search with a timer: Baba Yaga flies off in her mortar ("you have
   2 minutes"); when time runs out she comes back and grumbles — no game
   over, only fewer stars.
5. The cat-thief grabs a needed ingredient and runs away; the skeleton
   giggles at decoys. **Skeleton prank:** during the search the skeleton
   runs in laughing, snatches an ingredient and hides it somewhere in the
   room ("Too slow! Find it!"). Not too tricky: after 5–7 seconds the hiding
   place starts to shimmer as a hint. Never frustrating.
6. Success and fail reactions of the hosts and companions.
7. Recipe certificate: a scroll with a seal, the recipe in grams, and the
   safety note (see below).

## If time allows
More guests (Kikimora and others), path-specific mini-games, full
transformation animations, the third path ("straight on").

## Recipe rules (strict)
- Only simple, safe home recipes (drinks, simple scrubs).
- **No medical promises.** Never "cures", "heals", "makes you young" — the
  magic stays in the game.
- Aloe: **gel only** (the yellow sap near the skin is a laxative).
- Essential oils only diluted.
- Every certificate says: "A home recipe, not a medicine. If you have a
  health condition, are pregnant or take medication, check with your doctor
  first. Test for allergies."

## Tone and language
- All text in the app is **English**. Short, warm, playful lines.
- Halloween = pumpkins, ghosts, bats, candles, stars. Not scary for adults
  who dislike horror.
- No real brands, no real people.

## Texts are the author's (strict)
- **Never write, invent, shorten, "improve" or paraphrase any player-facing
  text** (scroll, book pages, dialogue, hints, recipes, buttons with words).
  Every text comes from the author's task or the script and is copied
  **word for word**, with the same punctuation.
- If a text is missing, use a clearly marked placeholder like
  `TODO: text from author` and ask — never fill it in yourself, not even
  as an "example".
- The only allowed change: removing line breaks inside a paragraph (the
  text wraps to the screen width; the translator needs whole sentences).
