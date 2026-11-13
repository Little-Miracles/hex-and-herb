# Implementation Plan: game-start

## Overview

Sets up the complete pre-kitchen flow: title screen → cinematic intro sequence → crossroads path-selection → two placeholder destination screens. Implemented in Flutter 3.13.9 / Dart 3.1 targeting Flutter web (Chrome, GitHub Pages). Animation uses frame-swap widgets and opacity fades; audio uses `audioplayers 5.2.1` with an explicit "Play-button gate" to satisfy the browser autoplay rule.

Tasks are ordered so each step builds on the previous one and the app compiles at every checkpoint. All art assets are represented by `PlaceholderWidget` until the author supplies the real files.

---

## Tasks

- [x] 1. Project scaffold — pubspec.yaml, folder structure, theme, routes, and app bootstrap
  - [x] 1.1 Configure pubspec.yaml
    - Run `flutter create . --platforms web --project-name hex_and_herb` from the workspace root. The `--platforms web` flag generates `web/index.html` and the web runner without overwriting existing files (README.md, LICENSE, devpost/, .kiro/ are preserved). Confirm `web/index.html` exists after the command completes.
    - Open (or create) `pubspec.yaml` in the workspace root.
    - Set `name: hex_and_herb` and `description: Hex & Herb — The Spellbound Kitchen`.
    - Set SDK constraint: `environment: sdk: '>=3.1.5 <4.0.0'`.
    - Add pinned dependencies:
      ```yaml
      dependencies:
        flutter:
          sdk: flutter
        google_fonts: 6.1.0
        shared_preferences: ^2.2.0
        audioplayers: 5.2.1
      ```
    - Declare all asset folders under `flutter: → assets:`:
      ```yaml
      assets:
        - assets/images/intro/
        - assets/audio/
        - assets/data/
      ```
    - Run `flutter pub get` and confirm it succeeds before writing any other code.
    - _Requirements: 8.3, 8.4 (shared_preferences), 8.5 (audioplayers)_

  - [x] 1.2 Create the directory skeleton
    - Create the following empty directories (add a `.gitkeep` if needed):
      `lib/screens/`, `lib/widgets/`, `lib/game/`, `lib/data/`,
      `assets/images/intro/`, `assets/audio/`, `assets/data/`,
      `test/helpers/`, `test/data/`, `test/game/`, `test/widgets/`, `test/screens/`.
    - Confirm structure matches `structure.md`.
    - _Requirements: 10.3 (all text from data files; code must have a place to live)_

  - [x] 1.3 Write `lib/theme.dart`
    - Define `HexColors` class with named `const Color` fields:
      `darkPurple (#2D1B4E)`, `orange (#FF8C00)`, `yellow (#FFD700)`,
      `teal (#008080)`, `blue (#4169E1)`, `green (#228B22)`.
    - Define a `hexTheme(BuildContext)` helper that returns a `ThemeData` using `google_fonts` for the body font.
    - Run `flutter analyze`; fix any errors before continuing.
    - _Requirements: (shared theme foundation for all screens)_

  - [x] 1.4 Write `lib/main.dart` — routes, AudioStateScope bootstrap
    - Define the `Routes` abstract class with five `static const String` constants:
      `title='/'`, `intro='/intro'`, `crossroads='/crossroads'`,
      `wizard='/wizard'`, `yaga='/yaga'`.
    - Import (stub-import for now — files will be created in later tasks):
      `audio_state.dart`, `AudioStateScope`, `HexAndHerbApp`.
    - Implement `main()`:
      ```dart
      void main() async {
        WidgetsFlutterBinding.ensureInitialized();
        final audioState = AudioState();
        await audioState.init();
        runApp(AudioStateScope(notifier: audioState, child: const HexAndHerbApp()));
      }
      ```
    - Implement `HexAndHerbApp` as a `StatelessWidget` that returns a `MaterialApp` with named routes for all five `Routes` constants; stub each route to a temporary `Scaffold(body: Center(child: Text('…')))`.
    - Set `onUnknownRoute` to return a minimal error `MaterialPageRoute`.
    - Apply `hexTheme` as the app theme.
    - Run `flutter analyze`; fix any errors before continuing.
    - _Requirements: 2.1 (navigate to intro), 6.1 (navigate to crossroads)_

- [x] 2. Data layer — DialogueService, dialogue.json, AudioState, AudioService
  - [x] 2.1 Create `assets/data/dialogue.json`
    - Write the flat key-value JSON with exactly these 10 keys:
      `title.play_button`, `intro.skip_button`, `crossroads.wizard_sign`,
      `crossroads.yaga_sign`, `crossroads.locked_tooltip`, `wizard.coming_soon`,
      `yaga.coming_soon`, `placeholder.back_button`, `sound.on`, `sound.off`.
    - Use the English values from the design document's dialogue-key table.
    - No Russian text anywhere; no hard-coded copies of these strings in Dart files.
    - _Requirements: 10.1, 10.4_

  - [x] 2.2 Write `lib/data/dialogue_service.dart`
    - Implement `DialogueService` as a private-constructor singleton (`DialogueService._()` / `static final instance`).
    - Add `Future<void> load()` that reads `assets/data/dialogue.json` via `rootBundle.loadString`, decodes it, and caches a `Map<String, String>`.
    - Add `String get(String key)` that returns the cached value for `key`, or `key` itself if missing or if `_cache` is null; log every miss with `debugPrint`.
    - Handle `FlutterError` / `FormatException` gracefully: on malformed JSON, set cache to `{}` and log a warning.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 10.1, 10.2, 10.3_

  - [x] 2.3 Write `lib/game/audio_state.dart`
    - Implement `AudioState extends ChangeNotifier`:
      - `static const _prefKey = 'sound_on'`
      - `bool _isSoundOn = true; bool get isSoundOn => _isSoundOn`
      - `Future<void> init()` — reads `SharedPreferences`, defaults to `true` if key absent
      - `Future<void> toggle()` — flips `_isSoundOn`, calls `notifyListeners()`, persists via `SharedPreferences`
    - Implement `AudioStateScope extends InheritedNotifier<AudioState>`:
      - Constructor requires `notifier` and `child`; passes both to `super`.
      - `static AudioState of(BuildContext context)` uses `dependOnInheritedWidgetOfExactType`.
    - Do **not** import `provider` or any package other than `shared_preferences` and `flutter`.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 8.3, 8.4_

  - [x] 2.4 Write `lib/game/audio_service.dart`
    - Import `audioplayers 5.2.1`; run `flutter pub get` first if not already done.
    - Implement `AudioService` as a private-constructor singleton.
    - Fields: `bool _playbackAllowed = false; AudioPlayer? _player`.
    - `void allowPlayback()` sets `_playbackAllowed = true`.
    - `Future<void> play(String assetPath, AudioState audioState)` — does nothing if `_playbackAllowed` is `false` OR `audioState.isSoundOn` is `false`; otherwise creates an `AudioPlayer`, calls `setSourceAsset`, then `resume()`; catches `PlatformException` and logs the missing path with `debugPrint`.
    - `Future<void> stop()` — calls `_player?.stop()` and disposes the player.
    - Use **MP3 only** (`footsteps.mp3`, `crowd_laughter.mp3`); the design explicitly requires MP3 for Safari/iOS compatibility.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 8.5, 8.6, 2.2, 2.3, 3.4_

- [x] 3. Shared widgets — PlaceholderWidget, FrameAnimationWidget, SoundToggleWidget
  - [x] 3.1 Write `lib/widgets/placeholder_asset.dart`
    - Implement `PlaceholderWidget extends StatelessWidget`:
      - Required `String label`; optional `Color color` (defaults to `Colors.purple`), `double? width`, `double? height`.
      - Build: `SizedBox(width: width, height: height, child: ColoredBox(color: color, child: Center(child: Text(label))))`.
      - On first build, emit `debugPrint('[Placeholder] missing asset: $label')` guarded by `kDebugMode`.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 1.2, 3.3, 3.7, 4.4, 6.6_

  - [x] 3.2 Write `lib/widgets/frame_animation.dart`
    - Implement `FrameAnimationWidget extends StatefulWidget` with constructor parameters:
      `List<String> frames`, `double fps`, `bool loop = true`,
      `VoidCallback? onComplete`, `Color placeholderColor = Colors.teal`,
      `String placeholderLabel = 'Animation'`, `double? width`, `double? height`.
    - `_FrameAnimationWidgetState` uses `SingleTickerProviderStateMixin`.
    - Create a `Ticker` in `initState`; on each tick advance `_frameIndex` when `elapsed >= 1/fps` seconds; call `onComplete` (and stop) when last frame is shown and `loop == false`.
    - Build: `Image.asset(frames[_frameIndex], errorBuilder: (_, __, ___) => PlaceholderWidget(color: placeholderColor, label: placeholderLabel, width: width, height: height))`.
    - Dispose the `Ticker` in `dispose()`.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 3.1, 3.6, 3.7, 4.1, 4.2, 4.4_

  - [x] 3.3 Write `lib/widgets/sound_toggle.dart`
    - Implement `SoundToggleWidget extends StatelessWidget`.
    - Read `AudioState` via `AudioStateScope.of(context)`.
    - Build an `IconButton`:
      - `icon`: `Icons.volume_up` when on, `Icons.volume_off` when off.
      - `tooltip`: `DialogueService.instance.get(audioState.isSoundOn ? 'sound.on' : 'sound.off')`.
      - `onPressed`: calls `AudioStateScope.of(context).toggle()`.
    - Minimum tap target 44 × 44 px — wrap in a `SizedBox(width: 44, height: 44)`.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 8.1, 8.2, 8.3, 9.3_

- [x] 4. Screens
  - [x] 4.1 Write `lib/screens/title_screen.dart`
    - Implement `TitleScreen extends StatefulWidget`.
    - In `initState`, call `DialogueService.instance.load()` (awaited via a `Future`) and then `_precacheIntroFirst()` which calls `precacheImage(const AssetImage('assets/images/intro/ghost_glow_01.webp'), context)`.
    - While loading, show a centered `CircularProgressIndicator`.
    - Once loaded, render a `Stack`:
      - `SizedBox.expand(child: Image.asset('assets/images/intro/cover.webp', fit: BoxFit.contain, errorBuilder: → PlaceholderWidget(color: HexColors.darkPurple, label: 'Cover Art')))`.
      - `Positioned(top: 8, right: 8)` → `SoundToggleWidget`.
      - `Center(child: Column(...))` → `ElevatedButton(onPressed: _onPlay, child: Text(DialogueService.instance.get('title.play_button')))`.
    - `_onPlay()`:
      1. Call `AudioService.instance.allowPlayback()`.
      2. `Navigator.pushNamed(context, Routes.intro)`.
    - No hard-coded strings in widget code — all labels come from `DialogueService`.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 2.1, 8.1, 8.6_

  - [x] 4.2 Write `lib/screens/intro_screen.dart`
    - Implement `IntroScreen extends StatefulWidget` with `TickerProviderStateMixin`.
    - Define `IntroStep` enum (7 values): `darkness, ghostReveal, sceneReveal, partyLoop, dragonFlyUp, dragonGesture, fadeToPath`.
    - Declare `AnimationController` fields: `_ghostFade` (1000 ms), `_sceneFade` (2000 ms), `_exitFade` (500 ms); initialise all in `initState`.
    - Implement the state machine:
      - **darkness** (entered in `initState`): post-frame callback starts 500 ms `Timer`, then calls `AudioService.instance.play('assets/audio/footsteps.mp3', audioState)`, then advances to `ghostReveal`.
      - **ghostReveal**: starts `_ghostFade`; on complete advances to `sceneReveal`.
      - **sceneReveal**: starts `_sceneFade`; on complete calls `AudioService.instance.play('assets/audio/crowd_laughter.mp3', audioState)`, then advances to `partyLoop`.
      - **partyLoop**: starts a `Timer(const Duration(milliseconds: 3500), ...)` that advances to `dragonFlyUp`; `FrameAnimationWidget` party frames loop until the timer fires.
      - **dragonFlyUp**: shows dragon-fly `FrameAnimationWidget`; `onComplete` advances to `dragonGesture`.
      - **dragonGesture**: shows dragon-point `FrameAnimationWidget`; `onComplete` advances to `fadeToPath`.
      - **fadeToPath**: starts `_exitFade`; on complete calls `Navigator.pushReplacementNamed(context, Routes.crossroads)`.
    - Widget tree (Stack):
      - Crossroads bg `FrameAnimationWidget` (fps=4, loop=false, frames: `crossroads_bg.webp` × 1 frame for now) wrapped in `AnimatedOpacity` driven by `_sceneFade`.
      - Ghost `FrameAnimationWidget` (fps=6, loop=false, frames: `ghost_glow_01–04.webp`) wrapped in `AnimatedOpacity` driven by `_ghostFade`; visible only during `ghostReveal` and later.
      - Party `FrameAnimationWidget` (fps=4, loop=true, frames: `party_01–04.webp`); visible only during `partyLoop` and `dragonFlyUp`.
      - Dragon-fly `FrameAnimationWidget` (fps=8, loop=false, frames: `dragon_fly_01–06.webp`); visible only during `dragonFlyUp`.
      - Dragon-point `FrameAnimationWidget` (fps=6, loop=false, frames: `dragon_point_01–04.webp`); visible only during `dragonGesture`.
      - `Positioned(top: 8, right: 8)` → `SoundToggleWidget`.
      - `Positioned(bottom: 16, right: 16)` → Skip button (`TextButton`) with label from `DialogueService.instance.get('intro.skip_button')`; calls `_onSkip()`.
    - `_onSkip()`: disposes all controllers, calls `Navigator.pushReplacementNamed(context, Routes.crossroads)`.
    - `_stopAllControllers()`: stops all three `AnimationController`s and any active `Timer`.
    - All placeholder colors per asset manifest (ghost=white, scene=orange, party=yellow, dragon=teal).
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 2.2, 2.3, 2.4, 3.1–3.7, 4.1–4.4, 5.1–5.4, 8.1, 8.6, 8.7_

  - [x] 4.3 Write `lib/screens/crossroads_screen.dart`
    - Implement `CrossroadsScreen extends StatelessWidget`.
    - In the build method, load dialogue strings from `DialogueService.instance`.
    - Widget tree (`Scaffold → Stack`):
      - `SizedBox.expand(child: Image.asset('assets/images/intro/crossroads_bg.webp', fit: BoxFit.contain, errorBuilder: → PlaceholderWidget(HexColors.orange, 'Crossroads Scene')))`.
      - `Positioned(top: 8, right: 8)` → `SoundToggleWidget`.
      - Left: private `_PathSign(label: dialogue.get('crossroads.wizard_sign'), assetPath: 'assets/images/intro/wizard_sign.webp', onTap: () => Navigator.pushNamed(context, Routes.wizard), placeholderColor: HexColors.blue, placeholderLabel: 'Wizard Sign')`.
      - Right: `_PathSign` for Baba Yaga sign (`yaga_sign.webp`, `HexColors.green`, `'Yaga Sign'`, `Routes.yaga`).
      - Center-bottom: `Tooltip(message: dialogue.get('crossroads.locked_tooltip'), child: IgnorePointer(child: Image.asset('assets/images/intro/pumpkin_glow.webp', errorBuilder: → PlaceholderWidget(HexColors.yellow, 'Locked Path'))))`.
    - Implement private `_PathSign` widget: `Stack` of `Image.asset` (with `errorBuilder`) and overlaid `Text` label; wrapped in `GestureDetector(onTap: onTap)`.
    - Wrap outer `Stack` in a `FittedBox` so all affordances stay visible at 320–1280 px widths.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 6.1–6.6, 7.1, 7.2, 8.1, 9.2_

  - [x] 4.4 Write `lib/screens/wizard_placeholder_screen.dart` and `lib/screens/yaga_placeholder_screen.dart`
    - Implement `WizardPlaceholderScreen extends StatelessWidget`:
      - `Scaffold → Center → Column`: `Text(DialogueService.instance.get('wizard.coming_soon'))`, `SoundToggleWidget()`, `ElevatedButton(onPressed: () => Navigator.pop(context), child: Text(DialogueService.instance.get('placeholder.back_button')))`.
    - Implement `YagaPlaceholderScreen extends StatelessWidget` with same structure, using key `yaga.coming_soon`.
    - Wire both screens into the route table in `lib/main.dart` (replace the stub `Scaffold`s).
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 7.3, 7.4, 7.5, 8.1_

- [x] 5. Placeholder asset files — note for the author; no stub files needed
  - [x] 5.1 Confirm asset declarations in pubspec.yaml
    - Verify that `pubspec.yaml` already declares the three asset folders:
      `assets/images/intro/`, `assets/audio/`, `assets/data/`.
    - Do **not** create any stub image or audio files. Flutter's asset system will simply not find the files at runtime; `Image.asset` will call its `errorBuilder`, which renders the `PlaceholderWidget` with the colored labeled box — that is the intended behavior until the author supplies real art.
    - **Exception — `assets/images/intro/cover.webp`**: the real cover is already in place (added by the author).
    - Audio files (`footsteps.mp3`, `crowd_laughter.mp3`): leave absent. `AudioService` catches `PlatformException` and continues silently; no stub is needed.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 1.2, 2.3, 3.3, 3.7, 4.4, 6.6_

  - [x] 5.2 Smoke-build verification
    - Run `flutter build web --release --base-href /hex-and-herb/`.
    - Confirm the build succeeds with no errors. (Missing asset files that are not listed in `pubspec.yaml` do not cause build failures; only incorrectly declared paths do.)
    - Run `flutter analyze`; confirm zero errors.
    - Fix any issues before proceeding to tests.
    - _Requirements: (all — confirms the full app compiles)_

- [x] 6. Checkpoint — full app compiles and navigates
  - Ensure `flutter analyze` passes with no errors.
  - Manually verify (or via integration test) that the app launches, the title screen shows, Play navigates to intro, Skip navigates to crossroads, both path signs open placeholder screens, and Back returns to crossroads.
  - Ask the user if questions arise.

- [x] 7. Tests — custom propTest helper, property-based tests, and unit/widget tests
  - Done 13 Nov (spec-closing task): each sub-task below was checked against today's code. Where the code still exists the test was written; where it was replaced the sub-task says so and points to the test that covers the new behaviour.
  - [x] 7.1 Write `test/helpers/prop_test.dart`
    - Done earlier: `test/helpers/prop_test.dart` exists (`propTest` and the `Gen` generators) and every property test in the project uses it.
    - Implement the `propTest` helper function exactly as specified in the design:
      ```dart
      void propTest(
        String name,
        void Function(Random) body, {
        int iterations = 100,
        int seed = 42,
      }) { … }
      ```
    - Each iteration calls `body(Random(seed + i))`; on failure wraps the `TestFailure` with the iteration index.
    - Import only `dart:math` and `package:flutter_test/flutter_test.dart`.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: (test infrastructure for Properties 1–8)_

  - [x] 7.2 Write `test/data/dialogue_service_test.dart`
    - Done 13 Nov: `test/data/dialogue_service_test.dart` (Property 1; malformed JSON, a root that is not an object, and a missing file all leave an empty cache).
    - Changed since: Property 2 no longer returns the key. Spec `recipe-and-path-choice` (Property 8) made a miss return the caller's English fallback, or an empty string. The new test checks that (a missing key never comes back as the key); see also `test/data/dialogue_fallback_prop_test.dart`.
    - **Property 1** (dialogue lookup correctness): use `propTest` to generate arbitrary `(key, value)` string pairs, load them into `DialogueService` via a test-only setter or by injecting a mock cache, assert `get(key) == value`.
      - Tag: `// Feature: game-start, Property 1: Dialogue lookup correctness`
      - Validates: Requirements 1.3, 5.3, 6.2, 6.3, 6.5, 7.3, 7.4, 8.2, 10.1
    - **Property 2** (dialogue fallback): use `propTest` to generate keys absent from the map, assert `get(key) == key`.
      - Tag: `// Feature: game-start, Property 2: Dialogue fallback to key string`
      - Validates: Requirement 10.2
    - Add unit tests: malformed JSON sets cache to `{}`, missing `dialogue.json` falls back to key strings.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 10.1, 10.2_

  - [x] 7.3 Write `test/game/audio_state_test.dart`
    - Done 13 Nov: Property 3 (toggle twice), Property 4 (restart with `SharedPreferences.setMockInitialValues`), default is sound on, listeners are told.
    - **Property 3** (toggle idempotence): use `propTest` with arbitrary `bool` seed to set initial state, call `toggle()` twice, assert final value equals initial.
      - Tag: `// Feature: game-start, Property 3: Sound toggle idempotence`
      - Validates: Requirement 8.3
    - **Property 4** (persistence round-trip): use `propTest` with arbitrary `bool`, toggle to reach that value, persist, create fresh `AudioState`, call `init()`, assert `isSoundOn == targetValue`.
      - Use `SharedPreferences.setMockInitialValues` for test isolation.
      - Tag: `// Feature: game-start, Property 4: Audio persistence round-trip`
      - Validates: Requirement 8.4
    - Add unit test: `init()` with no persisted key defaults to `isSoundOn = true`.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 8.3, 8.4_

  - [x] 7.4 Write `test/game/audio_service_test.dart`
    - Done 13 Nov: Property 5 (nothing plays before `allowPlayback()` and nothing plays with sound off), and "sound on and allowed reaches the backend", checked by recording the `audioplayers` platform channel; a playback error is caught and logged (`MissingPluginException` in the test environment) and does not crash.
    - Note: `PlatformException` itself is not thrown by the test environment; the service catches every `Exception` the same way.
    - **Property 5** (audio blocked unless allowed and sound on): use `propTest` to generate `(playbackAllowed: bool, isSoundOn: bool)` combinations where at least one is `false`; verify that `AudioService.play(...)` does **not** reach the `audioplayers` backend (mock `AudioPlayer` or check `_playbackAllowed` gate via subclass).
      - Tag: `// Feature: game-start, Property 5: Audio blocked unless explicitly allowed and sound on`
      - Validates: Requirements 8.5, 8.6
    - Add unit test: when both `_playbackAllowed` and `isSoundOn` are `true`, `play(...)` invokes the backend.
    - Add unit test: `PlatformException` is caught and logged; no rethrow.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 8.5, 8.6_

  - [x] 7.5 Write `test/screens/intro_screen_test.dart`
    - Done 13 Nov: `test/screens/intro_screen_test.dart`.
    - Property 6: the real story runs for about 20 s of test time (dark walk, ghost, ripples, first speech bubble) and Skip is present, not behind `IgnorePointer` and not transparent after every frame; tapping Skip opens the crossroads. Later steps wait for the player's taps, but Skip sits in the screen's build method outside any step branch.
    - Property 8: the party animation (30 frames at `kPartyFps` = 6) takes 5000 ms; the widget the intro uses does not complete at 3499 ms.
    - Unit test "starts in the dark": still valid and written (no ghost, no frames at the start).
    - Superseded by spec `crossroads-intro-and-spell` (the intro was rewritten: footprints, ghost, ripples, spell game, veil, card players, party, tablecloth; the steps `partyLoop`, `dragonFlyUp` and `dragonGesture` and the exit fade no longer exist); covered by `test/screens/intro_screen_test.dart` and `test/widgets/recipe_scene_test.dart` (the story after the intro, played on the real crossroads screen).
    - Superseded by spec `crossroads-intro-and-spell` (ghost flight is 2200 ms and the ripples 3000 ms, so the old "ghost fade ≤ 1000 ms" and "scene fade = 2000 ms" rows no longer describe the intro; the crossroads picture is a black-error `CoverImage`, not an orange `PlaceholderWidget`; the crowd laughter and the dragon placeholder are gone); covered by `test/screens/intro_screen_test.dart`.
    - **Property 6** (Skip always present): enumerate all 7 `IntroStep` values; for each, pump `IntroScreen` in that step and assert the Skip `TextButton` is in the widget tree and NOT behind an `IgnorePointer` or `Opacity(opacity: 0)`.
      - Tag: `// Feature: game-start, Property 6: Skip button always present during intro`
      - Validates: Requirements 5.1, 5.4
    - **Property 8** (party animation min 3500 ms): pump `IntroScreen` to `partyLoop` state; use `fakeAsync` / fake timer to advance by 3499 ms and assert step is still `partyLoop`; advance 1 more ms and assert step advances to `dragonFlyUp`.
      - Tag: `// Feature: game-start, Property 8: Party animation minimum 3500 ms duration`
      - Validates: Requirement 4.1
    - Unit tests from the design table:
      - `IntroScreen` starts in `IntroStep.darkness`.
      - Footsteps audio missing → sequence continues silently (no exception thrown).
      - Ghost fade controller duration ≤ 1000 ms.
      - Scene fade controller duration == 2000 ms.
      - Missing crossroads bg frame → `PlaceholderWidget` with orange color and label "Crossroads Scene".
      - Scene fade complete → `AudioService.play(crowd_laughter.mp3)` invoked.
      - Dragon fly-up complete → step advances to `dragonGesture`.
      - Dragon gesture complete → exit fade fires (500 ms) → navigates to `/crossroads`.
      - Missing dragon frame → `PlaceholderWidget` teal labeled "Dragon".
      - Tapping Skip from any step → navigates to `/crossroads`.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 2.2, 2.3, 3.1, 3.2, 3.3, 3.4, 4.1, 4.2, 4.3, 4.4, 5.1, 5.2, 5.4_

  - [x] 7.6 Write `test/widgets/sound_toggle_test.dart` (partial Property 7)
    - Done 13 Nov: Property 7 on every screen that has the top bar today: title, intro, Academy, crossroads, Yaga road, Yaga hut, Wizard road, laboratory; plus a test that the toggle flips the icon and the stored setting.
    - Superseded by specs `wizard-road` and `yaga-road` (the real roads replaced `WizardPlaceholderScreen` and `YagaPlaceholderScreen`); covered by `test/widgets/sound_toggle_test.dart` (road and lab) and `test/widgets/wizard_no_placeholder_test.dart`, `test/widgets/yaga_no_placeholder_test.dart`.
    - **Property 7** (Sound toggle on every screen): pump each of the five screens — `TitleScreen`, `IntroScreen`, `CrossroadsScreen`, `WizardPlaceholderScreen`, `YagaPlaceholderScreen` — and assert `SoundToggleWidget` is present in the widget tree.
      - Tag: `// Feature: game-start, Property 7: Sound toggle present on every game-start screen`
      - Validates: Requirement 8.1
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 8.1_

  - [x] 7.7 Write remaining unit and widget tests
    - Done 13 Nov, for what still exists: `test/screens/title_screen_test.dart` (progress indicator while loading; "Cover Art" placeholder when the cover is missing; Play button and sound toggle), `test/screens/crossroads_screen_test.dart` (both signs and the pumpkin are there; the pumpkin, the wrong path, returns to the title), `test/widgets/frame_animation_test.dart` (placeholder for missing frames; `onComplete` fires once when `loop` is false), `test/widgets/placeholder_widget_test.dart` (colour and label).
    - Superseded by spec `academy-and-translator` (Play now opens the Academy, not the intro); covered by `test/screens/title_screen_test.dart` ("tapping Play opens the Academy").
    - Superseded by specs `wizard-road` and `yaga-road` (the Wizard and Yaga placeholder screens and their Back buttons were replaced by the real roads); covered by `test/widgets/wizard_no_placeholder_test.dart` and `test/widgets/yaga_no_placeholder_test.dart`.
    - Superseded by spec `recipe-and-path-choice` (the signs are drawn in code, so there is no "missing sign" placeholder; tapping a sign plays its clip first and then opens its route); covered by `test/widgets/path_choice_test.dart` and `test/widgets/signpost_label_test.dart`.
    - `test/screens/title_screen_test.dart`:
      - TitleScreen shows `CircularProgressIndicator` while assets load.
      - TitleScreen shows `PlaceholderWidget` (dark-purple, "Cover Art") when cover image missing.
      - Tapping Play calls `allowPlayback()` then navigates to `/intro`.
    - `test/screens/crossroads_screen_test.dart`:
      - CrossroadsScreen shows wizard sign, yaga sign, and pumpkin widgets.
      - Tapping the pumpkin (wrong path) returns to the title screen.
      - Tapping left path navigates to `/wizard`.
      - Tapping right path navigates to `/yaga`.
      - Missing path sign → `PlaceholderWidget` rendered.
    - `test/screens/placeholder_screens_test.dart`:
      - Tapping Back on `WizardPlaceholderScreen` calls `Navigator.pop`.
      - Tapping Back on `YagaPlaceholderScreen` calls `Navigator.pop`.
    - `test/widgets/frame_animation_test.dart`:
      - Missing frame asset → `PlaceholderWidget` rendered via `errorBuilder`.
      - `onComplete` callback fires after last frame when `loop = false`.
    - `test/widgets/placeholder_widget_test.dart`:
      - Renders with the given `color` and `label`.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 1.2, 1.3, 1.4, 2.1, 6.1, 6.4, 6.6, 7.1, 7.2, 7.5_

- [x] 8. Checkpoint — all tests pass
  - Done 13 Nov: full `flutter analyze` — no issues; full `flutter test` — 502 tests, all passed.
  - Run `flutter test` and confirm all tests pass with no failures.
  - Ensure `flutter analyze` still passes with no errors.
  - Ask the user if questions arise.

- [x] 9. Final integration and release build
  - Done: 9.1 and 9.2 below.
  - [x] 9.1 Wire real screens into `main.dart`
    - Replace all route stubs with imports of the real screen classes created in tasks 4.1–4.4.
    - Confirm `Routes` constants match the screen constructors.
    - Run `flutter analyze`; fix any errors.
    - _Requirements: 2.1, 6.1, 7.1, 7.2_

  - [x] 9.2 Release build and smoke-test checklist
    - Done 13 Nov: `flutter build web --release --base-href /hex-and-herb/` finished with no errors (the built `index.html` has `<base href="/hex-and-herb/">`); `build/` is ignored by git and not committed; `flutter analyze` shows no issues.
    - The checklist below was rewritten for today's game. `[x]` = checked from the build and the tests; the last item needs a person at a keyboard and is done by the author.
    - Manual smoke test: done by the author in her daily test plays (recorded; videos of 11 and 12 November). Issues found there went into later specs and the build log.
    - [x] Run `flutter build web --release --base-href /hex-and-herb/` — built, zero errors.
    - [x] Confirm build succeeds with zero errors and zero `flutter analyze` warnings.
    - Smoke-test checklist (today's game):
      - [x] App loads at `/`: the title screen has the cover and the Play button (`title_screen_test.dart`).
      - [x] Sound toggle is on every screen with the top bar and flips the icon; the setting survives a restart (`sound_toggle_test.dart`, `audio_state_test.dart`).
      - [x] Title → Play opens the Academy (`title_screen_test.dart`).
      - [x] Academy → book → storeroom: the satchel, the book and Continue (`storeroom_state_prop_test.dart`, `artifacts_state_prop_test.dart`, `storeroom_window_test.dart`).
      - [x] Intro: darkness → ghost → ripples → candle and the crossroads spell; Skip is always there and leads to the crossroads; the party lasts at least 3.5 s (`intro_screen_test.dart`, `spell_game_prop_test.dart`).
      - [x] Crossroads: the rules, the first guest (Vodyanoy), then the two signs; the pumpkin returns to the title (`recipe_scene_test.dart`, `first_guest_test.dart`, `path_choice_test.dart`, `crossroads_screen_test.dart`).
      - [x] Yaga road: ropes, fog, hand prints and the spell cards; the hut door (`yaga_road_*_test.dart`, `yaga_spell_cards_test.dart`).
      - [x] Wizard road: the three gates, the star space, the castle and the spell cards, the lab (`wizard_road_*_test.dart`, `round_logic_prop_test.dart`).
      - [x] Yaga hut and Wizard lab open and have an exit back to the crossroads (`yaga_hut_test.dart`, `hut_exit_flow_test.dart`, `wizard_lab_test.dart`).
      - [x] All texts come from the data files; no key is ever shown (`dialogue_fallback_prop_test.dart`, `signpost_label_test.dart`, `kitchen_guide_prop_test.dart`).
      - [x] No audio before Play is tapped (`audio_service_test.dart`).
      - [x] No Russian text in the app: a search for Cyrillic letters in `lib/`, `assets/data/`, `test/`, `web/`, `.kiro/`, `devpost/` and the README finds nothing.
      - By the author, in her daily test plays (videos of 11 and 12 November): the feel of the whole run in Chrome, the layout on a phone and a laptop, and the sound on a real device.
    - _Requirements: all_

---

## Notes

- Tasks marked with `*` are optional and can be skipped for a faster MVP.
- Each task references specific requirements for traceability.
- Checkpoints (Tasks 6 and 8) ensure incremental validation.
- All real art assets are replaced by `PlaceholderWidget` until the author supplies them — see Task 5.1 for the asset declarations.
- Audio files are intentionally absent; `AudioService` silently catches any `PlatformException` if a file is unplayable.
- Never run `flutter pub upgrade` — versions are pinned.
- Commit after each finished task with a short English message; never push (the author reviews and pushes herself).

---

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2", "1.3"] },
    { "id": 2, "tasks": ["1.4"] },
    { "id": 3, "tasks": ["2.1", "2.2", "2.3"] },
    { "id": 4, "tasks": ["2.4"] },
    { "id": 5, "tasks": ["3.1", "3.2", "3.3"] },
    { "id": 6, "tasks": ["4.1"] },
    { "id": 7, "tasks": ["4.2"] },
    { "id": 8, "tasks": ["4.3", "4.4"] },
    { "id": 9, "tasks": ["5.1", "5.2"] },
    { "id": 10, "tasks": ["7.1"] },
    { "id": 11, "tasks": ["7.2", "7.3", "7.4"] },
    { "id": 12, "tasks": ["7.5", "7.6", "7.7"] },
    { "id": 13, "tasks": ["9.1"] },
    { "id": 14, "tasks": ["9.2"] }
  ]
}
```
