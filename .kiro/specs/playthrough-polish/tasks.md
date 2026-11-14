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

## Open findings (not fixed, by the review rule)
- [ ] F1. `lib/game/journal_state.dart:92`: the class comment says "the score only ever goes up"; it can now go down.
- [ ] F2. `lib/game/journal_state.dart:67-68` and `:205`: comments say a penalty "the score could not pay" stops at 0; `record` no longer clamps, so the text is stale.
- [ ] F3. `lib/game/yaga_kitchen.dart:4`: comment says the score "never goes below 0".
- [ ] F4. `test/widgets/yaga_spell_cards_test.dart:136`: test "points never go below 0" passes only because its fake ledger clamps; the real `JournalState` does not. The name and the fake no longer match the game.
- [ ] F5. `lib/game/journal_state.dart` (`deduct`, ~line 214): `deduct` changes the score but writes no entry, so "score equals the sum of the entries" holds only for `record`/`complete`. Check that this is wanted.
- [ ] F6. `lib/widgets/storeroom_window.dart:160-175`: the +5/−5 rule lives in the widget, not in `StoreroomState`, so only a widget test can guard it.
- [ ] F7. Asset budget hook: `yaga_hut_inside.webp` 172 KB, `hut_front_spare.webp` 196 KB, `wizard_lab_inside.webp` 162 KB exceed 150 KB (not changed in this polish).
