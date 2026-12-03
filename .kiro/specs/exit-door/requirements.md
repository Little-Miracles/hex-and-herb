# Requirements: exit-door
The player can leave the game at any time (27 Nov, Claude; reviewed by Kiro).
1. The top bar has a small arched wooden door with a glowing keyhole (left half, after the pause button), at least 44 x 44.
2. A tap pauses the game (everything stops) and shows a question over the paused scene: keep the progress and leave, leave without saving, or stay.
3. "Save and leave": the progress is saved as the game goes, so the title shows Continue. "Leave without saving": `resetAll`, then the title. "Stay": the question closes and the game goes on (resumed).
4. The plain pause button still shows its own resume button, not the question.
5. The texts are in `dialogue.json` (`exit.*`) and go through the translator. Stars kept by `StarBank` survive both exits.
6. With the door the top bar must still fit at 360 px wide on every screen (hut and lab have the most buttons).
7. The question plates (`ExitQuestion`) SHALL keep their buttons inside the plate: each button is `Flexible` with a `FittedBox`, so a long label (or a translation) shrinks (2 Dec). The door takes the session mark off (see `pause-save-revisits`, D).
