# Requirements: rules-and-first-guest

Scenes 4 and 5 at the end of the intro, voice sounds for every speaker, and the "apprentice" wording. All player-facing text is the author's: it lives in `assets/data/` and is copied word for word. No art is created; the pictures and sounds named here are already in the repo. Everything that already works stays as it is.

Follows `steering/dialogue.md`. Path sides as in `crossroads_screen.dart`: RIGHT = Baba Yaga's hut, LEFT = the Magician's tower, CENTRE = the far road with the pumpkin.

## Requirements

### 0. Wording
0.1 The player is an "apprentice" or "young master", never a "student". The word is replaced in player-facing text, data, steering and the build log.

### 1. Voice sounds
1.1 Every speaker has a voice sound, mapped in one data file (`assets/data/dialogue.json`, key `voices`): speaker id -> audio file name without extension. Swapping a sound needs no code change.
1.2 The sound plays ONCE when that speaker's bubble starts typing (not looped), for every bubble: the intro (Dragon, Forest Keeper, the apprentice) and the new scenes.
1.3 One voice at a time: the previous voice is stopped before the next starts; two voice sounds never overlap.
1.4 With sound off nothing plays.
1.5 A voice stops when its bubble is finished, skipped or closed.

### 2. Scene 4: the rules
2.1 After the camera pull-back, eight bubbles (Dragon, Forest Keeper, the apprentice) are shown one after another, beside the speakers, in the frosted-glass style, at least 5 s per line, tap to skip. The lines are in `assets/data/crossroads_story.json`.
2.2 While the Forest Keeper names the right path, the right path glows softly; while the Dragon names the left path, the left one glows.

### 3. Scene 5: the first guest, Vodyanoy
3.1 A distant, quieter `voice_vodyanoy` plays once.
3.2 A glowing teal mist spot sways on the CENTRE road (drawn in code, 2 to 3 s wobble). It does not change what tapping the centre path does.
3.3 The Forest Keeper says "Hush! Do you hear that? Our first guest is coming."
3.4 A frosted-glass window (thin teal rim, about 70% of the screen height) opens in the centre. Vodyanoy rises from a swirling whirlpool (rings and splashes, code) and makes one 360 degree turn (about 1.2 s) from the pictures `vodyanoy_ask`, `vodyanoy_side` (mirrored) and back, with water droplets, then faces the player on `vodyanoy_shiver`, trembling, with drops falling.
3.5 Vodyanoy speaks in a bubble inside the window (teal rim), then his picture switches to `vodyanoy_ask` while the bubble is shown. The Dragon answers.
3.6 The window closes: Vodyanoy shrinks (about 1 s) and flies to his waiting place at the start of the centre road, near the stump, small, never covering the Dragon, the Forest Keeper or the path signs. He waits on `vodyanoy_shiver` with a gentle tremble and occasional drops until healed (later spec).
3.7 The journal gets the entry `guest_vodyanoy` (open task, points [30]) with the usual "+" animation. It is added exactly once, even if the scene is replayed.
3.8 After this the player is free to choose a path.

### 4. Placement data
4.1 The waiting place, the mist spot, the window size and the path glows are in `assets/data/scenes/crossroads.json` (fractions of the backdrop), per layout. Landscape and phone portrait both look right.

### 5. Development mode
5.1 Every launch still starts from the beginning. In debug builds only, a shortcut jumps straight to Scene 4.

### 6. Tests
6.1 Property test: across random sequences of bubbles from different speakers at most one voice sound plays at any moment; with sound off none plays.
6.2 Widget test: after the rules and the guest the journal contains "Task: warm up the Water Spirit" exactly once, even if the scene is replayed.
6.3 Widget test: the waiting Vodyanoy never overlaps the Dragon or Forest Keeper rectangles on landscape and phone-portrait sizes.
6.4 `flutter analyze` is clean and `flutter test` passes. Nothing is committed or pushed.
