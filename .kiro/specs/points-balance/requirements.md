# Requirements: points-balance
The author's rule of 27 November: **one action, one number.** A mistake costs what the right action pays, a right choice earns what a wrong one costs, and every touch counts. The stars left at the end are not lost: the Academy keeps them for the next journey. Claude changed the numbers by hand on 27 Nov; Kiro reviewed, wrote the tests and this spec.

## A. Symmetric pairs
1. Baba Yaga's hut: a right herb +5, a decoy -5 (`yaga_kitchen.json` `hunt.pointsHerb` / `pointsDecoy`).
2. The lab: a right item +5, a wrong item -5, the two trap jars -5 too (`finale_lab.json` `points_right` / `points_wrong` / `penalty`).
3. The Wizard's crystals: caught +5, a pumpkin got away -5 (`PointsRules.crystalCaught` / `crystalMissed`).
4. The Academy shelf: the right place +10, a wrong place -10 (`academy_return.json` `shelf.leafPoints` / `wrongPenalty`).
5. The intro satchel: the right item +5, a wrong item -5 (`PointsRules.introRightItem` / `introWrongItem`).
6. The storeroom: a needed thing +5, a useless thing -5 (`storeroom.json` `points`).
7. Road choices: a right rope, gate, hut spell card or tower spell card +1; each wrong one -1 (`PointsRules.rightChoice` / `wrongChoice`).

## B. Every touch counts, small rewards
8. Touching the same decoy (hut) or taking the same wrong lab item again costs its price again, every time.
9. On the Wizard's road after a wrong rope: "Back to Baba Yaga" +1, "Back to the crossroads" -1, "Go on" -1 when he throws the apprentice back.
10. Intro: lighting the candle +1. Hut: opening the book +1 (once); each of Baba Yaga's three gifts +1; the yarn ball 0. Lab: the telescope bonus +5 whenever it is solved in time (`fast_ms` equals the 45 s round). Brew: three stirs +5 (`points.stir`).
11. The brew bench: letting the pot or the bottle go away from the cauldron costs 1 (`points.miss`). A golden target ring with an arrow shows over the cauldron while the vessel waits and while it is dragged, so the miss is fair. A short touch is not a miss.

## C. The stars carried to the next journey
12. Cards: heroes 100, the Crossroads card 40. A perfect run must afford two hero cards.
13. When the treasures plate opens, and on "Play again", the score is kept (never below 0) in `StarBank` (`shared_preferences`, a key that `resetSavedProgress` does not touch).
14. A new journey adds the kept stars as one journal line (`carried_stars`). Landing in the Academy again (Continue) never adds them twice.
15. The plate says how many stars were spent and how many are left (`stars_left`, the author's line with `{spent}` and `{left}`).
