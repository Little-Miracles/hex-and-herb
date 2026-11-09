// Widget tests for the path choice at the crossroads: the tapped sign decides
// the clip and the route, and a story run with random taps still plays exactly
// one clip and opens exactly one route.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/main.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/widgets/crossroads_props.dart';
import 'package:hex_and_herb/widgets/path_clip_player.dart';

import '../helpers/prop_test.dart';

class _SilentBackend implements VoiceBackend {
  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {}
  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {}
  @override
  Future<void> stop() async {}
}

/// Records the names of the routes pushed on top of the first one.
class _Recorder extends NavigatorObserver {
  final List<String> pushed = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final name = route.settings.name;
    if (name == Routes.yaga || name == Routes.wizard) pushed.add(name!);
  }
}

Future<SceneDef> _loadData(WidgetTester tester) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  VoiceService.instance.backend = _SilentBackend();
  await tester.runAsync(() async {
    await DialogueService.instance.load();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    await JournalState.instance.load();
  });
  return (await tester.runAsync(
      () => SceneDef.load('assets/data/scenes/crossroads.json')))!;
}

Widget _app(Widget home, _Recorder recorder) => LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(
          home: home,
          navigatorObservers: [recorder],
          onGenerateRoute: (s) => MaterialPageRoute<void>(
              settings: s, builder: (_) => const Scaffold()),
        ),
      ),
    );

Future<void> _pumpFor(WidgetTester tester, int ms, {int step = 100}) async {
  for (var t = 0; t < ms; t += step) {
    await tester.pump(Duration(milliseconds: step));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

/// The sign that points left leads to the Wizard, the other one to Baba Yaga.
Finder _sign(bool wizard) => find.byWidgetPredicate(
    (w) => w is Signpost && w.pointsLeft == wizard,
    skipOffstage: false);

/// Taps the sign even when it is hidden or covered (the tap then does nothing).
Future<void> _tapSign(WidgetTester tester, bool wizard) async {
  final f = _sign(wizard);
  if (f.evaluate().isEmpty) return;
  await tester.tapAt(tester.getCenter(f.first));
}

/// The frames of the clip on screen, or null when no clip is playing.
List<String>? _clipFrames(WidgetTester tester) {
  final f = find.byType(PathClipPlayer);
  if (f.evaluate().isEmpty) return null;
  return tester.widget<PathClipPlayer>(f).frames;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final wizard in [false, true]) {
    final name = wizard ? 'wizard' : 'yaga';
    testWidgets('the $name sign plays its clip and opens its route once',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final scene = await _loadData(tester);
      final recorder = _Recorder();
      await tester.pumpWidget(_app(
          CrossroadsScreen(
              startUnlocked: true,
              scene: scene,
              frameProbe: (_) async => true),
          recorder));
      await _pumpFor(tester, 500);
      expect(_clipFrames(tester), isNull);

      // A double tap is one choice.
      await _tapSign(tester, wizard);
      await _tapSign(tester, wizard);
      await _pumpFor(tester, 1500); // the light path runs, then the clip starts
      final frames = _clipFrames(tester);
      expect(frames, isNotNull);
      expect(frames, isNotEmpty);
      expect(frames!.every((f) => f.contains('path_${name}_')), isTrue);
      expect(recorder.pushed, isEmpty, reason: 'not before the clip is over');

      // The other sign, tapped during the clip, changes nothing.
      await _tapSign(tester, !wizard);
      await _pumpFor(tester, 8000);
      expect(recorder.pushed, [wizard ? Routes.wizard : Routes.yaga]);
      await _dispose(tester);
    });
  }

  // Same seeding as `propTest` (iteration i uses Random(seed + i)), but inside
  // `testWidgets`, because `propTest` registers a plain `test` that has no
  // WidgetTester and no fake clock to drive the real screen.
  testWidgets(
      'Feature: recipe-and-path-choice, Property 1: random taps during the '
      'story give exactly one clip and one route', (tester) async {
    // Validates: Requirements 1.17, 5.12, 5.13, 6.5, 6.6, 9.3
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scene = await _loadData(tester);
    for (var i = 0; i < 8; i++) {
      final seed = 42 + i;
      try {
        await _randomTapRun(tester, scene, Gen(Random(seed)), i);
      } catch (error, stack) {
        fail('Failed on iteration $i (seed $seed).\n$error\n$stack');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}

/// Plays the real story, tapping through its bubbles, and taps the signs at
/// random moments (before the story is over, twice in a row, during the clip).
Future<void> _randomTapRun(
    WidgetTester tester, SceneDef scene, Gen gen, int run) async {
  final recorder = _Recorder();
  final probed = <String>[];
  final seen = <List<String>>[]; // each clip that appeared on screen
  await tester.pumpWidget(_app(
      CrossroadsScreen(
          key: ValueKey('run$run'),
          playStory: true,
          scene: scene,
          frameProbe: (p) async {
            probed.add(p);
            return true;
          }),
      recorder));

  List<String>? last;
  var extra = 0; // steps after the route was opened
  for (var step = 0; step < 4000 && extra < 40; step++) {
    await tester.pump(const Duration(milliseconds: 250));
    // Tap through the story.
    final bubbles = find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('bubble_rect_'));
    if (bubbles.evaluate().isNotEmpty) {
      await tester.tap(bubbles.first, warnIfMissed: false);
    }
    // Random sign taps, some of them doubled.
    if (gen.random.nextInt(100) < 25) {
      final wizard = gen.boolean();
      await _tapSign(tester, wizard);
      if (gen.boolean()) await _tapSign(tester, wizard);
    }
    final now = _clipFrames(tester);
    if (now != null && last == null) seen.add(now);
    last = now;
    if (recorder.pushed.isNotEmpty) extra++;
  }

  expect(seen, hasLength(1), reason: 'one clip');
  final family = seen.single.first.contains('path_yaga_') ? 'yaga' : 'wizard';
  expect(seen.single.every((f) => f.contains('path_${family}_')), isTrue);
  expect(probed.where((p) => p.endsWith('_01.webp')), hasLength(1),
      reason: 'one clip was prepared');
  expect(recorder.pushed, [family == 'yaga' ? Routes.yaga : Routes.wizard],
      reason: 'one route, the one of the clip');
  await _dispose(tester);
}
