# Design Document — game-start

## Overview

The **game-start** feature is the entire pre-kitchen flow of *Hex & Herb — The Spellbound Kitchen*: a title screen, a cinematic intro sequence, a crossroads path-selection screen, and two placeholder destination screens. It is a self-contained Flutter sub-graph with its own screens, shared widgets, a dialogue-loading service, and an audio service that enforces the browser autoplay constraint.

All animation is achieved through frame swaps (cycling pre-rendered PNG/WebP frames) and opacity fades driven by Flutter's `AnimationController`. There is no video, no fragment shader, and no particle system with more than 20 simultaneous items.

The feature must render correctly on Chrome/Desktop at 1280 × 800 and on a phone in portrait down to 320 px wide.

---

## Architecture

### Component Diagram

```
lib/
├── main.dart                  ← app entry, MaterialApp routes, theme bootstrap
├── theme.dart                 ← colors, fonts, shared TextStyles
│
├── screens/
│   ├── title_screen.dart          TitleScreen
│   ├── intro_screen.dart          IntroScreen
│   ├── crossroads_screen.dart     CrossroadsScreen
│   ├── wizard_placeholder_screen.dart  WizardPlaceholderScreen
│   └── yaga_placeholder_screen.dart    YagaPlaceholderScreen
│
├── widgets/
│   ├── frame_animation.dart       FrameAnimationWidget
│   ├── placeholder_asset.dart     PlaceholderWidget
│   └── sound_toggle.dart          SoundToggleWidget
│
├── data/
│   └── dialogue_service.dart      DialogueService
│
└── game/
    ├── audio_service.dart         AudioService
    └── audio_state.dart           AudioState (ChangeNotifier) + AudioStateScope (InheritedNotifier)

assets/
├── images/intro/          cover.webp, ghost_glow_01–04.webp,
│                          crossroads_bg.webp, party_01–04.webp,
│                          dragon_fly_01–06.webp, dragon_point_01–04.webp,
│                          wizard_sign.webp, yaga_sign.webp, pumpkin_glow.webp
├── audio/                 footsteps.mp3, crowd_laughter.mp3
└── data/                  dialogue.json
```

### Data Flow

```
┌─────────────────────────────────────────────────────────────┐
│                        MaterialApp                          │
│  routes: '/' → TitleScreen                                  │
│          '/intro' → IntroScreen                             │
│          '/crossroads' → CrossroadsScreen                   │
│          '/wizard' → WizardPlaceholderScreen                │
│          '/yaga' → YagaPlaceholderScreen                    │
└───────────────────────────┬─────────────────────────────────┘
                            │ AudioStateScope (InheritedNotifier)
                            ▼
                        AudioState
                     (isSoundOn: bool)
                       persisted via
                     shared_preferences
                            │
             ┌──────────────┴──────────────┐
             ▼                             ▼
         AudioService                DialogueService
   (wraps audioplayers,           (loads dialogue.json,
    respects isSoundOn,           returns key or key-string
    enforces no-autoplay)              fallback)
             │                             │
     used by screens              used by all screens
```

The `AudioState` is a `ChangeNotifier` placed at the root of the widget tree via `AudioStateScope`, a custom `InheritedNotifier<AudioState>` defined in `lib/game/audio_state.dart` — **no extra packages needed**. Every screen reads it with `AudioStateScope.of(context)`.

`DialogueService` is a plain singleton (not a `ChangeNotifier`); screens call it with `await DialogueService.instance.get(key)` once during `initState`.

---

## Components and Interfaces

### Routes — `lib/main.dart`

```dart
// Route name constants
abstract class Routes {
  static const title      = '/';
  static const intro      = '/intro';
  static const crossroads = '/crossroads';
  static const wizard     = '/wizard';
  static const yaga       = '/yaga';
}
```

`main()` wraps the app in an `AudioStateScope` so every screen can reach the `AudioState`:

```dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final audioState = AudioState();
  await audioState.init();          // restores persisted preference
  runApp(
    AudioStateScope(
      notifier: audioState,
      child: const HexAndHerbApp(),
    ),
  );
}
```

---

### DialogueService — `lib/data/dialogue_service.dart`

Loads `assets/data/dialogue.json` once and caches the decoded map.

```dart
class DialogueService {
  DialogueService._();
  static final DialogueService instance = DialogueService._();

  Map<String, dynamic>? _cache;

  /// Call once at app start (or lazily on first use).
  Future<void> load() async { … }

  /// Returns the string for [key].
  /// Falls back to the key itself if missing or malformed.
  /// Logs a debug message for every missing key.
  String get(String key) { … }
}
```

`dialogue.json` is a flat key-value map:

```json
{
  "title.play_button":         "Play",
  "intro.skip_button":         "Skip",
  "crossroads.wizard_sign":    "To the Wizard",
  "crossroads.yaga_sign":      "To Baba Yaga",
  "crossroads.locked_tooltip": "Opens later…",
  "wizard.coming_soon":        "The Wizard's Workshop — coming soon",
  "yaga.coming_soon":          "Baba Yaga's Hut — coming soon",
  "placeholder.back_button":   "Back",
  "sound.on":                  "Sound on",
  "sound.off":                 "Sound off"
}
```

---

### AudioState — `lib/game/audio_state.dart`

```dart
class AudioState extends ChangeNotifier {
  static const _prefKey = 'sound_on';

  bool _isSoundOn = true;
  bool get isSoundOn => _isSoundOn;

  /// Loads the persisted preference; defaults to true.
  Future<void> init() async { … }

  /// Toggles sound and persists the new state.
  Future<void> toggle() async { … }
}

/// Provides [AudioState] to the widget tree using Flutter's built-in
/// InheritedNotifier — no extra packages required.
class AudioStateScope extends InheritedNotifier<AudioState> {
  const AudioStateScope({
    super.key,
    required AudioState notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// Returns the [AudioState] from the nearest [AudioStateScope] ancestor.
  static AudioState of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AudioStateScope>()!
        .notifier!;
  }
}
```

---

### AudioService — `lib/game/audio_service.dart`

Wraps `audioplayers`. Enforces two rules:
1. Never plays before the first `allowPlayback()` call (which TitleScreen triggers on Play tap).
2. Respects `AudioState.isSoundOn`.

**MP3 is used instead of OGG for Safari/iOS compatibility.**

```dart
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  bool _playbackAllowed = false;

  /// Called once when the player taps Play. Unblocks playback.
  void allowPlayback() { _playbackAllowed = true; }

  /// Plays [assetPath] (e.g. 'assets/audio/footsteps.mp3').
  /// Does nothing if _playbackAllowed is false or isSoundOn is false.
  /// Logs if the file is missing (caught as PlatformException).
  Future<void> play(String assetPath, AudioState audioState) async { … }

  Future<void> stop() async { … }
}
```

#### Package: audioplayers 5.2.1

- Pin in `pubspec.yaml` as: `audioplayers: 5.2.1`
- Confirmed compatible with Flutter 3.13.9 / Dart 3.1.5.
- Do **NOT** run `flutter pub upgrade` — the version is pinned.
- Before writing any audio code in a task, run `flutter pub get` to ensure the dependency is fetched.
- MP3 is used (not OGG) for Safari/iOS compatibility; `audioplayers_web 4.1.0` (resolved transitively) supports MP3 on the web.

---

### FrameAnimationWidget — `lib/widgets/frame_animation.dart`

Cycles a numbered list of image asset paths at a given frame rate. Falls back to `PlaceholderWidget` for any frame whose asset cannot be loaded.

```dart
class FrameAnimationWidget extends StatefulWidget {
  const FrameAnimationWidget({
    super.key,
    required this.frames,           // ['assets/images/intro/ghost_glow_01.webp', …]
    required this.fps,              // e.g. 6
    this.loop = true,
    this.onComplete,                // called when last frame shown (loop=false)
    this.placeholderColor = Colors.teal,
    this.placeholderLabel = 'Animation',
    this.width,
    this.height,
  });

  final List<String> frames;
  final double fps;
  final bool loop;
  final VoidCallback? onComplete;
  final Color placeholderColor;
  final String placeholderLabel;
  final double? width;
  final double? height;

  @override
  State<FrameAnimationWidget> createState() => _FrameAnimationWidgetState();
}
```

Internally uses a `Ticker` (via `SingleTickerProviderStateMixin`) to advance `_frameIndex` at `1 / fps` intervals. Each frame is displayed with `Image.asset`; if the asset throws an error, the error builder returns `PlaceholderWidget`.

---

### PlaceholderWidget — `lib/widgets/placeholder_asset.dart`

```dart
class PlaceholderWidget extends StatelessWidget {
  const PlaceholderWidget({
    super.key,
    required this.label,
    this.color = Colors.purple,
    this.width,
    this.height,
  });

  final String label;
  final Color color;
  final double? width;
  final double? height;
  …
}
```

Also logs the missing asset in `debugPrint` when first built (guarded by `kDebugMode`).

---

### SoundToggleWidget — `lib/widgets/sound_toggle.dart`

```dart
class SoundToggleWidget extends StatelessWidget {
  const SoundToggleWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final audioState = AudioStateScope.of(context);
    final tooltip = DialogueService.instance
        .get(audioState.isSoundOn ? 'sound.on' : 'sound.off');
    return IconButton(
      tooltip: tooltip,
      icon: Icon(audioState.isSoundOn ? Icons.volume_up : Icons.volume_off),
      onPressed: () => AudioStateScope.of(context).toggle(),
    );
  }
}
```

---

## Data Models

### `DialogueEntry` (internal)

`DialogueService` stores a `Map<String, String>`. No explicit model class is needed; the service exposes `String get(String key)`.

### `IntroStep` (enum)

Drives the `IntroScreen` state machine.

```dart
enum IntroStep {
  darkness,        // black screen, footsteps starting
  ghostReveal,     // ghost frame animation fading in
  sceneReveal,     // crossroads bg fading in (opacity 0 → 1)
  partyLoop,       // party animation looping
  dragonFlyUp,     // dragon fly-up frames
  dragonGesture,   // dragon pointing left/right frames
  fadeToPath,      // 0.5s opacity fade out to CrossroadsScreen
}
```

### `AssetManifestEntry` (conceptual, not a runtime class)

Used only in this design doc. See Asset Manifest section below.

---

## Screen Designs

### 1. TitleScreen — `lib/screens/title_screen.dart`

**Widget tree:**

```
Scaffold
└── Stack
    ├── SizedBox.expand
    │   └── Image.asset('assets/images/intro/cover.webp')
    │       errorBuilder → PlaceholderWidget(color: darkPurple, label: 'Cover Art')
    ├── Positioned(top-right)
    │   └── SoundToggleWidget
    └── Center
        └── Column
            ├── (loading indicator shown while assets load)
            └── ElevatedButton                  ← Play button
                label: DialogueService.get('title.play_button')
```

**Preloading:** In `initState`, precache the first frame of the intro sequence:

```dart
Future<void> _precacheIntroFirst() async {
  await precacheImage(
    const AssetImage('assets/images/intro/ghost_glow_01.webp'),
    context,
  );
}
```

**Tapping Play:**
1. Call `AudioService.instance.allowPlayback()`.
2. `Navigator.pushNamed(context, Routes.intro)`.

---

### 2. IntroScreen — `lib/screens/intro_screen.dart`

The most complex screen. A single `StatefulWidget` with `TickerProviderStateMixin`.

**Widget tree:**

```
Scaffold(backgroundColor: Colors.black)
└── Stack
    ├── FrameAnimationWidget(frames: crossroads_bg frames, loop: false)  ← scene
    │     opacity driven by _sceneOpacity animation
    ├── FrameAnimationWidget(frames: ghost_glow frames, loop: false)
    │     opacity driven by _ghostOpacity animation
    ├── FrameAnimationWidget(frames: party frames, loop: true)
    │     visible only during partyLoop/dragonFlyUp steps
    ├── FrameAnimationWidget(frames: dragon_fly frames, loop: false)
    │     visible only during dragonFlyUp step
    ├── FrameAnimationWidget(frames: dragon_point frames, loop: false)
    │     visible only during dragonGesture step
    ├── Positioned(top-right) → SoundToggleWidget
    └── Positioned(bottom-right) → Skip button
            label: DialogueService.get('intro.skip_button')
```

**State machine:**

```
darkness (t=0)
  │  play footsteps.mp3
  │  after 0.5 s
  ▼
ghostReveal
  │  AnimationController: opacity 0 → 1 over 1 s
  │  FrameAnimationWidget ghost_glow frames (fps=6, loop=false, onComplete→)
  ▼
sceneReveal
  │  AnimationController: opacity 0 → 1 over 2 s
  │  play crowd_laughter.mp3 when opacity reaches 1
  ▼
partyLoop
  │  FrameAnimationWidget party frames (fps=4, loop=true)
  │  start Timer(const Duration(milliseconds: 3500), ...)
  │  step advances to dragonFlyUp only when timer fires
  │  (FrameAnimationWidget continues looping until then)
  ▼
dragonFlyUp
  │  FrameAnimationWidget dragon_fly frames (fps=8, loop=false, onComplete→)
  ▼
dragonGesture
  │  FrameAnimationWidget dragon_point frames (fps=6, loop=false, onComplete→)
  ▼
fadeToPath
  │  AnimationController: opacity 1 → 0 over 0.5 s
  │  on complete: Navigator.pushReplacementNamed(context, Routes.crossroads)
```

**Timing summary:**

| Step | Duration | Notes |
|---|---|---|
| darkness | 0.5 s | footsteps audio starts |
| ghostReveal | ≤ 1 s | ghost frame anim |
| sceneReveal | 2 s | opacity fade |
| partyLoop | ≥ 3.5 s | wall-clock timer, not frame count |
| dragonFlyUp | depends on frames (~0.75 s at 8 fps × 6 frames) | |
| dragonGesture | depends on frames (~0.67 s at 6 fps × 4 frames) | |
| fadeToPath | 0.5 s | transitions to CrossroadsScreen |

**Skip button:** Always visible (z-order above animations). Tapping calls:

```dart
void _onSkip() {
  _stopAllControllers();
  Navigator.pushReplacementNamed(context, Routes.crossroads);
}
```

---

### 3. CrossroadsScreen — `lib/screens/crossroads_screen.dart`

**Widget tree:**

```
Scaffold
└── Stack
    ├── SizedBox.expand
    │   └── Image.asset('assets/images/intro/crossroads_bg.webp')
    │       errorBuilder → PlaceholderWidget(color: orange, label: 'Crossroads Scene')
    ├── Positioned(top-right) → SoundToggleWidget
    ├── _PathSign(                          ← left — Wizard
    │     label: dialogue.get('crossroads.wizard_sign'),
    │     assetPath: 'assets/images/intro/wizard_sign.webp',
    │     onTap: () => Navigator.pushNamed(context, Routes.wizard),
    │   )
    ├── _PathSign(                          ← right — Baba Yaga
    │     label: dialogue.get('crossroads.yaga_sign'),
    │     assetPath: 'assets/images/intro/yaga_sign.webp',
    │     onTap: () => Navigator.pushNamed(context, Routes.yaga),
    │   )
    └── Tooltip(                            ← straight — locked pumpkin
          message: dialogue.get('crossroads.locked_tooltip'),
          child: IgnorePointer(
            child: Image.asset('assets/images/intro/pumpkin_glow.webp',
              errorBuilder: → PlaceholderWidget(yellow, 'Locked Path')),
          ),
        )
```

`_PathSign` is a private widget: renders sign image (or placeholder) with an overlaid text label and `GestureDetector`.

---

### 4. WizardPlaceholderScreen — `lib/screens/wizard_placeholder_screen.dart`

```
Scaffold
└── Center
    └── Column
        ├── Text(dialogue.get('wizard.coming_soon'))
        ├── SoundToggleWidget
        └── ElevatedButton
              label: dialogue.get('placeholder.back_button')
              onPressed: Navigator.pop(context)
```

---

### 5. YagaPlaceholderScreen — `lib/screens/yaga_placeholder_screen.dart`

Same structure as WizardPlaceholderScreen, using key `yaga.coming_soon`.

---

## Intro Sequence State Machine (Detail)

```dart
// IntroScreen._step drives all conditional rendering
IntroStep _step = IntroStep.darkness;

void _advance(IntroStep next) {
  if (!mounted) return;
  setState(() => _step = next);
}

// Each AnimationController is disposed in dispose()
late final AnimationController _ghostFade;   // 1000 ms
late final AnimationController _sceneFade;   // 2000 ms
late final AnimationController _exitFade;    // 500 ms
```

Transitions between steps are triggered by `AnimationController.addStatusListener` callbacks and `FrameAnimationWidget.onComplete` callbacks.

---

## Error Handling

| Failure | Behaviour |
|---|---|
| Missing image asset | `Image.asset` errorBuilder returns `PlaceholderWidget`; `debugPrint` logs path |
| Missing audio asset | `AudioService.play()` catches `PlatformException`, logs path, continues |
| Missing/malformed `dialogue.json` | `DialogueService.get(key)` returns `key` literal, logs warning |
| Navigation to unknown route | `MaterialApp.onUnknownRoute` returns a minimal error screen |

---

## Asset Manifest

All assets must be declared in `pubspec.yaml` under `flutter: → assets:`. Art assets are to be supplied by the author; until then each entry is replaced by `PlaceholderWidget`.

### Images — `assets/images/intro/`

| File | Size target | Used by | Placeholder color |
|---|---|---|---|
| `cover.webp` | ≤ 400 KB | TitleScreen | dark-purple `#2D1B4E` |
| `crossroads_bg.webp` | ≤ 400 KB | IntroScreen, CrossroadsScreen | orange `#FF8C00` |
| `ghost_glow_01.webp` … `ghost_glow_04.webp` | ≤ 150 KB each | IntroScreen | white `#FFFFFF` |
| `party_01.webp` … `party_04.webp` | ≤ 150 KB each | IntroScreen | yellow `#FFD700` |
| `dragon_fly_01.webp` … `dragon_fly_06.webp` | ≤ 150 KB each | IntroScreen | teal `#008080` |
| `dragon_point_01.webp` … `dragon_point_04.webp` | ≤ 150 KB each | IntroScreen | teal `#008080` |
| `wizard_sign.webp` | ≤ 150 KB | CrossroadsScreen | blue `#4169E1` |
| `yaga_sign.webp` | ≤ 150 KB | CrossroadsScreen | green `#228B22` |
| `pumpkin_glow.webp` | ≤ 150 KB | CrossroadsScreen | yellow `#FFD700` |

### Audio — `assets/audio/`

| File | Used by | Fallback |
|---|---|---|
| `footsteps.mp3` | IntroScreen (darkness step) | silent, log |
| `crowd_laughter.mp3` | IntroScreen (sceneReveal complete) | silent, log |

### Data — `assets/data/`

| File | Used by |
|---|---|
| `dialogue.json` | All screens via `DialogueService` |

---

## `dialogue.json` Key List

| Key | Default English value |
|---|---|
| `title.play_button` | `Play` |
| `intro.skip_button` | `Skip` |
| `crossroads.wizard_sign` | `To the Wizard` |
| `crossroads.yaga_sign` | `To Baba Yaga` |
| `crossroads.locked_tooltip` | `Opens later…` |
| `wizard.coming_soon` | `The Wizard's Workshop — coming soon` |
| `yaga.coming_soon` | `Baba Yaga's Hut — coming soon` |
| `placeholder.back_button` | `Back` |
| `sound.on` | `Sound on` |
| `sound.off` | `Sound off` |

---

## Responsive Layout

All screens use `LayoutBuilder` or `MediaQuery` to adapt between narrow (320 px) and wide (1280 px) viewports:

- Cover image and path signs use `BoxFit.contain` so nothing is cropped.
- Play button, Skip button, and Sound toggle use minimum touch targets of 44 × 44 px (WCAG 2.5.5).
- `CrossroadsScreen` uses a `FittedBox` wrapping its `Stack` so all three path affordances remain visible at any width.
- Placeholder shapes scale with their parent via `SizedBox.expand`.

---

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

---

### Property 1: Dialogue lookup correctness

*For any* key that exists in the loaded dialogue map and *any* string value associated with that key, `DialogueService.get(key)` returns exactly that string value.

**Validates: Requirements 1.3, 5.3, 6.2, 6.3, 6.5, 7.3, 7.4, 8.2, 10.1**

---

### Property 2: Dialogue fallback to key string

*For any* string that is NOT a key in the loaded dialogue map (including the case where the map is empty or the JSON is malformed), `DialogueService.get(key)` returns the key string itself unchanged.

**Validates: Requirements 10.2**

---

### Property 3: Sound toggle idempotence (round-trip)

*For any* initial `isSoundOn` value, applying `AudioState.toggle()` twice produces a value equal to the original `isSoundOn` value.

**Validates: Requirements 8.3**

---

### Property 4: Audio persistence round-trip

*For any* boolean value `b`, after calling `AudioState.toggle()` enough times to set `isSoundOn = b` and persisting the result, re-initializing a fresh `AudioState` (calling `AudioState.init()`) produces `isSoundOn == b`.

**Validates: Requirements 8.4**

---

### Property 5: Audio is blocked unless explicitly allowed and sound is on

*For any* asset path and *any* combination of `_playbackAllowed` and `isSoundOn` where at least one is `false`, calling `AudioService.play(assetPath, audioState)` does NOT invoke the underlying audio backend (no sound plays).

**Validates: Requirements 8.5, 8.6**

---

### Property 6: Skip button is always present during the intro

*For any* value of `IntroStep`, when `IntroScreen` is rendered in that step, the `SoundToggleWidget` Skip button widget is present and reachable in the widget tree (not obscured by an `IgnorePointer` or `Opacity(opacity: 0)`).

**Validates: Requirements 5.1, 5.4**

---

### Property 7: Sound toggle present on every game-start screen

*For every* screen in the game-start feature — `TitleScreen`, `IntroScreen`, `CrossroadsScreen`, `WizardPlaceholderScreen`, `YagaPlaceholderScreen` — the `SoundToggleWidget` is present in the widget tree when the screen is rendered.

**Validates: Requirements 8.1**

---

### Property 8: Party animation minimum duration before dragon step

*For any* party animation configuration, `IntroScreen` does NOT advance to `IntroStep.dragonFlyUp` before 3500 ms have elapsed since entering `IntroStep.partyLoop`.

**Validates: Requirements 4.1**

---

## Testing Strategy

### Approach

The game-start feature spans UI rendering, navigation, state management, and audio. Testing uses two complementary layers:

- **Unit tests** — verify specific behaviors, edge cases, and pure logic in isolation
- **Widget tests** — verify rendered widget trees, navigation events, and interaction handling
- **Property-based tests** — verify universal properties (Properties 1–8 above) across many generated inputs

PBT is appropriate here because several core behaviors (dialogue lookup, audio blocking, persistence) are pure functions or close to it, with large meaningful input spaces. UI-heavy criteria (layout responsiveness, animation timing visuals) are addressed by widget tests with concrete examples.

### Property-Based Testing

**Library:** A tiny custom property-test helper at `test/helpers/prop_test.dart`:

```dart
/// Runs [body] [iterations] times, passing a seeded [Random] on each call.
/// Seeds are derived as [seed] + iteration index so failures are reproducible.
/// Throws a [TestFailure] annotated with the failing iteration index on failure.
void propTest(
  String name,
  void Function(Random) body, {
  int iterations = 100,
  int seed = 42,
}) {
  for (var i = 0; i < iterations; i++) {
    body(Random(seed + i));
  }
}
```

Each property test runs a **minimum of 100 iterations** with varied seeded inputs.

Tag format for each test: `// Feature: game-start, Property N: <property_title>`

| Property | Input generators | Iterations |
|---|---|---|
| 1 — Dialogue lookup | arbitrary (key, value) string pairs | 100 |
| 2 — Dialogue fallback | arbitrary string keys absent from the map | 100 |
| 3 — Toggle idempotence | arbitrary initial bool | 100 |
| 4 — Persistence round-trip | arbitrary bool | 100 |
| 5 — Audio blocked | arbitrary (assetPath, playbackAllowed, isSoundOn) | 100 |
| 6 — Skip always present | all 7 IntroStep enum values (exhaustive) | 7 |
| 7 — Sound toggle on all screens | all 5 screen types (exhaustive) | 5 |
| 8 — Party min 3500 ms | wall-clock timer (fixed 3500 ms constraint, verified with fake timers) | 100 |

Properties 6 and 7 enumerate a finite set; exhaustive coverage is achievable and preferred over random sampling.

### Unit Tests (key examples and edge cases)

| Test | Criterion |
|---|---|
| TitleScreen renders loading indicator while assets load | 1.4 |
| TitleScreen cover image replaced by PlaceholderWidget when asset missing | 1.2 |
| Tapping Play calls `allowPlayback()` then navigates to `/intro` | 2.1 |
| IntroScreen starts in `IntroStep.darkness` | 2.2 |
| Footsteps audio missing → sequence continues silently | 2.3 |
| Ghost fade controller duration ≤ 1000 ms | 3.1 |
| Scene fade controller duration == 2000 ms | 3.2 |
| Missing crossroads bg frame renders PlaceholderWidget orange "Crossroads Scene" | 3.3 |
| Scene fade complete → `AudioService.play(crowd_laughter.mp3)` called | 3.4 |
| Dragon fly-up complete → step advances to `dragonGesture` | 4.2 |
| Dragon gesture complete → exit fade fires (500 ms) → navigates to `/crossroads` | 4.3 |
| Missing dragon frame renders PlaceholderWidget teal "Dragon" | 4.4 |
| Tapping Skip from any step → navigates to `/crossroads` | 5.2 |
| CrossroadsScreen has wizard sign, yaga sign, pumpkin | 6.1 |
| Tapping pumpkin area does NOT navigate | 6.4 |
| Tapping left path → navigates to `/wizard` | 7.1 |
| Tapping right path → navigates to `/yaga` | 7.2 |
| Tapping Back on placeholder screen → Navigator.pop | 7.5 |
| With sound on, tapping Play → footsteps.mp3 plays at IntroScreen init | 8.7 |
| AudioState.init() with no persisted key → isSoundOn defaults to true | 8.4 (default) |
| Missing path sign → PlaceholderWidget rendered | 6.6 |

### Test File Location

```
test/
├── helpers/
│   └── prop_test.dart               (custom property-test runner)
├── data/
│   └── dialogue_service_test.dart   (Properties 1, 2 + unit tests)
├── game/
│   ├── audio_state_test.dart        (Properties 3, 4)
│   └── audio_service_test.dart      (Property 5)
├── widgets/
│   ├── frame_animation_test.dart    (placeholder fallback, onComplete callback)
│   ├── sound_toggle_test.dart       (Property 7 partial — widget renders)
│   └── placeholder_widget_test.dart (renders color + label)
└── screens/
    ├── title_screen_test.dart       (unit + widget tests)
    ├── intro_screen_test.dart       (Properties 6, 8 + unit tests)
    ├── crossroads_screen_test.dart  (unit + widget tests)
    └── placeholder_screens_test.dart (wizard + yaga placeholder screens)
```
