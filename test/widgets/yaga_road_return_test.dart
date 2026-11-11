// Widget tests for the return to the crossroads from the Yaga road: the helper
// bubbles, the Baba Yaga sign that glows only afterwards, and the shortcut to
// the ropes.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/main.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/screens/yaga_road_screen.dart';
import 'package:hex_and_herb/widgets/crossroads_props.dart';
import 'package:hex_and_herb/widgets/guest_effects.dart';
import 'package:hex_and_herb/widgets/story_bubble.dart';

class _SilentBackend implements VoiceBackend {
  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {}
  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {}
  @override
  Future<void> stop() async {}
}

/// Records every Yaga / Wizard route pushed, with its arguments.
class _Recorder extends NavigatorObserver {
  final List<String> pushed = [];
  final List<Object?> args = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final name = route.settings.name;
    if (name == Routes.yaga || name == Routes.wizard) {
      pushed.add(name!);
      args.add(route.settings.arguments);
    }
  }
}

const _lines = [
  'Ha! The forest spun you round. Try again!',
  'Wrong rope, little one! The spiders are laughing.',
  'Back already? The hut won\'t come to you by itself!',
];

Map<String, dynamic> _configJson() => jsonDecode(
        File('assets/data/scenes/yaga_road.json').readAsStringSync())
    as Map<String, dynamic>;

/// Loads the data and sets the road config; [noLines] empties the helper lines.
Future<SceneDef> _setUp(WidgetTester tester, {bool noLines = false}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  VoiceService.instance.backend = _SilentBackend();
  final before = YagaRoadConfig.lastGood;
  addTearDown(() => YagaRoadConfig.lastGood = before);
  final json = _configJson();
  if (noLines) (json['wrong'] as Map<String, dynamic>)['lines'] = <String>[];
  YagaRoadConfig.lastGood = YagaRoadConfig.fromJson(json);
  await tester.runAsync(() async {
    await DialogueService.instance.load();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    await JournalState.instance.load();
  });
  return (await tester.runAsync(
      () => SceneDef.load('assets/data/scenes/crossroads.json')))!;
}

final _navKey = GlobalKey<NavigatorState>();

Widget _app(Widget home, _Recorder recorder) => LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(
          navigatorKey: _navKey,
          home: home,
          navigatorObservers: [recorder],
          onGenerateRoute: (s) => MaterialPageRoute<Object?>(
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

Finder _sign(bool wizard) => find.byWidgetPredicate(
    (w) => w is Signpost && w.pointsLeft == wizard,
    skipOffstage: false);

Future<void> _tapSign(WidgetTester tester, bool wizard) async {
  await tester.tapAt(tester.getCenter(_sign(wizard).first));
  await tester.pump();
}

/// Opens the Yaga route from the crossroads (no clip frames can be shown), then
/// leaves it with [exit], as the road screen would.
Future<_Recorder> _goAndReturn(
    WidgetTester tester, SceneDef scene, RoadExit exit) async {
  final recorder = _Recorder();
  await tester.pumpWidget(_app(
      CrossroadsScreen(
          startUnlocked: true,
          scene: scene,
          frameProbe: (_) async => false),
      recorder));
  await _pumpFor(tester, 500);
  await _tapSign(tester, false);
  await _pumpFor(tester, 3000);
  expect(recorder.pushed, [Routes.yaga]);
  expect(recorder.args.single, isNull, reason: 'the first visit walks the road');
  _navKey.currentState!.pop(exit);
  await _pumpFor(tester, 1000);
  return recorder;
}

List<BubbleEntry> _bubbles(WidgetTester tester) {
  final f = find.byType(BubbleStage);
  if (f.evaluate().isEmpty) return const [];
  return tester.widget<BubbleStage>(f).entries;
}

/// Opacity of the glow under one sign (0 when it is not lit).
double _glow(WidgetTester tester, bool wizard) {
  // The glows share a painter type; the Wizard's lies to the left.
  final paints = find
      .byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is PathGlowPainter,
          skipOffstage: false)
      .evaluate()
      .map((e) => e.widget)
      .toList();
  expect(paints, hasLength(2));
  final byX = find
      .byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is PathGlowPainter,
          skipOffstage: false)
      .evaluate()
      .toList()
    ..sort((a, b) => tester
        .getCenter(find.byElementPredicate((x) => x == a))
        .dx
        .compareTo(tester.getCenter(find.byElementPredicate((x) => x == b)).dx));
  final element = wizard ? byX.first : byX.last;
  final opacity = find.ancestor(
      of: find.byElementPredicate((x) => x == element),
      matching: find.byType(Opacity));
  return tester.widget<Opacity>(opacity.first).opacity;
}

/// Taps the open bubble until it is gone (first tap shows the whole text).
Future<void> _closeBubbles(WidgetTester tester) async {
  for (var i = 0; i < 12 && _bubbles(tester).isNotEmpty; i++) {
    final rect = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('bubble_rect_'),
        skipOffstage: false);
    if (rect.evaluate().isNotEmpty) {
      await tester.tap(rect.first, warnIfMissed: false);
    }
    await _pumpFor(tester, 600);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'after a wrong pull one helper says one allowed line, then the Baba Yaga '
      'sign glows and opens the ropes', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scene = await _setUp(tester);
    final recorder = await _goAndReturn(tester, scene, RoadExit.wrongBack);

    final bubbles = _bubbles(tester);
    expect(bubbles, hasLength(1));
    expect(['dragon_road', 'keeper_road'], contains(bubbles.single.speaker));
    expect(_lines, contains(bubbles.single.text));
    expect(YagaRoadConfig.lastGood!.wrong.lines, _lines);

    // While the helper talks the sign is dark and a tap does nothing.
    expect(_glow(tester, false), 0.0);
    await _tapSign(tester, false);
    await _pumpFor(tester, 300);
    expect(recorder.pushed, [Routes.yaga], reason: 'no second route yet');
    expect(_glow(tester, false), 0.0);

    // Once the bubble is over, the sign glows; the Wizard sign stays dark.
    await _closeBubbles(tester);
    expect(_bubbles(tester), isEmpty);
    await _pumpFor(tester, 1000);
    expect(_glow(tester, false), greaterThan(0.0));
    expect(_glow(tester, true), 0.0);

    // A tap opens the Yaga road at the ropes.
    await _tapSign(tester, false);
    await _pumpFor(tester, 1000);
    expect(recorder.pushed, [Routes.yaga, Routes.yaga]);
    final args = recorder.args.last;
    expect(args, isA<YagaRoadArgs>());
    expect((args! as YagaRoadArgs).startAtRopes, isTrue);
    await _dispose(tester);
  });

  testWidgets('with no helper lines the sign glows at once and opens the ropes',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scene = await _setUp(tester, noLines: true);
    final recorder = await _goAndReturn(tester, scene, RoadExit.wrongBack);

    expect(_bubbles(tester), isEmpty);
    expect(_glow(tester, false), greaterThan(0.0));
    expect(_glow(tester, true), 0.0);

    await _tapSign(tester, false);
    await _pumpFor(tester, 1000);
    expect(recorder.pushed, [Routes.yaga, Routes.yaga]);
    expect((recorder.args.last! as YagaRoadArgs).startAtRopes, isTrue);
    await _dispose(tester);
  });

  testWidgets(
      'after the Wizard\'s anger the Dragon then the Forest Keeper speak and '
      'only the Baba Yaga sign works', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final scene = await _setUp(tester);
    final recorder = await _goAndReturn(tester, scene, RoadExit.wizardAnger);
    final texts = YagaRoadConfig.lastGood!.texts;

    var bubbles = _bubbles(tester);
    expect(bubbles, hasLength(1));
    expect(bubbles.single.speaker, 'dragon_road');
    expect(bubbles.single.text, texts['dragon_anger']);
    expect(_glow(tester, false), 0.0);

    // Skip the Dragon; the Keeper follows.
    await tester.tap(
        find.byKey(ValueKey<String>('bubble_rect_${bubbles.single.id}')),
        warnIfMissed: false);
    await _pumpFor(tester, 400);
    await tester.tap(
        find.byKey(ValueKey<String>('bubble_rect_${bubbles.single.id}')),
        warnIfMissed: false);
    await _pumpFor(tester, 1000);
    bubbles = _bubbles(tester);
    expect(bubbles.map((b) => b.speaker), contains('keeper_road'));
    expect(bubbles.last.text, texts['keeper_anger']);
    expect(_glow(tester, false), 0.0);

    await _closeBubbles(tester);
    await _pumpFor(tester, 1000);
    expect(_glow(tester, false), greaterThan(0.0));
    expect(_glow(tester, true), 0.0);

    // The Wizard sign does nothing.
    await _tapSign(tester, true);
    await _pumpFor(tester, 3000);
    expect(recorder.pushed, [Routes.yaga]);
    expect(_glow(tester, true), 0.0);

    await _tapSign(tester, false);
    await _pumpFor(tester, 1000);
    expect(recorder.pushed, [Routes.yaga, Routes.yaga]);
    expect((recorder.args.last! as YagaRoadArgs).startAtRopes, isTrue);
    await _dispose(tester);
  });
}
