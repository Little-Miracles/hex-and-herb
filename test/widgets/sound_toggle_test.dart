// Spec game-start, task 7.6: Property 7, the sound toggle.
//
// The first version of the spec listed five screens (title, intro, crossroads
// and two placeholders). The placeholders are gone (the real Wizard road and
// Yaga road replaced them); today the toggle is part of the shared TopBar /
// corner controls, so this test pumps every screen that has one: title,
// intro, Academy, crossroads, Yaga road, Yaga hut, Wizard road and the lab.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/data/image_anchors.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/academy_screen.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/screens/intro_screen.dart';
import 'package:hex_and_herb/screens/title_screen.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/screens/yaga_hut_screen.dart';
import 'package:hex_and_herb/widgets/sound_toggle.dart';

import '../helpers/quiet_fonts.dart';
import '../helpers/road_rig.dart';
import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);

Finder get _toggle => find.byType(SoundToggleWidget);

class _SilentBackend implements VoiceBackend {
  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {}
  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {}
  @override
  Future<void> stop() async {}
}

/// Loads the shared data with real file access.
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

Widget _app(Widget home) => LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(home: home),
      ),
    );

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 15));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Feature: game-start, Property 7: Sound toggle present on every screen
  // **Validates: Requirement 8.1**

  // The Wizard tests come first: they settle the shared voice queue at their
  // end (see helpers/wizard_rig.dart), which the later tests rely on.
  testWidgets('Property 7: Wizard road', (tester) => quietFonts(() async {
        await pumpWizard(tester, _laptop);
        await tester.pump(const Duration(milliseconds: 200));
        expect(_toggle, findsOneWidget);
        await leaveWizard(tester);
      }));

  testWidgets('Property 7: Wizard lab', (tester) => quietFonts(() async {
        final rig = await makeWizardRig(tester, _laptop);
        await tester.pumpWidget(wizardApp(
            WizardLabScreen(config: rig.cfg, random: Random(1)), rig));
        await tester.pump(const Duration(milliseconds: 200));
        expect(_toggle, findsOneWidget);
        await leaveWizard(tester);
      }));

  testWidgets('Property 7: title screen', (tester) => quietFonts(() async {
        await tester.binding.setSurfaceSize(_laptop);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await _prepare(tester);
        await tester.pumpWidget(_app(const TitleScreen()));
        for (var i = 0; i < 100 && _toggle.evaluate().isEmpty; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(_toggle, findsOneWidget);
        await _leave(tester);
      }));

  testWidgets('Property 7: intro', (tester) => quietFonts(() async {
        await tester.binding.setSurfaceSize(_laptop);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await _prepare(tester);
        await tester.pumpWidget(_app(const IntroScreen()));
        await tester.pump(const Duration(milliseconds: 200));
        expect(_toggle, findsOneWidget);
        await _leave(tester);
      }));

  testWidgets('Property 7: Academy', (tester) => quietFonts(() async {
        await tester.binding.setSurfaceSize(_laptop);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await _prepare(tester);
        await tester.pumpWidget(_app(const AcademyScreen()));
        for (var i = 0; i < 100 && _toggle.evaluate().isEmpty; i++) {
          // The Academy waits for its fonts (up to 4 s) before it shows.
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(_toggle, findsOneWidget);
        await _leave(tester);
      }));

  testWidgets('Property 7: crossroads', (tester) => quietFonts(() async {
        await tester.binding.setSurfaceSize(_laptop);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await _prepare(tester);
        final scene = (await tester.runAsync(
            () => SceneDef.load('assets/data/scenes/crossroads.json')))!;
        await tester.pumpWidget(
            _app(CrossroadsScreen(startUnlocked: true, scene: scene)));
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(_toggle, findsOneWidget);
        await _leave(tester);
      }));

  testWidgets('Property 7: Yaga road', (tester) => quietFonts(() async {
        await pumpRoad(tester, _laptop);
        await tester.pump(const Duration(milliseconds: 200));
        expect(_toggle, findsOneWidget);
        await leaveRoad(tester);
      }));

  testWidgets('Property 7: Yaga hut', (tester) => quietFonts(() async {
        await tester.binding.setSurfaceSize(_laptop);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await prepareRoad(tester);
        final cfg = (await tester.runAsync(
            () => YagaRoadConfig.load(reload: true)))!;
        await tester.pumpWidget(_app(YagaHutScreen(config: cfg)));
        await tester.pump(const Duration(milliseconds: 200));
        expect(_toggle, findsOneWidget);
        await _leave(tester);
      }));

  testWidgets('the toggle switches the icon and the stored setting',
      (tester) => quietFonts(() async {
            await tester.binding.setSurfaceSize(_laptop);
            addTearDown(() => tester.binding.setSurfaceSize(null));
            await _prepare(tester);
            final audio = AudioState();
            await tester.pumpWidget(LanguageScope(
              notifier: LanguageState(),
              child: AudioStateScope(
                notifier: audio,
                child: const MaterialApp(
                    home: Scaffold(body: Center(child: SoundToggleWidget()))),
              ),
            ));
            expect(find.byIcon(Icons.volume_up), findsOneWidget);
            await tester.runAsync(() async {
              await tester.tap(_toggle);
              await Future<void>.delayed(const Duration(milliseconds: 50));
            });
            await tester.pump();
            expect(audio.isSoundOn, isFalse);
            expect(find.byIcon(Icons.volume_off), findsOneWidget);
            await _leave(tester);
          }));
}
