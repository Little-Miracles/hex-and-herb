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
