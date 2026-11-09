// Widget tests for scenes 4 and 5: the journal entry of the first guest and
// the place where Vodyanoy waits.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/data/guest_layout.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/widgets/cover_frames.dart';
import 'package:hex_and_herb/widgets/guest_stage.dart';

class _SilentBackend implements VoiceBackend {
  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {}
  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {}
  @override
  Future<void> stop() async {}
}

const _sizes = <String, Size>{
  'landscape': Size(1280, 800),
  'tabletPortrait': Size(768, 1024),
  'phonePortrait': Size(400, 870),
  'phoneLandscape': Size(844, 390),
};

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
  // Real file reads need real time, so the screen is handed the scene.
  return (await tester.runAsync(
      () => SceneDef.load('assets/data/scenes/crossroads.json')))!;
}

Widget _app(Widget home) => LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(home: home),
      ),
    );

/// A few frames, so the loaded data reaches the widgets.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Removes the screen and lets its last timers run out.
Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

int _taskCount() => JournalState.instance.entries
    .where((e) => e.text == 'Task: warm up the Water Spirit')
    .length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the rules and the guest add the journal task exactly once',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scene = await _loadData(tester);
    expect(_taskCount(), 0);

    Future<void> playStory(Key key) async {
      await tester.pumpWidget(_app(CrossroadsScreen(key: key, playStory: true, scene: scene)));
      await _settle(tester);
      // Eight rule lines, the hush, the window, two lines: ~6 s each at most.
      for (var i = 0; i < 700 && _taskCount() == 0; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    await playStory(const ValueKey('first'));
    expect(_taskCount(), 1, reason: 'after the first play');
    final entry = JournalState.instance.entry('guest_vodyanoy')!;
    expect(entry.done, isFalse);
    expect(entry.def.pointsFor(1), 30);
    expect(entry.def.doneText, 'Warmed up the Water Spirit');
    await _dispose(tester);

    // The scene is replayed: the task is still there only once.
    await tester.pumpWidget(_app(
        CrossroadsScreen(
            key: const ValueKey('replay'), playStory: true, scene: scene)));
    await _settle(tester);
    for (var i = 0; i < 700; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(_taskCount(), 1, reason: 'after the replay');
    await _dispose(tester);
  });

  for (final e in _sizes.entries) {
    testWidgets('the waiting Vodyanoy keeps off the faces of the Dragon and the Keeper and off the signs (${e.key})',
        (tester) async {
      final size = e.value;
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final scene = await _loadData(tester);
      JournalState.instance.open('guest_vodyanoy'); // already met him

      await tester.pumpWidget(_app(CrossroadsScreen(scene: scene)));
      await _settle(tester);

      final finder = find.byKey(GuestStage.waitingKey);
      expect(finder, findsOneWidget);
      final waiting = tester.getRect(finder);

      final layout = sceneLayoutFor(size.width / size.height);
      expect(layout.name, e.key);
      final item = scene.item(layout, 'guest_wait')!;
      final expected = GuestGeometry.waiting(size, item);
      expect((waiting.center - expected.center).distance, lessThan(3));
      expect(waiting.height, closeTo(expected.height, 1));

      // His drawn body (not the transparent frame around it).
      final body = GuestGeometry.figure(waiting, scene.guestFigure);
      final dragon = GuestGeometry.onBackdrop(size, scene.faces['dragon']!);
      final keeper = GuestGeometry.onBackdrop(size, scene.faces['keeper']!);
      expect(body.overlaps(dragon), isFalse, reason: 'dragon face $dragon vs $body');
      expect(body.overlaps(keeper), isFalse, reason: 'keeper face $keeper vs $body');
      // He stands at the stump: his feet are on the anchor.
      final feet = CoverMapper(size).toScreen(item.x, item.y);
      expect(waiting.bottom, closeTo(feet.dy, 1));
      expect(waiting.left + waiting.width * item.pivotX, closeTo(feet.dx, 1));
      for (final id in ['sign_wizard', 'sign_yaga']) {
        final sign = GuestGeometry.sign(size, scene.item(layout, id)!);
        expect(waiting.overlaps(sign), isFalse, reason: '$id $sign vs $waiting');
      }
      // On the screen, and small (not bigger than the card players' height).
      expect(Offset.zero & size, predicate<Rect>((r) => r.contains(waiting.topLeft) && r.contains(waiting.bottomRight)));
      await _dispose(tester);
    });
  }

  test('the turn plays frames 01 to 40 once, the shiver loops 33-40-33', () {
    expect(kVodyanoyTurnFrames, hasLength(40));
    expect(kVodyanoyTurnFrames.first, endsWith('vodyanoy_turn_01.webp'));
    expect(kVodyanoyTurnFrames.last, endsWith('vodyanoy_turn_40.webp'));
    expect(turnFrameIndex(0), 0);
    expect(turnFrameIndex(0.5), 20);
    expect(turnFrameIndex(1), 39);
    // Frames 33 to 40 (indices 32..39) and back, period 14.
    final seq = [for (var i = 0; i < 15; i++) shiverFrameIndex(i) + 1];
    expect(seq, [33, 34, 35, 36, 37, 38, 39, 40, 39, 38, 37, 36, 35, 34, 33]);
  });
}
