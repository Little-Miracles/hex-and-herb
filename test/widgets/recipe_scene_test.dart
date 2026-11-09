// Widget test for scene 6: the recipe is written into the book, the book
// shows it on the Tonight page, and a replay adds the two tasks only once.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/data/recipe_data.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/game/storeroom_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/widgets/book_overlay.dart';
import 'package:hex_and_herb/widgets/recipe_checkbox.dart';
import 'package:hex_and_herb/widgets/recipe_page.dart';

class _SilentBackend implements VoiceBackend {
  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {}
  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {}
  @override
  Future<void> stop() async {}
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
    await RecipeData.instance.load();
    await RecipeStore.instance.load();
    // The book loads these too; loaded here, it opens without real time.
    await ArtifactsState.instance.load();
    await StoreroomState.instance.load();
  });
  return (await tester
      .runAsync(() => SceneDef.load('assets/data/scenes/crossroads.json')))!;
}

Widget _app(Widget home) => LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(home: home),
      ),
    );

/// Pumps one frame; any error (overflow included) fails the test.
Future<void> _pump(WidgetTester tester, Duration d) async {
  await tester.pump(d);
  final e = tester.takeException();
  if (e != null) throw e;
}

/// A few frames, so the loaded data reaches the widgets.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await _pump(tester, const Duration(milliseconds: 50));
  }
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await _pump(tester, const Duration(seconds: 10));
}

int _count(String id) =>
    JournalState.instance.entries.where((e) => e.def.id == id).length;

/// Plays the whole story, bubbles on their own timers, until the Apprentice's
/// last line is over.
Future<void> _play(WidgetTester tester, Key key, SceneDef scene) async {
  await tester.pumpWidget(
      _app(CrossroadsScreen(key: key, playStory: true, scene: scene)));
  await _settle(tester);
  for (var i = 0; i < 1400; i++) {
    await _pump(tester, const Duration(milliseconds: 500));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('recipe page does not overflow at ${size.width.toInt()}',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await _loadData(tester);
      final recipe = RecipeData.instance.recipe('vodyanoy_elixir')!;
      final rect = Rect.fromLTWH(size.width * 0.05, size.height * 0.2,
          size.width * 0.9, size.height * 0.4);
      await tester.pumpWidget(_app(Scaffold(
        body: Stack(children: [
          RecipePage(
            recipe: recipe,
            store: RecipeStore.instance,
            rect: rect,
            onWritten: () {},
          ),
        ]),
      )));
      for (var i = 0; i < 400; i++) {
        await _pump(tester, const Duration(milliseconds: 100));
      }
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, const Duration(seconds: 5));
    });
  }

  testWidgets('scene 6 writes the recipe into the book, replay adds tasks once',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scene = await _loadData(tester);
    expect(RecipeStore.instance.isKnown('vodyanoy_elixir'), isFalse);

    await _play(tester, const ValueKey('first'), scene);
    expect(RecipeStore.instance.isKnown('vodyanoy_elixir'), isTrue);
    expect(_count('yaga_base'), 1);
    expect(_count('magician_essence'), 1);

    // Open the book on Tonight: title and nine empty boxes.
    final context = tester.element(find.byType(CrossroadsScreen));
    BookOverlay.open(context).ignore();
    for (var i = 0; i < 20; i++) {
      await _pump(tester, const Duration(milliseconds: 100));
    }
    expect(find.text("Vodyanoy's Morning Elixir"), findsOneWidget);
    final boxes = find.byType(RecipeCheckbox);
    expect(boxes, findsNWidgets(9));
    for (final box in tester.widgetList<RecipeCheckbox>(boxes)) {
      expect(box.ticked, isFalse);
    }
    BookOverlay.close(context);
    await _pump(tester, const Duration(seconds: 1));
    await _pump(tester, const Duration(seconds: 1));
    await _dispose(tester);

    // The scene is replayed: each task is still there only once.
    await _play(tester, const ValueKey('replay'), scene);
    expect(_count('yaga_base'), 1, reason: 'after the replay');
    expect(_count('magician_essence'), 1, reason: 'after the replay');
    await _dispose(tester);
  });
}
