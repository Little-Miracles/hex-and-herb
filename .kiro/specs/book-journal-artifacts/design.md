# Design: book-journal-artifacts

| Area | File |
|---|---|
| Containers, items, big artifacts | `assets/data/artifacts.json` |
| Journal entries, points, score label | `assets/data/journal.json` |
| "forgot the words" line | `assets/data/crossroads_story.json` (`forgot_words`) |
| Speaker anchor for that bubble | `assets/data/scenes/intro_speakers.json` (`player_spell`) |
| Artifacts logic (pure Dart) | `lib/game/artifacts_state.dart` |
| Journal logic (pure Dart) | `lib/game/journal_state.dart` |
| Debug reset | `lib/data/progress_reset.dart`, `lib/main.dart` |
| Artifacts page | `lib/widgets/artifacts_page.dart` |
| Tonight page | `lib/widgets/journal_page.dart` |
| Floating points | `lib/widgets/points_float.dart` (inside `BookButton`) |
| Scroll button and panel | `lib/widgets/spell_help.dart` |
| Flame | `lib/widgets/flame.dart`, `candle_timer.dart` |
| Awards and help triggers | `lib/screens/intro_screen.dart` |

## Artifacts data model

```json
{ "gather_line": "...",
  "containers": [ { "id", "label", "image", "items": [ { "id", "label", "image", "collected", "gather", "action"? } ] } ],
  "big_artifacts": [ { "id", "label", "image", "collected", "action"? } ] }
```

`ArtifactsState` (renamed from `SatchelState`) holds `ArtifactContainer`s and `BigArtifact`s. Ids are unique across all of them. `collect(id)` is idempotent. An item is *carried* when it is collected and not consumed; `consume(containerId, itemId)` and `consumeAll(containerId)` are the only ways to take items out. `allGathered` / `canContinue` keep the Academy rule. Collected and consumed ids are saved under `artifacts_progress`.

## Artifacts page

Root view: wrapped cards, one per container and one per collected big artifact. Tapping a container shows a back arrow, its label and its carried items (check marks while gathering). An item whose `action` is `spell_text` opens the spell lines. While the Academy gathers, the container holding the `gather` items is also drawn big as the stage with the loose items next to it (same fly-in as before).

## Journal

`journal.json` lists the possible entries: `id`, `text`, optional `done_text`, `points` (by attempt: index 0 first try, the last value for every later try). `JournalState.open(id)` adds an open task (no points). `complete(id, attempt)` adds or finishes an entry once, adds its points to the score and sets `lastAward`. Scores are never negative, so the score never goes down. Saved under `journal_progress`; loaded in `main()`.

| Entry | Trigger in `IntroScreen` |
|---|---|
| `forest_walk` | after the 5 s darkness step |
| `crossroads_reached` | after the ripples |
| `spell` (open) | the candle is tapped |
| `spell` (done) | the last line is tapped; `attempt = game.attempt` |

## Points float

`PointsFloat` sits over the book button (inside `BookButton`, so every screen with the book has it). It listens to `JournalState.lastAward` and rises and fades a "+N" over 1.8 s. It ignores taps.

## Spell help

`SpellScrollButton` is a round parchment button (56 px) with a pulse. `SpellScrollPanel` is a parchment panel in the upper half with the 5 lines (`SpellLineText`, so translations show small underneath) and a ✕. Neither touches the candle ticker.

`IntroScreen` counts wrong taps in a row (reset by a correct tap and on restart). At 2 it shows `forgot_words` from the `player_spell` anchor and starts the pulse; tapping the scroll button stops the pulse.

## Flame

Three layers (orange, yellow, pale core), a wide faint halo and a tighter brighter one, two uneven flicker waves. `CandleTimer` draws it at 26% of the candle size (was 17%).

## Development mode

`main()` calls `resetSavedProgress()` when `kDebugMode`, before anything loads. It removes the Academy flag, `artifacts_progress` and `journal_progress`. Language and sound settings stay.
