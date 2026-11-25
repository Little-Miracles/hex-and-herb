// Rubber panels (25 Nov): the texts and cards of the rope stage, the Academy
// and the intro scale with their width and never overflow on a 320 px phone
// or a 1280 px laptop.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/academy_prefs.dart';
import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/data/image_anchors.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/academy_screen.dart';
import 'package:hex_and_herb/screens/intro_screen.dart';
import 'package:hex_and_herb/widgets/rope_stage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/no_overflow.dart';
import '../helpers/quiet_fonts.dart';
import '../helpers/road_rig.dart';

const _sizes = [Size(320, 640), Size(1280, 800)];

Future<void> _prepare(WidgetTester t) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  VoiceService.instance.backend = SilentVoice();
  addTearDown(t.view.reset);
  ignoreTopBarOverflow();
  await t.runAsync(() async {
    await DialogueService.instance.load();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    await JournalState.instance.load();
    await ArtifactsState.instance.load();
    await ImageAnchors.instance.load();
  });
}

Future<void> _show(WidgetTester t, Size size, Widget screen) async {
  t.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  await t.pumpWidget(LanguageScope(
    notifier: LanguageState(),
    child: AudioStateScope(
      notifier: AudioState(),
      child: MaterialApp(
        home: screen,
        onGenerateRoute: (s) => MaterialPageRoute<void>(
            settings: s, builder: (_) => const Scaffold()),
      ),
    ),
  ));
}

Future<void> _run(WidgetTester t, int ms) async {
  for (var i = 0; i < ms; i += 100) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _leave(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 15));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('RopeStage does not overflow', (t) async {
    await quietFonts(() async {
      for (final size in _sizes) {
        await pumpRoad(t, size);
        await pumpFor(t, 4000);
        expect(find.byType(RopeStage), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'at ${size.width}');
        await leaveRoad(t);
      }
    });
  });

  // Waits (fonts load in real time) until [done] finds something.
  Future<void> waitFor(WidgetTester t, Finder done) async {
    for (var i = 0; i < 150 && done.evaluate().isEmpty; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(done, findsWidgets);
  }

  testWidgets('AcademyScreen does not overflow', (t) async {
    await quietFonts(() async {
      await _prepare(t);
      for (final size in _sizes) {
        // First visit: the unrolled scroll with its text, then the speech
        // bubble under the book.
        SharedPreferences.setMockInitialValues({});
        await _show(t, size, const AcademyScreen());
        await waitFor(t, find.text('Skip'));
        await _run(t, 1000);
        await t.tap(find.text('Skip').first);
        await _run(t, 3000);
        await waitFor(t, find.text('Open your book'));
        expect(t.takeException(), isNull, reason: 'first visit ${size.width}');
        await _leave(t);
        // Returning visit: the whole text stands on the parchment.
        SharedPreferences.setMockInitialValues({});
        await t.runAsync(AcademyPrefs.markCompleted);
        await _show(t, size, const AcademyScreen());
        await waitFor(t, find.byType(SingleChildScrollView));
        await _run(t, 1000);
        expect(t.takeException(), isNull, reason: 'returning ${size.width}');
        await _leave(t);
      }
    });
  });

  testWidgets('IntroScreen does not overflow', (t) async {
    await quietFonts(() async {
      await _prepare(t);
      for (final size in _sizes) {
        await _show(t, size, const IntroScreen());
        await _run(t, 6000);
        expect(t.takeException(), isNull, reason: 'at ${size.width}');
        await _leave(t);
      }
    });
  });
}
