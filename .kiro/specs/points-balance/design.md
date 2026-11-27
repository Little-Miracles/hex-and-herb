# Design: points-balance

## Where each number lives
| Pair | Source |
|---|---|
| herb / decoy | `assets/data/yaga_kitchen.json` `hunt.pointsHerb`, `pointsDecoy`, `pointsGift`, `pointsYarn` |
| lab right / wrong / trap | `assets/data/finale_lab.json` `points_right`, `points_wrong`, item `penalty`; telescope `rules.fast_ms`, `fast_bonus` |
| brew | `assets/data/finale_brew.json` `points` (`stir`, `miss`, ...) |
| shelf, card prices | `assets/data/academy_return.json` `shelf.leafPoints`, `shelf.wrongPenalty`, `cards.list[].price` |
| storeroom | `assets/data/storeroom.json` `points` |
| code-only amounts | `lib/game/points_rules.dart` (`PointsRules`): intro items, candle, crystals, road choices |

`PointsRules` was added by Kiro in the review: the intro and the crystals had the 5 written inline in two screens, and the road logic had inline 1s, so no test could check that the pairs match.

## Rules in code
- `PointsLedger.award(amount)` is new; `RopeRound`, `RoundLogic`, `SpellChoice` and the tower cards (`wizard_road_screen.dart`) call it for a right choice.
- `HutSteps.tapBundle` and `LabGame.take` record every wrong touch with a numbered id (`yaga_wrong_<id>_<n>`, `lab_wrong_<id>_<n>`), so the journal's "once per id" does not swallow the repeat. The first touch still returns `decoyFirst` / `wrong` (for the bubble), later ones `decoyAgain` / `wrongAgain`.
- `BrewBench.onMiss`: `_vesselUp` calls it when the vessel is let go outside the drop zone and more than 0.6 vessel heights from its home. `BrewBench.targetKey` is the target ring (`_TargetPainter`, additive glow, dashed ring, bouncing arrow).
- `lib/game/star_bank.dart`: `StarBank.keep(score)` clamps at 0; `load()`. `AcademyReturnScreen` keeps on `_openPlate` and `_playAgain`; `AcademyScreen._onBookFlyCompleted` records `carried_stars` with `JournalState.record` (once per id, also after a reload).

## The best run (from the data, `test/game/points_balance_test.dart`)
academy 20 + storeroom 15 + intro 41 + roads 4 + hut 29 + lab 55 + brew 74 + guest 30 + shelf 10 = **278 stars**. Two hero cards cost 200.

## Tests
- `test/game/points_balance_test.dart`: symmetry of every pair from the data; 3 touches cost 3 x 5 (hut and lab); a property for n decoy touches; right rope, gate and spell card +1; back to Yaga +1; crossroads -1; the best run and two hero cards.
- `test/game/star_bank_test.dart`: kept through `resetAll`; negative kept as 0; a new journey adds it once and Continue does not (property).
- `test/widgets/treasures_plate_test.dart`: `stars_left` with the numbers at 390 x 844, 844 x 390, 1280 x 800.
- `test/widgets/brew_target_test.dart`: target at home and while dragging; far let-go calls `onMiss`; a short touch and a drop on the cauldron do not.
- Old tests updated to the new numbers (lab, hut, roads, cards, brew, shelf).
