# Design: wizard-lab-play

## Data (`finale_lab.json`, `lib/data/finale_config.dart`)
- `LabItemDef` gets `spot` (Rect), `trap` (bool), `penalty` (int, default `points_wrong`).
- `LabConfig` gets `explosion`, `telescopeWrong` (string lists), `wizardSooty` (image path), `hintAfterMs` (30000) and `TelescopeRules` (`time_ms` 45000, `fast_ms` 20000, `fast_bonus` 5, `late_penalty` 2, `wrong_deg` 60, `wrong_gap_ms` 5000, `arrow_ms` 3000, `restarts` list of start angles).

## Logic (`lib/game/finale/`, no widget imports)
- `LabGame`: penalty per item, `sooty` flag (set on the first take of a trap item, saved by `toJson`, read by `restore`). The result of the twin is still `GatherResult.wrong`; the screen checks `item.trap`.
- `TelescopeRound`: driven by `advance(dtMs)` (deterministic, pause = no advance). Holds the 45 s countdown, fast bonus, time-up penalty and restart, the wrong-turn tracker (error growth since its low point, 5 s gap, lines in cyclic order) and the 3 s arrow window.
- `LabFindHint`: counts idle play time; after 30 s names one not-found needed item once, then restarts the count.

## Widgets
- `LabSpots` (`lib/widgets/play/lab_spots.dart`): items at their spots inside the panning scene (same cover transform as the telescope zone). Keys `lab_spots`, `lab_spot_<id>`.
- `HoneyTwinArt` (honey picture plus `SkullStickerPainter`, slot `honey_twin_skull`).
- `TelescopeView` gets an optional `round`: draws the timer ring (`TelescopeTimerPainter`, slot `telescope_timer`), shows ring arrows only while the round says so, hides the hint text never but the screen hides the goal line while the view is open.
- Explosion effect: `LabBlast` overlay (flash, smoke puff, shake via `wizardShakeOffset`).

## Screen (`wizard_lab_screen.dart`)
Only the gathering, telescope and the sooty Wizard image change. The chip moves to the left under the top bar and its rect is added to the bubble `avoid` list.

## Part C — 24 November (by Claude)
- **Data.** `LabItemDef.image` (a picture fills its spot; drawn by `TablePanel.itemArt`), `LabConfig.props` (`image`, `spot`, `after`: drawn right after the item `after`, `''` = first; no taps). 25 items, groups `fruit`, `honey`, `oil`; two traps with `penalty: 3`; texts `two_halves`, `table_ask`, `table_ask_2`, `stones_lost`, `stones_give`, `found_*`, `wrong_*`.
- **Logic.** `LabGame.take`: a right find sets `_sooty = false`; any trap sets it.
- **Spots.** `LabSpots.boxOf` returns the spot itself for picture items; drawn items keep the 44 px box on the spot's bottom edge.
- **Screen.** Talk chain in `_startFinale`; the third find sets `_afterWave = _toTelescope`, which says `table_ask` before the note returns. `_waveAtCatch` plays the wave clip (`FrameAnimationWidget`, `loop: false`, `onComplete: _waveDone`); sooty, he only shows himself for 1.6 s. `_explode` picks `_sootyClip` 1 (read, loops) or 2 (smoke, once). `_camGen` is bumped by `_playerMoved`; delayed `_returnCamera` calls compare the generation. The empty vial is drawn only while `!_vialFull`.
- **Widgets.** `ViewTaskCard` (parchment "Task" card at the bottom of `LensWipe` and `TelescopeView`). `StoneCatch` with `StoneMove` and a `Listener` that catches on pointer down.
- **Tests.** `VoiceService.resetQueueForTesting()` (called by `prepareWizard`) drops a voice chain left in a dead fake clock by a failed test, so the next test cannot hang. `readLabBook` and `letWaveFramesLoad` in `test/helpers/wizard_rig.dart`.
