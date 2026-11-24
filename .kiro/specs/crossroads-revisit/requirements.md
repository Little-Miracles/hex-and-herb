# Requirements: the crossroads turns the player away from a road already done

## Introduction

The goal line at the crossroads shows two ticks: herbs (Baba Yaga done) and star
(the Wizard done). Today a tap on a road whose tick is filled starts that road
again. Instead, the keeper of the road turns the player away: the Dragon guards
the road to the Wizard (left sign), the Leshy (the Forest Keeper) guards the road
to Baba Yaga (right sign).

"Done" comes from the existing `crossroadsTicks(ArtifactsState)`
(`lib/game/finale/crossroads_ticks.dart`): Wizard road done = `star`
(`magician_part` collected), Yaga road done = `herbs` (`herbal_base` collected).
No new flag.

## Requirements

### Requirement 1: A road that is not done behaves as today
1. A tap on a road that is not done starts the light path, the clip and the
   route exactly as before, including the shortcut back to the ropes / the star
   space and the Yaga hut shortcut.
2. The centre pumpkin works as before.

### Requirement 2: One road done, the player taps that same road
1. The road does not open: no light path, no road clip, no navigation.
2. The sound `assets/audio/drop_ripple.mp3` plays, only when the sound is on.
3. The keeper's clip plays full screen over the crossroads picture, in the same
   layer, size and fit as the road clips (`PathClipPlayer`):
   - Wizard road: Dragon clip `dragon_scold_01..34.webp`.
   - Yaga road: Leshy clip `leshy_laugh_01..34.webp`.
4. At the same time the keeper says one line in a crossroads speech bubble,
   pointing at the keeper:
   - `revisit_wizard`: "Whoa, apprentice! You have already been to the Wizard — your path is the other way."
   - `revisit_yaga`: "Lost your way, friend? Baba Yaga has already helped you. Try the other path."
5. After the clip the normal crossroads picture shows again and the choice stays open.

### Requirement 3: Both roads done, the player taps either road
1. The road does not open.
2. The sound `assets/audio/chop.mp3` plays instead of the drop (sound on only).
3. The same keeper clip as in R2.3 plays (Dragon for the Wizard road, Leshy for the Yaga road).
4. The line `revisit_all`: "Friend, you already have everything! Go back there and you will lose your points and your tinctures — and the book will never be made. Stay here."
5. This is only a fairy-tale warning. No points are deducted, nothing leaves the
   satchel, the journal and the book are not touched.

### Requirement 4: No stacking
1. While a keeper clip or line is running, any further tap on a sign is ignored
   (no second clip, sound or bubble).
2. When it is over, the signs work again: a done road refuses again, an undone
   road and the centre pumpkin work as today.
3. A tap while the choice is not open (story playing, helpers talking) is
   ignored as today and does not trigger a refusal.

### Requirement 5: Missing frames
1. If the clip frames cannot be decoded (`decodableFrames`), the clip is skipped:
   the sound and the line still play, and the tapped sign shakes briefly.
2. Nothing crashes and no placeholder flashes.

### Requirement 6: Data, not code
1. The three lines, the clip folder, file prefix, frame count and fps for each
   keeper, and the two sound files are in `assets/data/crossroads_story.json`
   (English only), next to the other crossroads lines. Defaults: 34 frames, 6 fps.
2. No translation files. The lines are translated online like every other text.

### Requirement 7: Guard rails
1. The Wizard laboratory, Baba Yaga's hut and the roads are not changed.
2. Points, journal, satchel and finale logic are not touched.
3. The debug jump "at the crossroads, paths open" keeps working.
4. `flutter analyze lib` stays clean.

### Requirement 8: Tests
1. Unit test of the pure decision (wizardDone, yagaDone, tapped road) → open /
   refuse with drop and one-road line / refuse with chop and all line, plus a
   property test over all combinations: an undone road is never refused, a done
   road is never opened, points and satchel never change on a refusal.
2. Widget test: with `magician_part` collected, a tap on the Wizard sign does not
   navigate, plays the Dragon clip (or the fallback) and shows `revisit_wizard`;
   a second tap during it is ignored.
3. Widget test: with both parts collected, a tap on the Yaga sign shows
   `revisit_all`; score and satchel are the same before and after.
