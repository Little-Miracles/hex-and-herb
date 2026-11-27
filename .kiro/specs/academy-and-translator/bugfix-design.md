# Bugfix Design Document: academy-and-translator

> Scope note: this is a **bugfix** design. It covers only the five fixes in
> `bugfix.md`. The existing `design.md` and `tasks.md` (the main feature docs)
> are untouched. The book drawing, colours, fonts, and all player-facing texts
> stay exactly as they are now. `flutter analyze` must stay clean
> (Flutter 3.13.9 / Dart 3.1, Flutter web). No new packages, no new assets.

## Overview

Five defects found after testing the Academy screen are corrected here. The
fixes touch five existing files and add no new widgets except one small
code-only sparkle painter. The guiding principles:

- **Single-player audio stays single-player.** The chimes still use the one
  shared `AudioService._player`; we only change its release mode and add a
  volume-ramp `fadeOut`.
- **Continue moves up one level.** It leaves `BookOverlay` and becomes a
  persistent widget owned by `AcademyScreen`, layered above everything (even
  the open book's dim barrier) so it works whether the book is open or closed.
- **The book becomes purely a reader.** It opens on the corner button, closes
  on ✕, and never owns navigation or the Continue button.
- **Effects and tabs are code-only and self-contained.** The sparkle burst is
  a short-lived `CustomPainter` (≤20 items); the ribbon tabs size themselves to
  the label with `FittedBox`.

## Fix 1 — Chimes play once, fade out smoothly, survive typing

### 1a. `AudioService.playOnce` (new) replaces `loop` for the chimes

`AudioService` currently exposes `play`, `loop`, `stop`. The chimes must play
**once** with `ReleaseMode.release`. Rather than overload `play` (which disposes
and recreates the player and is used for one-shot SFX), add a dedicated method
that mirrors the existing guards and asset-prefix strip:

```dart
/// Plays [assetPath] exactly once (ReleaseMode.release), as the single sound.
Future<void> playOnce(String assetPath, AudioState audioState) async {
  if (!_playbackAllowed || !audioState.isSoundOn) return;
  final stripped = assetPath.startsWith('assets/')
      ? assetPath.substring('assets/'.length)
      : assetPath;
  try {
    await _player?.dispose();
    _player = AudioPlayer();
    await _player!.setReleaseMode(ReleaseMode.release);
    await _player!.setVolume(1.0);           // reset after any prior fade
    await _player!.setSourceAsset(stripped);
    await _player!.resume();
  } on Exception catch (e) {
    debugPrint('[AudioService] failed to playOnce "$assetPath": $e');
    await _player?.dispose();
    _player = null;
  }
}
```

`loop`, `play`, and `stop` are left exactly as they are (other callers such as
the intro rustle/footsteps are unaffected — Regression 3.5).

### 1b. `AudioService.fadeOut(Duration)` (new)

Steps the current player's volume down to zero over the given duration, then
stops and disposes. It must be safe to call when nothing is playing, and must
not let a later fade fight a new sound (if the player is replaced mid-fade, the
loop simply sees a different/absent player and bails).

```dart
Future<void> fadeOut(Duration duration) async {
  final player = _player;
  if (player == null) return;
  const steps = 15;
  final stepMs = (duration.inMilliseconds / steps).round().clamp(1, 1000);
  for (var i = steps - 1; i >= 0; i--) {
    if (_player != player) return;          // replaced by a new sound → stop ramping
    try {
      await player.setVolume(i / steps);
    } on Exception {
      break;
    }
    await Future<void>.delayed(Duration(milliseconds: stepMs));
  }
  if (_player != player) return;
  try {
    await player.stop();
    await player.dispose();
  } on Exception {/* best effort */}
  if (_player == player) _player = null;
}
```

15 steps over 1.5 s ≈ 100 ms per step — cheap on a 2014 laptop (no per-frame
work). The no-overlap guarantee holds because the fade operates on the captured
`player` reference and aborts the moment `_player` is swapped.

### 1c. `AcademyScreen` wiring

- `_beginTyping()` calls `AudioService.instance.playOnce(_kChimesSound, ...)`
  instead of `loop(...)`.
- `_onTypingFinished()` **no longer** calls `_stopSound()`. It just marks
  `_fullyShown` and enters the `rising` phase; the chimes keep playing to their
  natural end (2.2).
- A new `_fadeOutMusic()` helper calls `AudioService.instance.fadeOut(const
  Duration(milliseconds: 1500))`.
- `_onSkip()` fades out instead of hard-stopping (the rustle during unroll is
  still stopped hard via the existing `_stopSound()` only when swapping to the
  chimes — see below).
- `_onContinue()` fades out, then navigates.
- `dispose()` triggers the fade (fire-and-forget) instead of `stop()`.
- The unroll→chimes transition (`_onUnrollComplete`) still calls `_stopSound()`
  to cut the **rustle** before the chimes begin — the rustle is a short loop and
  needs no fade; this keeps "one sound at a time" (2.1, Regression 3.5).

> `dispose()` cannot `await`. It kicks off `fadeOut` without awaiting; the
> captured-player design means the ramp completes (or is superseded) safely even
> after the widget is gone, because `AudioService` is a singleton that outlives
> the screen.

## Fix 2 — Magic sparkle burst + glow flash when the book opens

A new self-contained widget `BookOpenSparkles` (its own file
`lib/widgets/book_open_sparkles.dart`) drawn with a `CustomPainter`:

- 16–20 sparkles (count fixed at build, ≤20 — hard cap asserted), each a small
  star/dot given a random angle, speed, and size at construction (seeded from a
  single `math.Random`).
- A single `AnimationController` (~900 ms, `Curves.easeOut`) drives all of them:
  each sparkle travels outward from the book centre along its angle, scaling and
  fading to zero by t=1.
- Colours alternate between `HexColors.silver` and `HexColors.ghostGlow`
  (silver + ghostly blue-teal) — existing theme colours, nothing new.
- A brief **glow flash**: a soft radial highlight at the centre whose opacity
  rises fast then fades within the first ~40% of the animation.
- On completion the controller's status listener calls an `onCompleted`
  callback so the overlay can drop the widget from its stack (freeing the
  controller).

Integration in `BookOverlay` (`_BookOverlayPageState`): add a `bool
_showSparkles = true`, render `BookOpenSparkles` centred on the book's area in
the `Stack` above the book art (below the corner controls), and set
`_showSparkles = false` in its `onCompleted`. This runs once per open (new
state each time the overlay is built). It does not touch the book drawing
itself (Regression 3.1).

```dart
class BookOpenSparkles extends StatefulWidget {
  const BookOpenSparkles({super.key, required this.onCompleted, this.count = 18})
      : assert(count >= 16 && count <= 20);
  final VoidCallback onCompleted;
  final int count;
  ...
}
```

Painter draws ≤20 small filled stars with a soft blur; cheap for the old
laptop (steering: `tech.md` performance — no particle system, ≤20 items).

## Fix 3 & 4 — Continue owned by the Academy page; the book is a pure reader

### State moved onto `AcademyScreen`

Add one flag: `bool _continueVisible`. It becomes true the first time the book
is opened, and on a returning visit it starts true.

- `_enterReturningVisit()` sets `_continueVisible = true` (2.7).
- `BookButton.onFirstTap` (already wired to hide the bubble) also flips
  `_continueVisible = true` the first time (2.5). (On a returning visit it is
  already true; setting it again is harmless.)

### Continue rendered by `AcademyScreen`, above the book barrier

A new persistent widget `_AcademyContinue` (a `BevelButton` wrapped in a wiggle
animation) is placed in the Academy `Stack`, positioned near the bottom-centre,
inside `SafeArea`. Because `BookOverlay` is a `showGeneralDialog` route layered
**above** the Academy screen, a Continue placed in the Academy stack would sit
*below* the barrier. To satisfy 2.6 ("visible above the dim barrier, just below
the book, works from there") the Continue is rendered via an **`OverlayEntry`**
owned by `AcademyScreen`, inserted into the root `Overlay` so it floats above
the dialog barrier. This keeps a single source of truth (AcademyScreen owns it)
while guaranteeing it is tappable whether or not the book dialog is open.

Design choice: use one `OverlayEntry` created when `_continueVisible` first
becomes true and removed in `dispose()`. The entry builds the wiggling
`BevelButton` at a fixed bottom-centre position. This avoids the z-order
problem entirely and means the book overlay needs no knowledge of Continue
(Fix 4 — the book never hides or owns it).

> Alternative considered: passing a Continue builder into `BookOverlay`. Rejected
> because it reintroduces the coupling this bugfix removes (the book would again
> own Continue while open). The OverlayEntry keeps ownership on the Academy page.

### Continue behaviour (`_onContinue`)

```
1. If BookOverlay.isOpen → close it (Navigator.maybePop on the dialog), 
   via BookOverlay exposing a `close()` that pops its route if open.
2. AcademyPrefs.markCompleted()           // save the flag (2.8)
3. AudioService.instance.fadeOut(1500ms)  // fade music (2.8)
4. Navigator.pushReplacementNamed(context, Routes.intro)
```

`BookButton.onContinue` is **removed** from the call path; `BookOverlay` loses
its `Continue` `BevelButton` and its `onContinue` parameter. The overlay's ✕
and (any) barrier close simply close the book (Fix 4, Regression 3.6).

### Wiggle animation

`_WiggleBevelButton`: wraps `BevelButton` in a small `AnimationController`
(~400 ms) that drives a horizontal `Transform.translate` through a short
left-right-left-right decaying shake (e.g. `sin` × decay, max ~6 px). A
`Timer.periodic(~4 s)` re-runs the shake until the button is pressed, then
cancels. The `BevelButton`'s own pulsing glow is preserved (we only wrap it in
a `Transform`), so the "same widget as Play" requirement holds (2.9).

## Fix 5 — Ribbon tabs grow to fit; shrink font instead of clipping

In `book_overlay.dart` `_RibbonTab`, remove `maxLines: 1` +
`TextOverflow.ellipsis` and wrap the label in a `FittedBox(fit: BoxFit.scaleDown)`
so a long translated label (e.g. a long Ukrainian "tonight" label) scales the font down
instead of being clipped, and let the tab's own width grow with its content.

Concretely:
- The two ribbons are currently fixed-width (`ribbonW = 92`) and positioned
  absolutely. Replace the fixed-width `Positioned` pair with a `Row`/`Wrap` of
  intrinsic-width ribbons so each tab grows to fit its label (no ellipsis), with
  a sensible `maxWidth` after which `FittedBox` shrinks the text (2.11).
- The ribbon label `Text` keeps its font/colour; only its sizing changes
  (Regression 3.1/3.2 — colours, fonts, and the verbatim labels are unchanged).

## Files changed

| File | Change |
|------|--------|
| `lib/game/audio_service.dart` | add `playOnce`, add `fadeOut(Duration)`; keep `play`/`loop`/`stop` |
| `lib/screens/academy_screen.dart` | chimes via `playOnce`; don't stop on typing finish; fade on skip/continue/dispose; own persistent Continue via OverlayEntry + wiggle; set `_continueVisible` |
| `lib/widgets/book_overlay.dart` | remove in-overlay Continue + `onContinue`; add `close()`; render `BookOpenSparkles`; ribbon tabs grow/shrink to fit |
| `lib/widgets/book_button.dart` | drop `onContinue` plumbing (book no longer owns Continue) |
| `lib/widgets/book_open_sparkles.dart` | **new** — code-only sparkle burst + glow flash (CustomPainter, ≤20 items) |

## Correctness / verification

- `flutter analyze` clean (Regression 3.7).
- Existing unit tests (`AcademyPrefs`, translation) keep passing; `BookOverlay`'s
  `onContinue`-dependent paths are removed, so any test referencing them is
  updated to the new `close()` surface.
- Manual: chimes play once and fade over 1.5 s on skip/continue/leave; music
  continues past typing; sparkles burst ≤900 ms on open; Continue persists when
  the book is closed/reopened and works above the barrier; long UA ribbon label
  shows in full (shrunk, not clipped).

---

# Addendum — Unified top bar (layout fix after testing)

All screen controls move into one thin shared top bar. The book drawing,
colours, fonts, music, sparkles, wiggle and all texts are unchanged.

## New shared widget `lib/widgets/top_bar.dart` — `TopBar`

A thin bar across the top of the screen:
- Height ~54 logical px for the bar body, plus the top safe-area inset
  (`SafeArea`/`MediaQuery.padding.top`), so it never collides with a notch.
- Background near-black at ~60% opacity (`HexColors.nearBlack.withOpacity(0.6)`)
  with a 1 px silver bottom line (`HexColors.silver` low alpha).
- **Left:** `CornerControls` (globe + sound), unchanged.
- **Right:** an optional `continueSlot` widget, then the book button, both
  sized to fit the bar height. Continue sits to the LEFT of the book.
- Nothing is placed at the bottom of the screen any more.

```dart
class TopBar extends StatelessWidget {
  const TopBar({super.key, this.continueSlot, this.bookButton});
  final Widget? continueSlot;   // Academy only
  final Widget? bookButton;     // present once the book exists
}
```

The bar is a `Material` (transparency) + `Container` with the background and
border, laid out as `Row(children: [CornerControls, Spacer, ?continue, ?book])`
inside a `SafeArea(bottom:false)`.

## Book button in the bar — `BookButton` becomes bar-friendly

`BookButton` no longer anchors itself bottom-right. It renders the same whole
book image with the ghostly-blue glow and the same pulse-until-first-tap
behaviour, but at a fixed bar height (~40 px) with no `SafeArea`/`Align`
wrapper — the `TopBar` positions it at the right end. Its public API
(`onFirstTap`) is unchanged. The fallback placeholder is unchanged.

The other screens (`crossroads`, `yaga`, `wizard`) now place a `TopBar(bookButton:
BookButton())` at the top of their stack instead of a bare `CornerControls`
top-right plus a bottom-right `BookButton`.

## Academy screen — fly up, bubble below, Continue in the bar

- **One top bar, always on top.** The Academy screen owns its `TopBar` in a
  single root `OverlayEntry` so the bar floats above the book dialog's dim
  barrier and every control in it (globe, sound, book, Continue) stays tappable
  while the book is open (addendum req 4). The entry is re-inserted right after
  the book dialog opens so it is above the dialog route, and removed in
  `dispose`.
- **Book fly target** moves from the bottom-right corner to the book slot in
  the top bar (top-right area). `BookFlyAnimation` already accepts a stack and
  computes a corner target; add a `target` override so the Academy screen can
  send the book UP to the bar's book position instead of the bottom-right.
- **Speech bubble** ("Open your book") moves to just BELOW the book button with
  its tail pointing UP at it (flip the existing tail painter vertically and
  anchor the bubble under the top-right book slot).
- **Continue** is the compact `BevelButton` (wiggle preserved) rendered inside
  the top bar's `continueSlot`, to the left of the book button — no longer a
  separate bottom overlay. All its rules are unchanged (first-open reveal,
  persists, returning-visit immediate, ~4 s wiggle; press closes the book,
  saves the flag, fades the music, goes to intro). A compact variant of
  `BevelButton` (smaller font/padding) fits the bar height.

Because the whole bar lives in the root overlay for the Academy screen, the
book overlay no longer needs to draw its own `CornerControls`.

## Book overlay below the bar

- The open book starts just below the top bar (reserve `safeTop + barHeight`)
  and uses the rest of the height down to a small bottom margin.
- Remove the in-overlay `CornerControls` (the Academy root-overlay bar covers
  it; other screens keep their inline bar). The Continue button is already gone
  from the overlay (previous fix); nothing UI sits below the book.

## Steering / spec text

Update the design/steering wording "book button bottom-right" →
"book button at the right end of the top bar" (addendum req 5), in this spec's
design.md references and the scene-layout steering note about corner UI.

## Files changed (addendum)

| File | Change |
|------|--------|
| `lib/widgets/top_bar.dart` | **new** shared thin top bar |
| `lib/widgets/book_button.dart` | bar-friendly (no self-anchor); same glow/pulse/first-tap |
| `lib/widgets/bevel_button.dart` | add a `compact` variant for the bar |
| `lib/widgets/book_overlay.dart` | book starts below the bar; drop in-overlay CornerControls |
| `lib/widgets/book_fly_animation.dart` | optional `target` so the book flies up to the bar |
| `lib/screens/academy_screen.dart` | TopBar in root overlay; fly up; bubble below book; Continue in bar |
| `lib/screens/crossroads_screen.dart`, `yaga_placeholder_screen.dart`, `wizard_placeholder_screen.dart` | use `TopBar` instead of corner+bottom controls |
| `.kiro/specs/.../design.md`, steering | wording: bottom-right → right end of the top bar |
