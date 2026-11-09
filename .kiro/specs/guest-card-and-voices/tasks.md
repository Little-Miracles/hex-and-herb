# Tasks: guest-card-and-voices
- [x] 1. Spec files
- [x] 2. Data: `guests.json`, `crossroads.json`, `dialogue.json` (req 2, 4, 5)
- [x] 3. Voices: start + loop, lineSounds, distant volume 0.8 (req 5)
- [x] 4. Vodyanoy frames in `GuestStage`, card flip removed (req 1)
- [x] 5. Guest card (req 2)
- [x] 6. Story order: Vodyanoy, window closes, Dragon (req 3)
- [x] 7. Stump props (req 4)
- [x] 8. Tests (req 6)
- [x] 9. `flutter analyze`, `flutter test`

## Notes for the author
- `guest_wait` has `pivot` x 0.35: the frames show him left of centre (feet at x 0.35 of the frame, tail to the right). With the frame centred on x 0.515 his head covered the right edge of the Dragon's face box (x 0.451-0.47); standing on his feet it clears both faces.
- `stump_props` are measured on the painting (candle base x 0.510 y 0.551, height 0.045; pumpkins bottom x 0.4675 / 0.548, y 0.548 / 0.551, height 0.033). The suggested values (candle y 0.513, height 0.065; pumpkins x 0.479 / 0.537, y 0.49, size 0.035) would have put the code props above the painted ones. Nudge in `crossroads.json`.
- The Dragon's answer aims its tail at his face rectangle (`faces.dragon`), so the tip lands on his face on every screen shape. The rule bubbles are unchanged.
