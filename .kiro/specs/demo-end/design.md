# Design: demo-end

- `lib/game/treasure_vault.dart`: `TreasureVault.load()` and
  `fillOnce(taken)`. Key `treasure_vault_v1`; the key's presence means
  "written", so an empty first run is not filled later.
- `lib/data/replay_mode.dart`: `ReplayMode.isOn()` / `set(on)`, key
  `demo_replay`. Neither key is in `resetSavedProgress()` / `resetAll()`.
- `lib/screens/the_end_screen.dart`: `initState` calls `DemoDone.mark()` and
  `TreasureVault.fillOnce(AcademyCardsStore.instance.taken)`.
- `lib/game/academy_cards.dart`: `canTakeCard(..., {shopClosed})` is the one
  place of the shop rule. `AcademyReturnScreen._canTake` is the only caller
  (`_take`, `_nothingAffordable`, the card table).
- `lib/screens/title_screen.dart`: `_afterDemo` (line, `BevelButton`, quiet
  `TextButton`). "Replay the demo": `resetAll()`, `StarBank.keep(0)`,
  `ReplayMode.set(true)`, then `_onPlay()`.
- `lib/screens/academy_return_screen.dart`:
  - `treasuresOnly`: phase `treasures`, the first frame of the library, the
    plate opens at once; it reuses the save and print code of the screen.
  - `replay` / `vault` (tests override the stores). In a replay: `shop_closed`
    line, `CardTable(shopClosed, owned)`, the plate shows the vault, no star
    line, `StarBank` is not written.
- `lib/widgets/academy/card_table.dart`: with `shopClosed` all cards stay in
  the fan, owned cards get an "Owned ✓" tag, others are dimmed, no take
  button, no "My cards" stack.
- `lib/widgets/academy/treasures_plate.dart`: `onBackToTitle` (one button
  instead of question and Finish) and `showStars`.
- 2 Dec: `ReplayMode.on` is a `ValueNotifier` read in `main.dart`; `ScoreCounter` draws the grey number with "demo". The Academy scroll appends `replay_note` (`academy_texts.json`). Test: `test/widgets/score_counter_demo_test.dart`.
