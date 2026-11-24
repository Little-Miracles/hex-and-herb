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
- [x] 15. Full test suite run — 24 November (Kiro): the first run hung (a failed lab test left the voice chain in its dead fake clock); fixed in the test rig; then 799 passed, 30 skipped, 33 failed; tests updated to the new behaviour

## Part C — 24 November, by Claude (by hand, after the author's playthrough videos)

- [x] 16. 25 picture items in three groups (fruit bowl with back/front props, honey row with two skull traps, mantel bottles); new `wrong_*` lines
- [x] 17. Talk order: `ask_recipe` → apprentice (camera to the skeleton) → `two_halves` → `table_ask_2` → book; after the third find: his remark, `table_ask`, then the telescope task
- [x] 18. A right find wipes the soot; clean wave `wizard_wave_01..25`, forward and back, 12 fps
- [x] 19. Blasts: first `wizard_sooty_read_*` (loops), second `wizard_sooty_smoke_*` (once)
- [x] 20. Close-ups: task on a parchment card at the bottom (`ViewTaskCard`)
- [x] 21. Stones: `stones_lost` first, then the chase; `StoneMove` peek / chase / dance; caught on pointer down; `stones_give` rewritten; `_stonesDone` once; a missed stone −1
- [x] 22. Full vial not drawn on the table; the door at his finger grey and not tappable while he talks
- [x] 23. Camera: a planned way back is dropped when the player moves the view (`_camGen`, `_playerMoved`)
- [x] 24. Tests updated to Part B and C (Kiro, 24 Nov); one open bug left failing on purpose: the empty vial's rect overlaps the fruit bowl (`finale_config_test`)
