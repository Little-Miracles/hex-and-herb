# Requirements: academy-return

The Academy after the quest. The first visit and the returning visit of `AcademyScreen` stay as they are; the crossroads drop now goes to a new screen, `AcademyReturnScreen` (`Routes.academyReturn`).

1. **The library comes alive.** The drop reveals the library. `academy_alive_01..60` plays once (12 fps, 5 s); its last frame stays as the backdrop. No Skip. Pause stops it.
2. **The book onto its shelf (a small game).**
   1. The player's book (`book_cover`) waits in front; the ghost librarian speaks the author's welcome line, the bubble anchored at his face.
   2. Four empty places on the hanging shelves (positions in `assets/data/academy_return.json`, fractions of the 1024 x 1024 picture, same cover mapping as the backdrop). Under each a brass plate with a sign drawn in code: LEAF (right, the sign of the spine), MOON, SKULL, MUSHROOM (false). The leaf goes to a random place every time.
   3. The places and plates bob up and down slowly, each out of phase.
   4. The book is dragged (mouse or finger). Over a place it turns into `book_spine`. Drop on the leaf: the spine stays in the gap and bobs with it, a soft thump, +points, the librarian speaks. Drop on a false plate: the book bounces back, the other ghost speaks, -1. Drop elsewhere: it floats back, no penalty.
   5. No glow or pulse on the right place. The idle hand may point at the book, never at the place.
3. **The ghost librarian counts the stars** (N = the journal score).
4. **The cards.** Seven cards fly out of a deck on the desk into a fan (the recipe card first), each turns over once. A tap brings a card to the middle, a tap there turns it. "Take it - X" / "Taken". Prices are in data only. The recipe is always given (it costs what the stars allow, never below 0); heroes need their price on top of the recipe's price while the recipe is not taken. Spent stars use the journal (a spend, not a mistake). Taken cards are saved locally. "Print my cards" prints one page per taken card (the recipe card prints the recipe text).
5. **The end.** When nothing more can be taken the librarian says the farewell line. "Play again" resets the progress (`resetAll`) and goes to the title screen.
6. All texts are in `academy_return.json` (English, translated on the fly). Sizes and positions are fractions of the screen or the picture. Pause stops every animation.
7. Debug: `debug_jump_academy_return` on the title screen opens the scene with 300 stars and no card taken.

## Changes of 26 November (evening), after the author's playthrough
8. **The recipe is a free gift on its own sheet, not a card.** It is not in the fan and has no price. The librarian says the gift line (`recipe_gift`); a parchment sheet floats in beside the desk (gentle drift, no glow) with the recipe title, the ingredient pictures with their names (the book's data) and the human recipe text (`recipe.card`, `splitCardParagraphs`). "Print the recipe" prints the page the book prints (`buildPrintHtml`). If printing is not available, `print_unavailable` is shown. The recipe is given whatever the score; it never costs stars.
9. **The fan has 6 cards** (crossroads, vodyanoy, leshy, dragon, mage, yaga). Each shows its price on a small tag under it (`price_tag`); a card the stars do not reach has a dimmed tag. Placeholder prices in data: heroes 150, crossroads 50. A card costs exactly its price; there is no reserve.
10. **A taken card slides** (0.6 s, a soft arc) to the stack "My cards" at the side of the desk away from the sheet; the remaining cards close the gap (0.4 s). A tap on the stack shows the taken cards large (a tap turns a card) with "Print my cards". The Crossroads card carries the line `crossroads_line` when shown large (text only, no travel feature).
11. **The end.** When no card can be afforded (or all are taken) the librarian says the farewell. "Play again" shows once a card is taken or nothing can be afforded.
12. **Shelf game on the real picture.** Three places (picture fractions, centre): (0.278, 0.474), (0.278, 0.578), (0.180, 0.378). Signs: LEAF (random place), MOON, SKULL. No bobbing (`bobAmp` 0 in data; the code stays).
13. **Rubber on phones.** The backdrop fills the screen height; when the screen is narrower than the picture the view pans with the golden arrows and a drag, like the hut and the lab. Places, plates, the spine and the ghosts' bubble anchors stay glued to the picture. The shelf game starts on the left shelves; for the cards the view glides to the desk. The sheet, fan, stack and large card are fractions of the screen; nothing is cut.
## Changes of 27 November (see spec `the-end`)
14. Under the small recipe card and under "My cards" (once a card is taken): "Print" and "Save" buttons. The strip shows "I'm done" once the cards are dealt; "Play again" moved to the treasures plate, which floats in 2 s after the farewell bubble closes (also on its own when nothing more can be afforded). The plate has "Save all", "Print all", "Play again" and "Finish" (the last scene).
## Changes of 27 November (Claude, reviewed by Kiro)
15. **No signs on the shelf.** The three places are three golden frames that breathe slowly (`ShelfGame.frameKey`); the caption `find_place` ("Task: find the right place for your book") tells the task. The ghosts' lines are the author's new `welcome` and `wrong_place`.
16. **Points** (spec `points-balance`): a right place +10, a wrong place -10 (`wrongPenalty`). Prices: heroes 100, the Crossroads card 40.
17. **The desk Print/Save rows are off** (`cards.deskButtons: false`); the treasures plate prints and saves everything once.
18. **The plate tells the stars** (`stars_left`): spent on cards and left; the stars left are kept for the next journey (`StarBank`, spec `points-balance`). On a wide low screen the line sits in the right column, so the plate is not scaled below 44 px buttons.
19. **No black gap after the crossroads drop.** The route has no transition, the loading phase already shows `academy_alive_01`, and the clip starts centred and glides to the shelves.
20. **Sound.** The effects (`academy_alive`, `book_right`, `book_wrong`, `cards_rustle`, `point_ting`) play on the effect layer, so the ghosts' voices (`voice_ghost_librarian_loop`, `voice_ghost_reader_loop`) are never cut; the screen loads `VoiceService` itself (it was silent when opened first).
