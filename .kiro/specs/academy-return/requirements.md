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
