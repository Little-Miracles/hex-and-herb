# Hex & Herb — Build Log

How the game changed while we built it, and why. The commit history has the
matching code.

The rule that never changes: **every magic potion hides a real recipe.**

## 2 November — name, cover, icon, story

| What we decided | What we noticed | Why it matters |
|---|---|---|
| Name **Hex & Herb**, subtitle **The Spellbound Kitchen** | We dropped names with "Kiro" or "Wicked" in them (other people's brands) and "Witching Hour" (used by many games). "Hex & Herb" was free: no game, app, shop or GitHub repository with that name | A short name that is only ours: magic (Hex) and herbs (Herb) |
| Subtitle "Spellbound" instead of "Witching" | "Witching" speaks only of a witch, but our second mentor is a Wizard | The subtitle covers both kitchens |
| Cover 3:2: the **Wizard under the violet "Hex"**, **Baba Yaga under the green "Herb"** | In the first version they stood on the wrong sides | Each mentor stands under their own kind of magic |
| App icon: one cauldron with green potion, a wooden spoon, a pumpkin and potions, no frame, no letters | The first icon had its own metal frame with white corners and a big letter "R" on the cauldron | Stores round the corners themselves, Android cuts icons to a circle, and a letter would suggest a different name. We checked the icon in a circle and at 48 px |
| Story draft: two paths (Baba Yaga / Wizard), one chapter each, a real recipe at the end | The full story had many mini-games — too much for the time we have | MVP: one chapter per path and one shared brewing mechanic |
| Companions react to the player **by game rules** | Kiro is a tool for building the app, not a part of the running game | We describe Kiro honestly: specs, steering docs and hooks |
| Recipes **without medical promises**, essential oils only diluted, allergy note | Herbal recipes are real things people will try | The magic stays in the game; the recipes stay safe |
| Devpost draft created, GitHub repository started | — | The project has a home |

## 3 November — Kiro arrives, the first screens

| What we decided | What we noticed | Why it matters |
|---|---|---|
| Kiro IDE **1.1.70** on our laptop | The newest Kiro needs macOS 13; our laptop runs macOS 12 | We build with the hardware we have |
| Started `.kiro/` with **steering docs** (product, structure, tech) | Kiro writes better code when the rules are written down first | Our rules (real recipes, no medical promises, English in the game) live inside the project |
| Intro: cover → dark forest, footsteps, fireflies, an owl → the crossroads | Characters were animated in Canva, then cut into frames | The game opens like a story, not like a menu |
| Three paths at the crossroads, a "wrong way" path with laughter | A dead end is more fun when it laughs at you | Mistakes are part of the game |

## 4 November — the whole story, before the code

| What we decided | What we noticed | Why it matters |
|---|---|---|
| We wrote the **full script first** (12 scenes, all lines in English) | The first screens were built before we knew the whole game, and we had to redo parts | Kiro's work goes into building, not into guessing. While we wait for the hackathon credits, we prepare everything Kiro needs |
| The player is a **first-year student of Hex & Herb Academy** who must create their own recipe book | "An empty family book" did not explain why the book is different for every player | Everyone gets their own book; the motivation is clear in one sentence |
| Story order: Academy → dark forest with glowing footprints → empty crossroads → a spell → the veil "wipes away" like a misty mirror → Dragon and Forest Keeper play cards → Baba Yaga flies by and drops her tablecloth on their game → the book appears | The card players needed a reason to stop and notice you | The first joke ("My winning hand! Under a tablecloth!") happens before any rules |
| Main loop: a guest arrives at the crossroads → **the player decides** where to take them: Baba Yaga (forest folk) or the Wizard (Halloween spirits) → search the cupboards against a timer while a skeleton or a bat steals things → brew → the guest changes from "before" to "after" → a recipe card | Guests do not say where to go; the player must read the trouble | The choice is the game. A wrong door costs points and a grumpy line |
| MVP guests: **Vodyanoy + Kikimora** (Baba Yaga), **Mummy + Ghost** (Wizard). 12 more guests are drawn for later | 16 guests do not fit into the hackathon time | Two guests per path are enough for the choice to matter |
| The Dragon is the crossroads guard, not a guest; the right-hand guard is the **Forest Keeper** | The guard and a guest were both called "Leshy" | One name, one character |
| Vodyanoy's elixir is **Nataliia's real morning drink**: blended, not boiled, rested 10–15 minutes, strained; a spoon of flaxseed oil first | The first draft boiled the herbs and used "carrier oil", which is a cosmetic oil | A real recipe must be exactly what a real person makes |
| Aloe is prepared the real way: side edges cut 5–7 mm deep, top and bottom skin removed, only the clear gel used. This becomes a cutting mini-step | Leaf skin makes the drink bitter | A real kitchen skill turns into a game move |
| Mistakes get their own **funny recipe cards** (forgot the oil, aloe with skin, sand in the oil) | A failed brew should teach, not just punish | The printed book shows what went right and what went wrong |
| Measurements in **grams and millilitres**; every card says "A home recipe, not a medicine…" | The draft used ounces and words like "heals" | Safe and clear for players anywhere |
| Canva videos: AI text on scrolls and pages is fake letters (and once Chinese characters), so we **cut videos before the text appears** and cleaned one scroll by hand | Fake text would look broken next to our real text | Our own words go on the scroll, typed by the game |
| Book-opening clips were reused from our earlier app, cut **before** any Russian text appears | The game is in English only | One language on screen |

## 5 November — the Academy, the book and the translator

| What we decided | What we noticed | Why it matters |
|---|---|---|
| The game now opens in the **Hex & Herb Academy of Magic**: a scroll unrolls (frames cut from my Canva video) and my text types onto it | The player needs to know *why* they go into the forest before the darkness starts | One page explains the whole quest: your own book, Hallowe'en night, the veil closes at dawn |
| The player is **"young master" / apprentice**, not "student" | Anyone can play — also people who are not young | Nobody feels the game is "not for me" |
| **Dawn is the timer** of the whole game | Timers in the cupboard search needed a reason | The story explains the clock |
| **No voice-over.** Each character will have its own short "talk sound" made in code; text appears in speech bubbles that never vanish by themselves and never overlap | Text is translated on the fly; a recorded voice would stay English, and eyes read faster than any voice | Written into steering (`dialogue.md`) so Kiro follows it in every scene |
| A **globe** on every screen: 10 languages, translated online, kept only in memory | I can only test the game properly when I can read it in my own language | The brand "Hex & Herb" is protected from translation (Polish turned it into "Klątw i Ziół") |
| Text is stored **paragraph by paragraph, without line breaks** | Line breaks made the translator cut sentences (Polish "does the veil" → the question word "czy") | Found by testing real translations before writing code |
| **The book is the player's helper**: it flies out of the scroll to the corner, opens with sparkles; two ribbons — *Tonight* (the journey) and *Recipes*. At dawn the ink of the night fades and only the recipes stay | The player must know from the first minute where their notes live | The book is drawn **in code** (spread going off the screen edge, spine, cover, page thickness) so anything can be written into it later |
| **Music made in code**: a 34-second haunted-library track (wind, creaks, a door, page rustle, a ghostly "oo", an old detuned piano) that plays once and fades out | Bells sounded like Christmas; low bass is lost on phone speakers | Re-mastered for small speakers: no sub-bass, no harsh top |
| **Glowing footprints** walk away into the dark, synced with 8 footsteps that get quieter, an owl on cue | The old footsteps were coming *closer* | Sound and picture tell the same story |
| Kiro features added: **4 agent hooks** (author text guard, analyze on save, asset budget, no secrets / no Russian), a bugfix spec, **property-based tests** (22 tests in total) | The rules list hooks and PBT as Kiro skills | Rules now check themselves while we work |
| One rule for Kiro: **never write or change player-facing text** — copy it word for word or write `TODO: text from author` | Kiro once put its own sample sentences into the scroll | Steering `product.md` |
| **Manual fixes** (by my AI assistant, not by Kiro): Play button made smaller; top controls without a background bar and Continue centred; the Academy no longer fades out the next screen's footsteps; the scroll text no longer flashes in a fallback font before the backdrop (found from a phone video of the screen) | Small visual fixes were faster by hand than a new Kiro spec | Listed here so judges see exactly what Kiro built and what was tuned by hand |

