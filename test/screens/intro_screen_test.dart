// Spec game-start, task 7.5: the intro.
//
// The intro was rewritten by later specs (crossroads-intro-and-spell and the
// ones after it). The step names of the first version (partyLoop,
// dragonFlyUp, dragonGesture ...) no longer exist; the tests below check the
// same promises against the current story: darkness first, a Skip button
// that is always there and leads to the crossroads, and a party animation
// that lasts at least 3500 ms.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/data/image_anchors.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/frame_cache.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/main.dart' show Routes;
import 'package:hex_and_herb/screens/intro_screen.dart';
import 'package:hex_and_herb/widgets/cover_frames.dart';
import 'package:hex_and_herb/widgets/intro_effects.dart';
import 'package:hex_and_herb/widgets/story_bubble.dart';

import '../helpers/quiet_fonts.dart';

class _SilentBackend implements VoiceBackend {
  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {}
  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {}
  @override
  Future<void> stop() async {}
}

class _Routes extends NavigatorObserver {
  final List<String?> names = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      names.add(route.settings.name);
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      names.add(newRoute?.settings.name);
}

Future<void> _prepare(WidgetTester tester) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  VoiceService.instance.backend = _SilentBackend();
  await tester.runAsync(() async {
    await DialogueService.instance.load();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    await JournalState.instance.load();
    await ArtifactsState.instance.load();
    await ImageAnchors.instance.load();
  });
}

Future<_Routes> _pumpIntro(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1280, 800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await _prepare(tester);
  final routes = _Routes();
  await tester.pumpWidget(LanguageScope(
    notifier: LanguageState(),
    child: AudioStateScope(
      notifier: AudioState(),
      child: MaterialApp(
        navigatorObservers: [routes],
        home: const IntroScreen(),
        onGenerateRoute: (s) => MaterialPageRoute<void>(
            settings: s, builder: (_) => const Scaffold()),
      ),
    ),
  ));
  return routes;
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 15));
}

final Finder _skip = find.widgetWithText(TextButton, 'Skip');

/// The Skip button is on screen, can be tapped and is not faded out.
void _expectSkipUsable(WidgetTester tester, String when) {
  expect(_skip, findsOneWidget, reason: 'Skip missing $when');
  for (final w in tester
      .widgetList<IgnorePointer>(
          find.ancestor(of: _skip, matching: find.byType(IgnorePointer)))
      .toList()) {
    expect(w.ignoring, isFalse, reason: 'Skip is behind IgnorePointer $when');
  }
  for (final w in tester
      .widgetList<Opacity>(
          find.ancestor(of: _skip, matching: find.byType(Opacity)))
      .toList()) {
    expect(w.opacity, greaterThan(0), reason: 'Skip is invisible $when');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the intro starts in the dark: no ghost, no speech bubble yet',
      (tester) async {
    await _pumpIntro(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(GhostFlight), findsNothing);
    expect(find.byType(CoverFrames), findsNothing);
    await _leave(tester);
  });

  // Feature: game-start, Property 6: Skip button always present during intro
  // **Validates: Requirements 5.1, 5.4**
  // The story steps depend on frame loading and the player's taps, so the
  // test lets the real story run (the dark walk, the ghost, the ripples, the
  // first speech bubble; later steps wait for the player's taps) and checks
  // Skip after every frame. The Skip button sits in the screen's build method
  // outside any per-step branch, so it cannot depend on the step.
  testWidgets('Property 6: Skip is present and tappable in every step '
      'the story reaches', (tester) => quietFonts(() async {
    await _pumpIntro(tester);
    var sawGhost = false;
    var sawBubble = false;
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 250));
      _expectSkipUsable(tester, 'at ${(i + 1) * 250} ms');
      if (find.byType(GhostFlight).evaluate().isNotEmpty) sawGhost = true;
      if (find.byType(BubbleStage).evaluate().isNotEmpty) sawBubble = true;
    }
    expect(sawGhost, isTrue, reason: 'the story should have reached the ghost');
    expect(sawBubble, isTrue, reason: 'and the first speech bubble');
    await _leave(tester);
  }));

  testWidgets('tapping Skip jumps to the crossroads, from the first second',
      (tester) => quietFonts(() async {
    final routes = await _pumpIntro(tester);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(_skip);
    await tester.pump();
    expect(routes.names.last, Routes.crossroads);
    await _leave(tester);
  }));

  // Feature: game-start, Property 8: Party animation minimum 3500 ms duration
  // **Validates: Requirement 4.1**
  group('Property 8: the party animation lasts at least 3500 ms', () {
    test('its frames and frame rate give at least 3500 ms', () {
      final ms = kPartyFrames.length / kPartyFps * 1000;
      expect(ms, greaterThanOrEqualTo(3500));
    });

    testWidgets('the widget the intro uses completes no earlier', (tester) async {
      var done = false;
      await tester.pumpWidget(MaterialApp(
        home: CoverFrames(
          frames: kPartyFrames,
          fps: kPartyFps,
          onComplete: () => done = true,
        ),
      ));
      await tester.pump(const Duration(milliseconds: 3499));
      expect(done, isFalse);
      await tester.pump(const Duration(milliseconds: 2000));
      expect(done, isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
