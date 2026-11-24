# Design: the crossroads turns the player away from a road already done

## What I read before designing

| Existing piece | Fact used |
|---|---|
| `crossroadsTicks(ArtifactsState)` | `star` = `magician_part` collected, `herbs` = `herbal_base` collected. Stays filled after the part goes into the brew. |
| `CrossroadsScreen._onSignTap` | Calls `PathChoice.tap(id)`. Phase must be `waiting` to act; otherwise the tap is ignored. |
| `PathClipPlayer` + `decodableFrames` | Road clips are drawn by `PathClipPlayer` in the screen's top `Stack`, `BoxFit.cover`, fade 0.3 s in and out. A missing frame is skipped by `decodableFrames` (probe injectable via `frameProbe`). |
| `_sayText(speaker, text, anchor:)` + `_faceAnchor(size, 'dragon'/'keeper')` | The crossroads bubble style, tail on the keeper's face. Speakers `dragon_road` and `keeper_road` (Keeper = Leshy). |
| `AudioService.playOnce` | One shared player. Another sound (including a bubble's voice) replaces the one playing. |
| `StoryData` + `assets/data/crossroads_story.json` | Holds the crossroads lines (`dialogue`) and is loaded once. |

## Pure decision: `lib/game/revisit_decision.dart`

```dart
enum RevisitOutcome { open, refuseOne, refuseAll }

RevisitOutcome decideRevisit({
  required bool wizardDone,
  required bool yagaDone,
  required String road, // PathChoice.wizard / PathChoice.yaga / anything else
});
```

- `road` is not done (or is not a road, e.g. the centre pumpkin) → `open`.
- `road` is done and the other road is not → `refuseOne`.
- `road` is done and the other road is done → `refuseAll`.

No state, no UI, no satchel access: a refusal cannot change points or items.

## Config: `lib/data/revisit_config.dart`

`RevisitConfig.fromJson` reads the `revisit` block of `crossroads_story.json`:

```json
"revisit": {
  "fps": 6,
  "shake_ms": 450,
  "sounds": { "one": "assets/audio/drop_ripple.mp3", "all": "assets/audio/chop.mp3" },
  "keepers": {
    "path_wizard": { "who": "dragon", "dir": "assets/images/crossroads", "prefix": "dragon_scold", "count": 34 },
    "path_yaga":   { "who": "keeper", "dir": "assets/images/crossroads", "prefix": "leshy_laugh",  "count": 34 }
  }
}
```

Missing numbers fall back to 34 frames and 6 fps. The three lines are
`dialogue.revisit_wizard`, `revisit_yaga`, `revisit_all`, read with
`StoryData.line`. `StoryData` parses the block and exposes `revisit`.
`frames(road)` = `numberedFrames(dir, prefix, count)`.

## Screen flow (`crossroads_screen.dart`)

In `_onSignTap(id)`, before `_paths.tap(id)`:

1. `if (_revisitBusy) return;` (R4.1).
2. If `_paths.phase == PathPhase.waiting` and `id` is a road,
   `decideRevisit(...)` with `crossroadsTicks(_satchel)`. If not `open`,
   call `_refuse(id, outcome)` and return. Otherwise the code runs as today.

`_refuse`:

1. `_revisitBusy = true`; load `StoryData`; play the sound (`one` or `all`) when
   the sound is on.
2. `decodableFrames(frames, probe: widget.frameProbe)`.
3. Frames ok: set `_revisitFrames`, `_hideOverlays = true` and draw a second
   `PathClipPlayer` right after the road clip's slot, so it has the same layer,
   size and fit. Frames missing: shake the tapped sign (`SignShake`, one short
   `AnimationController`), no clip.
4. Start the bubble with `_sayText` (dragon: `dragon_road` with the Dragon's
   face anchor; Leshy: `keeper_road` with the Keeper's face anchor).
5. Wait for the clip end (a `Completer` completed by `PathClipPlayer.onFinished`,
   and by `dispose`) and for the bubble to close. Then clear the clip,
   `_hideOverlays = false`, `_revisitBusy = false`.

Ambient life stays paused while the keeper clip runs (`clipPlaying` also checks
`_revisitFrames`).

### The sound and the bubble's voice

`AudioService` has one player, so a bubble's voice would cut the drop or the
chop at once. The refusal bubble is therefore silent: its `BubbleEntry.speaker`
is null (voice is keyed on it), while the anchor, colour and tail are those of
the keeper. The sound effect plays to its end.

### Testing hook

`CrossroadsScreen` gets `@visibleForTesting onSound` (asset path), called when
a refusal sound is played with the sound on. Tests read it instead of the
audio device.

## Edge notes

- During the finale brew the signs are released between lines, so a tap on a
  done road shows `revisit_all` there. The brew layer is hidden while the clip
  runs and comes back after (as for road clips). Warmth, points and items are
  not touched.
- If a done road also carries the "shortcut" glow (a road that was left
  unfinished but whose part was then collected), the refusal wins: the road is
  done.
- `Continue` from the title uses `_continueInto`, not the sign tap, and is not
  affected.

## Changes to existing code

- `crossroads_screen.dart`: the tap hook, `_refuse`, state fields, the second
  clip layer, the shake wrapper, `onSound`.
- `story_data.dart`: parses and exposes `revisit`.
- `crossroads_story.json`: three lines and the `revisit` block.
- New: `revisit_decision.dart`, `revisit_config.dart`, `sign_shake.dart`.

## Tests

- `test/game/revisit_decision_test.dart`: table and property test over all
  (wizardDone, yagaDone, road) combinations; a refusal leaves a satchel and a
  score object unchanged.
- `test/screens/crossroads_revisit_test.dart`: both widget tests of R8.
