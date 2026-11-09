# Design: rules-and-first-guest

| Area | File |
|---|---|
| Voice mapping (data) | `assets/data/dialogue.json` -> `voices` |
| Voice logic (one at a time, sound toggle) | `lib/game/voice_service.dart` |
| Quiet one-shot playback | `lib/game/audio_service.dart` (`playOnce(volume:)`) |
| Bubbles call the voice | `lib/widgets/story_bubble.dart` (`BubbleEntry.speaker`) |
| Rules and guest lines | `assets/data/crossroads_story.json` |
| Speaker anchors on the crossroads | `assets/data/scenes/intro_speakers.json` (`dragon_road`, `keeper_road`) |
| Mist, window, waiting place, path glows (data) | `assets/data/scenes/crossroads.json` (`guest`, `pathglow` items) |
| Guest placement data and pure geometry | `lib/data/guest_layout.dart` |
| Story flow | `lib/screens/crossroads_screen.dart` |
| Code-drawn effects (mist, whirlpool, droplets, glow) | `lib/widgets/guest_effects.dart` |
| Vodyanoy window and turn | `lib/widgets/vodyanoy_window.dart` |
| Waiting Vodyanoy | `lib/widgets/waiting_guest.dart` |
| Journal entry and "+" | `assets/data/journal.json`, `lib/game/journal_state.dart`, `lib/widgets/points_float.dart` |
| Debug shortcut | `lib/screens/title_screen.dart` (debug only) |

## Voices
`VoiceService` reads `voices` from `dialogue.json`. `speak(speaker, audio)` does nothing when sound is off or the speaker has no voice; otherwise it stops the current voice, then plays the new one once. A sequence token makes a late `speak` lose against a newer one, so two voices never run together. A bubble calls `speak` once when its first page starts typing and `stop(speaker)` when it is finished. The real backend is the single player in `AudioService`, which already replaces whatever plays. `DialogueService` now ignores non-text values (the `voices` object).

## Scene 4 and 5 flow
`CrossroadsScreen` runs the story after the pull-back: eight rule bubbles, the distant sound and mist, the Keeper's line, the window with Vodyanoy, his line, the Dragon's line, the window closing and the guest flying to the waiting place, then `JournalState.open('guest_vodyanoy', announce: true)`. A `Set`-based guard in the journal makes the entry unique. If the journal already has the entry, the guest simply waits at his place and the story is not repeated.

## Vodyanoy turn
One 1.2 s controller. The scale of X goes 1 -> 0 -> 1 four times along the sequence: front (ask), edge, side mirrored, edge, side, edge, front (ask). It ends on `vodyanoy_shiver` with a small fast sine shake. Droplets are painted by a `CustomPainter` (at most 14 circles).

## Placement
Fractions of the square backdrop through `CoverMapper`, like the signs. The window is a fraction of the screen height with an aspect and a width cap per layout. The waiting place is checked by a widget test against the Dragon and Keeper rectangles.
