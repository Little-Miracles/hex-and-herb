# Design

## Pause
- `lib/game/pause_controller.dart`: `PauseController` (singleton
  `ChangeNotifier`), `PauseCountdown` (pure remaining-time logic),
  `PausableTimer` (drop-in `Timer`, registers itself, pauses with the game).
- Freezing: `TickerMode(enabled: false)` around the app plus a huge
  `timeDilation` while paused. A muted ticker alone would jump ahead on
  resume (its clock keeps running); the dilation freezes that clock.
- Audio: `AudioService.pauseAll/resumeAll` (voices share its one player).
- `lib/widgets/pause_host.dart` is used from `MaterialApp.builder`: veil,
  resume button, lifecycle observer. `PauseButton` sits in `TopBar`.
- Every `Timer(...)` / `Timer.periodic(...)` in `lib/` is `PausableTimer`.

## Place
- `lib/game/place_store.dart`: `PlaceStore` with `Place(route, args)`. Args
  are small JSON maps; `encode`/`decode` are pure. Inert until `load()`
  (main calls it), so widget tests are unaffected.
- `Place.save` is called by each scene on open and from the step listeners.
- Title: Continue pushes crossroads, then the saved route.

## Visits
- `lib/game/visit_store.dart`: counters with a memory cache and prefs
  write-through; inert until `load()`. `VisitStore.lineIndex(n, length)`
  picks list lines in order (`(n - 1) % length`).
- Revisit texts are optional top-level lists in the two JSON files and are
  read by `YagaKitchenConfig.revisit` / `LabConfig.revisit`.
- Wizard road: `WizardRoadArgs.startAtDoor` is set from `wizard_road_trips`.
## Checkpoints (2 December)
- `lib/data/session_flag.dart`: `open()`, `close()`, `isOpen()` on `SharedPreferences` (best effort); `checkedThisLaunch` makes the title ask once per start. `title_screen.dart` opens the mark on Play and Continue and asks the two questions; `leaveGame` (`main.dart`) and `TheEndScreen.initState` close it.
- Tests: three in `title_screen_test.dart` (Play with a saved run, an interrupted run, a run left by the door); `test/data/session_flag_test.dart` (the mark, the exit door); `the_end_test.dart` (the last scene).
