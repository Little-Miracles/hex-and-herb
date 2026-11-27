# Tasks: playthrough-polish
All done by hand by Claude and tested by the author after each step (14–15 Nov). "Manual" means no automated test exists; the author's playthrough covers it.

- [x] 1. Locked book pages (req 1). `academy_texts.dart`, `book_overlay.dart`, `journal_page.dart`. Test: `test/widgets/play/herbarium_page_test.dart` ("before the Water Spirit's…", "Find them" closes the book), `test/finale/book_finale_test.dart`.
- [x] 2. Starting stars, score below 0 (req 2). `journal_state.dart`, `journal.json`. Tests: `test/game/journal_record_test.dart`, `test/finale/journal_feedback_test.dart` ("a penalty at 0 is taken in full"), `test/game/journal_state_prop_test.dart` (real journal.json; property: score may go below 0 and equals the sum of the entries).
- [x] 3. Packing rules (req 3). `storeroom_state.dart`, `storeroom_window.dart`, `storeroom.json`. Tests: `test/widgets/storeroom_window_test.dart`, `test/game/storeroom_state_prop_test.dart` (properties: `isCorrect` exactly when every needed id is inside; journal sum equals score, needed +5/−5, useless −5/0).
- [x] 4. First task highlight (req 4). `journal_page.dart` (`_OpenTaskRow`). Manual; `test/game/journal_record_test.dart` covers the task data.
- [x] 5. "Ready?" and the two exits (req 5). `storeroom_window.dart`, `academy_screen.dart`. Tests: `test/widgets/storeroom_window_test.dart` ("a packed satchel asks ready?"), `test/widgets/book_close_all_test.dart`.
- [x] 6. Scroll I / Scroll II and reading (req 6). `story_data.dart`, `scroll_text.dart`, `artifacts_page.dart`, `artifacts.json`. Test: `test/widgets/play/herbarium_page_test.dart` (book tabs) only; reading is manual.
- [x] 7. Satchel in the top bar (req 7). `satchel_button.dart`, `top_bar.dart`. Manual.
- [x] 8. Dark crossroads, candle, spell from the satchel (req 8). `intro_screen.dart`, `satchel_pick.dart`, `crossroads_story.json`. Test: `test/widgets/satchel_pick_test.dart`; night rings and timings are manual.
- [x] 9. Sleeves (req 9). `intro_screen.dart` (`_WithSleeves`), `frame_cache.dart`, two new webp files. Manual (checked by snapshot).
- [x] 10. Baba Yaga's size, door, phone strip (req 10). `hut_guide_layout.dart`, `yaga_hut_screen.dart`, `yaga_kitchen.json`. Tests: `test/widgets/hut_exit_flow_test.dart`, `test/game/hut_guide_layout_prop_test.dart` (property: the side that does not cover the door is chosen).
- [x] 11. Hut spell order (req 11). `scenes/yaga_road.json`. Test: `test/widgets/yaga_spell_cards_test.dart`, `test/data/yaga_road_config_prop_test.dart`.
- [x] 12. Points marked provisional (req 12). `devpost/build-log.md`, this spec.
- [x] 13. Review checks (15 Nov). `flutter analyze` clean; hooks "No secrets, no Russian": clean; no new widget import in `lib/game` or `lib/data`; four property tests added.

## Open findings (closed 27 Nov by Kiro)
- [x] F1. `lib/game/journal_state.dart:92`: the class comment said "the score only ever goes up". Fixed: it now says the score goes up and down and may go below 0.
- [x] F2. `lib/game/journal_state.dart:67-68` and `:205`: the stale "stops at 0" comments are rewritten (only the tests' fake ledgers stop at 0). Same fix in the `PointsLedger.deduct` comment, `lib/game/rope_round.dart:20`.
- [x] F3. `lib/game/yaga_kitchen.dart:4`: fixed, the comment says the real journal may go below 0.
- [x] F4. `test/widgets/yaga_spell_cards_test.dart:136`: the test is now "each wrong card costs exactly 1; the right card still works" and starts with 10 points, so the clamp of the fake never decides it; `test/helpers/memory_ledger.dart` says that the fake stops at 0 and the real journal does not.
- [x] F5. `deduct` writing no entry is wanted: small-game mistakes (a wrong rope, a missed cauldron) show only the floating "-N", the book lists the events. The "sum of the entries" property is stated for `record`/`complete` only, as its test does.
- [x] F6. Kept in the widget on purpose: the entry needs the item label and the giggle sound of the window; the amounts come from `storeroom.json` and their symmetry is now checked from the data in `test/game/points_balance_test.dart`.
- [x] F7. Pictures over 150 KB accepted: `yaga_hut_inside.webp` (172 KB) and `wizard_lab_inside.webp` (162 KB) are backdrops, so the 400 KB background budget applies; `hut_front_spare.webp` (196 KB) is the author's spare art, not used by the game, left for her to keep or delete.
