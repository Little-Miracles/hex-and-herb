# Tasks: wizard-lab-play

No commits in this task (author's instruction). Run only the tests of the part while working; the full suite once at the end.

- [x] 1. Data: spots, twin, texts, telescope rules in `finale_lab.json` and `finale_config.dart`
- [x] 2. Logic: `LabGame` penalty and sooty; `TelescopeRound`; `LabFindHint`
- [x] 3. Widgets: `LabSpots`, `HoneyTwinArt`, blast effect, telescope timer ring and arrows
- [x] 4. Screen: spots instead of strip, chip placement, hint, explosion, sooty Wizard, telescope round
- [x] 5. Tests: logic, two property tests, widget test; update old table tests
- [x] 6. Report `devpost/lab_play_2026-11-20.md`

## Part B — 23 November, by Claude (by hand, after the author's playthrough video of 22 Nov)

- [x] 7. Conversation first: `ask_recipe` → apprentice line from the hands → `yaga_done` / `yaga_not` → `table_ask`; the task note appears only after the Wizard has spoken
- [x] 8. Book on the left table glows (`table_book`) → page "The Wizard's half" (three pictures + Find); saved as `book` in lab state
- [x] 9. Groups of look-alikes (`LabItemDef.group`, `LabConfig.groups`): fruit lemon/lime/orange, honey/skull-lid honey/maple syrup, flaxseed/olive oil; camera only to the first group; the Wizard waves on a right pick when visible
- [x] 10. `LensWipe` (four circles) before the telescope rings; saved as `lens`
- [x] 11. `StoneCatch`: three pumpkins, a crystal above each, +1 catch / −1 after four missed hops; pouch in the hands → satchel (`magician_stones`)
- [x] 12. The Wizard points to the door (`wizard_point_*` frames from the author's video); the blue door flies to his fingertip; revisit shows it at once
- [x] 13. `SteadyTap` + pointer listener in `LabSpots`: a click drifting 1–3 px is still a tap (mouse-gesture test)
- [x] 14. Golden ‹ › pan arrows in the lab and in Baba Yaga's hut; no automatic camera sway
- [ ] 15. Full test suite run — 24 November
