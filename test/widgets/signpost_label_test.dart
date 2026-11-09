// Widget test: the crossroads signposts show the English label before the
// texts are loaded, the loaded text afterwards, and never a text key.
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
import 'package:hex_and_herb/screens/crossroads_screen.dart';

class _SilentBackend implements VoiceBackend {
  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {}
  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {}
  @override
  Future<void> stop() async {}
}

Widget _app(Widget home) => LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(home: home),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// No text on screen may look like a dialogue key.
void _expectNoKeys() {
  for (final t in find.byType(Text).evaluate().map((e) => e.widget as Text)) {
    final shown = t.data ?? t.textSpan?.toPlainText() ?? '';
    expect(shown.contains('crossroads.'), isFalse, reason: 'shown: $shown');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('signposts show English first, then the loaded text, never a key',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    VoiceService.instance.backend = _SilentBackend();
    await tester.runAsync(() async {
      await StoryData.instance.load();
      await VoiceService.instance.load();
      await JournalState.instance.load();
    });
    final scene = (await tester.runAsync(
        () => SceneDef.load('assets/data/scenes/crossroads.json')))!;

    // The texts are not loaded yet.
    DialogueService.instance.resetForTesting();
    addTearDown(DialogueService.instance.resetForTesting);

    await tester.pumpWidget(
        _app(CrossroadsScreen(scene: scene, startUnlocked: true)));
    await _settle(tester);

    expect(find.text('To the Wizard'), findsOneWidget);
    expect(find.text('To Baba Yaga'), findsOneWidget);
    _expectNoKeys();

    // The texts arrive: the same labels rebuild with the loaded text.
    DialogueService.instance.setCacheForTesting({
      'crossroads.wizard_sign': 'Loaded wizard sign',
      'crossroads.yaga_sign': 'Loaded yaga sign',
    });
    await _settle(tester);

    expect(find.text('Loaded wizard sign'), findsOneWidget);
    expect(find.text('Loaded yaga sign'), findsOneWidget);
    expect(find.text('To the Wizard'), findsNothing);
    expect(find.text('To Baba Yaga'), findsNothing);
    _expectNoKeys();

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });
}
