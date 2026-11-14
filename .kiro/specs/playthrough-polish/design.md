# Design: playthrough-polish

## Decision: points are provisional
Every number here (+20 start, +5/−5 packing, −1 mistakes) is data (`journal.json`, `storeroom.json → points`) or a named constant, so it can be rebalanced without code changes once the whole game is assembled. The rule is fixed (every action pays or costs, the score may go below 0); the amounts are not.

## Data (`assets/data/`)
`academy_texts.json` (locked_pages), `journal.json` (academy_trust, pack_satchel, score_label "Total stars tonight", forest_walk and crossroads_reached = 0), `storeroom.json` (notes, points, ready question, read_label, Scroll I / II), `artifacts.json` (scroll_2), `crossroads_story.json` (arrival lines, satchel and spell hints, scroll_2 text), `dialogue.json` (line sounds), `yaga_kitchen.json` (heightFraction 0.62), `scenes/yaga_road.json` (hut spell order).

## Logic (`lib/game/`, `lib/data/`, no widgets)
- `journal_state.dart`: `record`/`deduct` no longer clamp at 0. `deduct` changes the score without writing an entry; only `record`/`complete` write entries.
- `storeroom_state.dart`: `note`, `lastAddedId`, ready texts, `pointsNeeded`/`pointsUseless`, `goRequest`, `readyDeclined`; `isCorrect` = every needed id inside.
- `hut_guide_layout.dart`: `chooseGuideSide(map, cfg, hits, {door})` adds 1e12 to the cost of a side whose sprite overlaps the door.
- `academy_texts.dart` (`lockedPage(tab)`), `story_data.dart` (`scroll2Heading/Lines`, `scrollText(id)`), `frame_cache.dart` (sleeve picture constants).

## Screens and widgets
- `academy_screen.dart`: Continue / "Yes" exits, `popUntil` closing every popup. `intro_screen.dart`: `_NightRingsPainter`, `_WithSleeves`, satchel glow and picks. `yaga_hut_screen.dart`: door passed to `chooseGuideSide`, strip at the bottom on narrow screens. `title_screen.dart`: debug jump to the hut.
- `book_overlay.dart`, `journal_page.dart` (`_OpenTaskRow`), `artifacts_page.dart` (satchel scrolls), `storeroom_window.dart` (points rule at the tap, note, ready question, Read), `top_bar.dart`.
- New: `satchel_button.dart`, `satchel_pick.dart`, `scroll_text.dart`; pictures `hands_book_sleeves.webp`, `hands_candle_sleeves.webp` (3 KB each).

## Known design limits
- The packing points are paid in `storeroom_window.dart` (the widget), not in `StoreroomState`. The new property test mirrors that rule on the state and the journal; it cannot catch a change made only in the widget.
