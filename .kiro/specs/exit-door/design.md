# Design: exit-door
- `lib/widgets/exit_door.dart`: `GameExitButton` (code-drawn door, `_DoorPainter`, lit from the top left) and `ExitVeil` (keys `exit_veil`, `exit_save`, `exit_discard`, `exit_stay`). The name `ExitDoorButton` already belongs to the scene door in `exit_question.dart`, hence `GameExitButton`.
- `PauseController.askExit()` pauses and sets `exitAsked`; `resume()` clears it. `PauseHost` shows `ExitVeil` instead of the resume button while `exitAsked`.
- `main.dart`: `appNavigator` (the app's navigator key) and `leaveGame(keepProgress)`: stop the effect layer, `resetAll` if not kept, then the title with the stack cleared.
- `top_bar.dart`: each half is a `Flexible` (left 46, right 54) with a `FittedBox(scaleDown)`, so at 360 px the buttons shrink a little instead of overflowing by 31 px; wider screens are unchanged.
- Tests: `test/widgets/exit_door_test.dart` (door in the bar, ask and stay, save, erase, plain pause; bar and question fit at 320 x 640, 390 x 844, 844 x 390).
- 2 Dec: `ExitQuestion` buttons are `Flexible` + `FittedBox(scaleDown)` (a test caught a 442 px overflow). `leaveGame` calls `SessionFlag.close()`; test in `test/data/session_flag_test.dart`.
