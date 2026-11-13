# Bugfix Implementation Plan: academy-and-translator

> Scope: only the five fixes in `bugfix.md` / `bugfix-design.md`. The main
> `design.md` and `tasks.md` are untouched. Book drawing, colours, fonts, and
> all player-facing texts stay exactly as they are. `flutter analyze` must stay
> clean. No new packages, no new assets.

## Tasks

> Status (13 Nov): every task below is implemented; each was checked against the current code and `flutter analyze` / `flutter test` (see the closing task 8). The checkboxes were simply never ticked when the work was done.

- [x] 1. AudioService: play chimes once + fade out
  - Add `playOnce(assetPath, audioState)` using `ReleaseMode.release`, volume
    reset to 1.0, same guards/prefix-strip/failure handling as `play`.
  - Add `fadeOut(Duration)` that ramps the current player's volume to zero in
    ~15 steps then stops/disposes, aborting if `_player` is swapped mid-fade.
  - Leave `play`, `loop`, `stop` unchanged (Regression 3.5).
  - _Bugfix: 2.1, 2.3_

- [x] 2. AcademyScreen chimes lifecycle
  - `_beginTyping()` → `playOnce(...)` instead of `loop(...)`.
  - `_onTypingFinished()` → stop calling `_stopSound()`; let the music run
    (2.2); still enter the `rising` phase and mark `_fullyShown`.
  - Add `_fadeOutMusic()` → `fadeOut(1500ms)`; call it from `_onSkip()`,
    `_onContinue()`, and `dispose()` (fire-and-forget in dispose).
  - Keep the rustle→chimes hard `_stopSound()` in `_onUnrollComplete()`.
  - _Bugfix: 2.1, 2.2, 2.3, 2.8, 3.3_

- [x] 3. Book-open sparkle burst (new widget)
  - Create `lib/widgets/book_open_sparkles.dart`: `BookOpenSparkles` with a
    `CustomPainter`, 16–20 items (assert ≤20), ~900 ms outward fly + fade,
    silver + `ghostGlow` colours, a brief centre glow flash, `onCompleted`.
  - _Bugfix: 2.4, 3.1_

- [x] 4. Show sparkles when the book opens
  - In `book_overlay.dart` `_BookOverlayPageState`, add `_showSparkles` and
    render `BookOpenSparkles` centred on the book, cleared on `onCompleted`.
  - _Bugfix: 2.4_

- [x] 5. Move Continue to the Academy page (remove from the book)
  - `book_overlay.dart`: remove the in-overlay Continue `BevelButton` and the
    `onContinue` parameter; add a static `close(context)`/`isOpen` path so the
    screen can close the book. Keep ✕ behaviour (Fix 4, 3.6).
  - `book_button.dart`: drop the `onContinue` plumbing.
  - _Bugfix: 2.5, 2.10, 3.6_

- [x] 6. Persistent wiggling Continue owned by AcademyScreen
  - Add `_continueVisible` (true on returning visit; set true on first book
    open via `onFirstTap`).
  - Render Continue through an `OverlayEntry` (root overlay) so it floats above
    the book dialog barrier; remove it in `dispose()`.
  - `_WiggleBevelButton`: wrap `BevelButton` in a ~400 ms decaying left-right
    shake, repeating every ~4 s until pressed (preserve the pulse glow).
  - `_onContinue()`: close book if open → `markCompleted()` → `fadeOut(1500ms)`
    → `pushReplacementNamed(Routes.intro)`.
  - _Bugfix: 2.5, 2.6, 2.7, 2.8, 2.9_

- [x] 7. Ribbon tabs grow to fit / shrink font
  - In `_RibbonTab`, remove `maxLines`/`ellipsis`; wrap the label in
    `FittedBox(scaleDown)`; let the tabs size to content (intrinsic width with a
    max), laid out in a `Row`/`Wrap` instead of fixed 92 px positions.
  - _Bugfix: 2.11, 3.1, 3.2_

- [x] 8. Verify
  - Done. Covered by the full `flutter analyze` and `flutter test` run of 13 Nov (see `devpost/build-log.md`).
  - `flutter analyze` clean; update/trim any test that referenced the removed
    `onContinue`. Build smoke check.
  - _Bugfix: 3.7_

---

## Addendum tasks — unified top bar

- [x] 9. New shared `TopBar` widget
  - Done in `lib/widgets/top_bar.dart`. Later changed by the author (5 Nov): no dark background and no silver line, the buttons float over the scene, and the ScoreCounter sits left of the book button.
  - `lib/widgets/top_bar.dart`: thin bar (~54 px + safe-area top), near-black
    60% opacity, 1 px silver bottom line; left = `CornerControls`, right =
    optional `continueSlot` then `bookButton`.
  - _Addendum: 1_

- [x] 10. Bar-friendly book button + fly target
  - `book_button.dart`: render inline at a fixed bar height with the same glow,
    pulse-until-first-tap, and fallback; drop the bottom-right self-anchor.
  - `book_fly_animation.dart`: add optional `target` offset so the Academy book
    can fly UP to the bar's book slot.
  - _Addendum: 2_

- [x] 11. Compact Continue + bar on the Academy screen
  - `bevel_button.dart`: add a `compact` variant (smaller font/padding) for the
    bar; keep colours/bevel/glow.
  - `academy_screen.dart`: render the `TopBar` via a single root `OverlayEntry`
    (above the book dialog barrier); fly the book up to the bar slot; move the
    "Open your book" bubble to just below the book button with an upward tail;
    put the wiggling compact Continue in the bar's `continueSlot`. Keep all
    Continue rules (reveal/persist/returning/wiggle/press behaviour).
  - _Addendum: 2, 3, 4_

- [x] 12. Book overlay below the bar
  - `book_overlay.dart`: start the open book below `safeTop + barHeight`, use
    the rest of the height; remove the in-overlay `CornerControls`.
  - _Addendum: 4_

- [x] 13. Other screens use the TopBar
  - `crossroads`, `yaga`, `wizard`: replace corner+bottom controls with
    `TopBar(bookButton: BookButton())` at the top of the stack.
  - _Addendum: 1, 2_

- [x] 14. Wording + analyze
  - Done: `scene-layout` steering says the book button is at the right end of the top bar; analyze is clean (13 Nov).
  - Update "book button bottom-right" → "right end of the top bar" in this
    spec's design.md references and the scene-layout steering note.
  - `flutter analyze` clean.
  - _Addendum: 5_
