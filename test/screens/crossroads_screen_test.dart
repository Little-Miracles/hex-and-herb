// Spec game-start, task 7.7: the crossroads screen.
//
// The two signs opening the Wizard and Baba Yaga routes (one clip, one route)
// are covered in depth by test/widgets/path_choice_test.dart; the sign labels
// by test/widgets/signpost_label_test.dart. Here: the three affordances are
// on screen and the glowing pumpkin (the wrong path) leads back to the title.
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
import 'package:hex_and_herb/main.dart' show Routes;
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/widgets/crossroads_props.dart';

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
}

Future<SceneDef> _load(WidgetTester tester) async {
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

Future<_Routes> _pump(WidgetTester tester, SceneDef scene) async {
  final routes = _Routes();
  await tester.pumpWidget(LanguageScope(
    notifier: LanguageState(),
    child: AudioStateScope(
      notifier: AudioState(),
      child: MaterialApp(
        navigatorObservers: [routes],
        home: CrossroadsScreen(startUnlocked: true, scene: scene),
        onGenerateRoute: (s) => MaterialPageRoute<void>(
            settings: s, builder: (_) => const Scaffold()),
      ),
    ),
  ));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return routes;
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the Wizard sign, the Baba Yaga sign and the pumpkin',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scene = await _load(tester);
    await _pump(tester, scene);

    final signs = tester.widgetList<Signpost>(find.byType(Signpost)).toList();
    expect(signs.where((s) => s.pointsLeft), hasLength(1));
    expect(signs.where((s) => !s.pointsLeft), hasLength(1));
    expect(find.text('To the Wizard'), findsOneWidget);
    expect(find.text('To Baba Yaga'), findsOneWidget);
    expect(find.byType(GlowingPumpkin), findsOneWidget);
    await _leave(tester);
  });

  testWidgets('tapping the far pumpkin (the wrong path) returns to the title',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scene = await _load(tester);
    final routes = await _pump(tester, scene);

    // (SmallPumpkin, on the stump, is a different widget without a tap.)
    final pumpkin = find.byType(GlowingPumpkin);
    expect(pumpkin, findsOneWidget);
    await tester.tap(pumpkin);
    await tester.pump();
    expect(routes.names.last, Routes.title);
    await _leave(tester);
  });
}
