# Bugfix Requirements Document

## Introduction

After testing the Academy screen, five concrete defects were found in how the
Academy chimes music, the book-open effect, the Continue button, the book
overlay lifecycle, and the ribbon tabs behave. This bugfix corrects those five
issues. Everything else — the book drawing, colours, fonts, and all
player-facing texts — must stay exactly as it is now, and `flutter analyze`
must stay clean (Flutter 3.13.9 / Dart 3.1, Flutter web).

The affected files are:
- `lib/screens/academy_screen.dart`
- `lib/widgets/book_overlay.dart`
- `lib/widgets/book_button.dart`
- `lib/widgets/bevel_button.dart`
- `lib/game/audio_service.dart`
- `lib/data/academy_prefs.dart`

## Bug Analysis

### Current Behavior (Defect)

#### Music under the scroll text

1.1 WHEN the Academy screen starts the chimes THEN the system plays
`academy_chimes.mp3` via `AudioService.loop()` with `ReleaseMode.loop`, so the
34-second track repeats instead of playing once.

1.2 WHEN the typing of the scroll text finishes THEN `_onTypingFinished()`
calls `_stopSound()`, which stops the chimes immediately so the track never
plays to its natural end.

1.3 WHEN the music must stop early (Skip, Continue, or leaving the screen /
dispose) THEN the system stops the sound instantly, with no fade.

#### Magic effect when the book opens

1.4 WHEN the BookOverlay opens THEN the system shows no burst of sparkles and
no glow flash on the page.

#### Continue belongs to the Academy page, not the book

1.5 WHEN the player needs to continue THEN the Continue button lives inside
`BookOverlay` (below the book) and is delegated via `BookButton.onContinue`,
so it only exists while the book is open.

1.6 WHEN the player closes the book after opening it THEN the Continue button
disappears with the overlay, so the player cannot reread the scroll and still
press Continue.

1.7 WHEN the player returns to the Academy with `Academy_Completed_Flag` true
THEN Continue is not shown immediately on the Academy page (it is still tied to
the book overlay).

#### Ribbon tabs

1.8 WHEN a ribbon tab (`_RibbonTab` in `book_overlay.dart`) shows a translated
label that is wider than the tab THEN `TextOverflow.ellipsis` clips it (e.g.
a long Ukrainian "tonight" label is cut with an ellipsis).

### Expected Behavior (Correct)

#### Music under the scroll text

2.1 WHEN the Academy screen starts the chimes THEN the system SHALL play
`academy_chimes.mp3` exactly once using `ReleaseMode.release` (not looped),
still as a single sound with no overlap.

2.2 WHEN the typing of the scroll text finishes THEN the system SHALL NOT stop
the chimes; the music SHALL continue playing to its natural end while the book
flies and the player opens the book.

2.3 WHEN the music must stop early because of Skip, Continue, or leaving the
screen / dispose THEN the system SHALL fade the music out smoothly over 1.5
seconds and then stop, using a `fadeOut(Duration)` helper on `AudioService`
that steps the volume down over the given duration and then stops, keeping the
single-player no-overlap guarantee.

#### Magic effect when the book opens

2.4 WHEN the BookOverlay opens THEN the system SHALL play a short burst from the
centre of the book of about 16–20 small silver and ghostly blue-teal
stars/sparkles flying outward and fading within about 900 ms, plus a brief soft
glow flash on the page, implemented in code only with a `CustomPainter`, at most
20 items, with no new assets and no particle package.

#### Continue belongs to the Academy page, not the book

2.5 WHEN the player opens the book for the first time THEN the Continue button
SHALL appear as part of `AcademyScreen` (just below the scroll) and SHALL stay
on the Academy page from then on whether the book is open or closed, so the
player can close the book, reread the scroll, and still press Continue.

2.6 WHEN the book is open THEN the Continue button SHALL be visible above the
dim barrier, just below the book, and SHALL work from there.

2.7 WHEN the player returns to the Academy with `Academy_Completed_Flag` true
THEN the Continue button SHALL be visible immediately on the Academy page.

2.8 WHEN the player presses Continue THEN the system SHALL close the book if it
is open, save the `Academy_Completed_Flag`, fade the music out over 1.5 seconds,
and navigate to the intro route (`Routes.intro`).

2.9 WHEN the Continue button is rendered THEN it SHALL use the same widget as the
Play button (`BevelButton` — black, silver bevel, pulsing glow); when it first
appears it SHALL do a small wiggle (a few quick left-right shakes over about
400 ms) and SHALL repeat the wiggle every about 4 seconds until it is pressed.

#### The book lives separately

2.10 WHEN the player taps the corner book button THEN the system SHALL open the
book, and the ✕ SHALL close it; the book SHALL never close by itself and SHALL
never remove or hide the Continue button.

#### Ribbon tabs

2.11 WHEN a ribbon tab shows a translated label THEN the system SHALL remove the
ellipsis and grow the tab to fit the full label, and if a label is very long it
SHALL reduce the font slightly instead of clipping.

### Unchanged Behavior (Regression Prevention)

3.1 WHEN the book drawing, colours, or fonts are rendered THEN the system SHALL
CONTINUE TO draw them exactly as they are now.

3.2 WHEN any player-facing text (scroll, book pages, ribbon labels, button
words) is shown THEN the system SHALL CONTINUE TO use the author's texts
verbatim, unchanged.

3.3 WHEN the Skip control is used THEN the system SHALL CONTINUE TO skip the
scroll as it does now (with the music now fading out over 1.5 seconds per 2.3).

3.4 WHEN the scroll parchment and the book fly animation play THEN the system
SHALL CONTINUE TO run as they do now.

3.5 WHEN `AudioService` plays any other sound via `play()`, `loop()`, or
`stop()` outside the Academy chimes THEN the system SHALL CONTINUE TO behave as
it does now, as a single player with no overlap.

3.6 WHEN the corner book button opens and the ✕ closes the book THEN the system
SHALL CONTINUE TO show and hide the BookOverlay as it does now, aside from the
Continue button no longer living inside it.

3.7 WHEN `flutter analyze` is run THEN the system SHALL CONTINUE TO report no
errors.

## Bug Condition and Properties

**Definitions**
- **F**: the Academy screen / AudioService / BookOverlay behaviour before this fix.
- **F'**: the behaviour after this fix.

**Bug Condition**

```pascal
FUNCTION isBugCondition(X)
  INPUT: X of type AcademyInteraction
  OUTPUT: boolean

  RETURN X.event = ACADEMY_CHIMES_START            // 1.1 looped instead of once
      OR X.event = TYPING_FINISHED                 // 1.2 chimes stopped early
      OR X.event = MUSIC_STOP_EARLY                // 1.3 instant stop, no fade
      OR X.event = BOOK_OVERLAY_OPEN               // 1.4 no sparkle/glow effect
      OR X.event = CONTINUE_RENDER                 // 1.5-1.7 Continue tied to book
      OR X.event = RIBBON_TAB_RENDER_LONG_LABEL    // 1.8 label clipped by ellipsis
END FUNCTION
```

**Property: Fix Checking**

```pascal
FOR ALL X WHERE isBugCondition(X) DO
  result ← academyBehavior'(X)
  ASSERT
    (X.event = ACADEMY_CHIMES_START         => result.releaseMode = RELEASE AND result.loops = false) AND
    (X.event = TYPING_FINISHED              => result.musicStopped = false) AND
    (X.event = MUSIC_STOP_EARLY             => result.fadedOutOver = 1.5s AND result.thenStopped = true) AND
    (X.event = BOOK_OVERLAY_OPEN            => result.sparkleCount <= 20 AND result.glowFlash = true AND result.fadeWithinMs ~ 900) AND
    (X.event = CONTINUE_RENDER              => result.owner = ACADEMY_SCREEN AND result.persistsAcrossBookToggle = true) AND
    (X.event = RIBBON_TAB_RENDER_LONG_LABEL => result.ellipsis = false AND result.fitsFullLabel = true)
END FOR
```

**Property: Preservation Checking**

```pascal
FOR ALL X WHERE NOT isBugCondition(X) DO
  ASSERT F(X) = F'(X)
END FOR
```
