# Design: guest-card-and-voices

| Area | File |
|---|---|
| Frame lists, geometry (window, card, waiting, stump props), ping-pong index | `lib/data/guest_layout.dart` |
| Guest card data | `assets/data/guests.json`, `lib/data/guest_data.dart` |
| Guest card widget | `lib/widgets/guest_card.dart` |
| Window, frames, card slide, waiting | `lib/widgets/guest_stage.dart` |
| Candle and small pumpkins on the stump | `lib/widgets/stump_props.dart`, `stump_props` in `crossroads.json` |
| Story order | `lib/screens/crossroads_screen.dart` |
| Voices (start + loop, lineSounds) | `lib/game/voice_service.dart`, `lib/game/audio_service.dart` (`playThenLoop`), `assets/data/dialogue.json` |
| Bubbles pass the line key, tail-tip test key | `lib/widgets/story_bubble.dart` |

## Frames
`kVodyanoyTurnFrames` = `vodyanoy_turn_01..40`. In the window: rise on frame 01 (0.7 s), then a 5 s controller picks frame `floor(t * 40)`. After it the waiting loop takes over at frame 40. `waitFrameIndex(tick)` is a pure ping-pong over frames 33..40 (period 14). The same loop is used at the waiting place. The drops are in the frames, so the code-made drops and the code shake are no longer used for him. A frame that fails to load falls back to `vodyanoy_shiver`. The frame aspect is 562 / 640.

## Card
`GuestGeometry.card` gives the rectangle: `cardSide` per layout in `guest_window` (`right` for landscape layouts, `below` for portrait ones). On portrait layouts the guest is smaller and higher inside the window to leave room below. The card content is scaled down (never cut) when a translation is long. While his bubble is on screen the card rectangle is an `avoid` rect for the bubble layout.

## Story order
`openWindow` (frames) -> `showCard` -> Vodyanoy's bubble -> `closeAndWait` (card fades with the window) -> Dragon's bubble -> journal task.

## Voices
`VoiceDef{start, loop}`. `speak(speaker, audio, lineKey:)`: a `lineSounds` entry for the line wins; otherwise the speaker's voice. With a loop the backend plays the start clip and, on the same player, switches to the loop at 0.5 volume when the clip ends. `stop(speaker)` always stops a looping voice; a short clip without loop is left to end as before. Tapping to finish typing keeps the loop (the bubble is still on screen).

## Stump props
Drawn in code above the waiting guest: a candle box with the shared `WickFlame`, two small glowing jack-o'-lanterns. Anchors and sizes are data.
