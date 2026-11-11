// Widget tests for the walk and the dark stage of the Yaga road: three steps,
// three footprints, thinning fog that never takes taps, the top bar above the
// fog, nothing at the bottom, the walk with the sound off, and the candle.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/road_plans.dart';
import 'package:hex_and_herb/game/road_sfx.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/yaga_road_screen.dart';
import 'package:hex_and_herb/widgets/book_button.dart';
import 'package:hex_and_herb/widgets/glow_prints.dart';
import 'package:hex_and_herb/widgets/globe_button.dart';
import 'package:hex_and_herb/widgets/road_fog.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';

class _SilentBackend implements VoiceBackend {
  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {}
  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {}
  @override
  Future<void> stop() async {}
}

class _Rig {
  _Rig(this.config, this.audio, this.played);
  final YagaRoadConfig config;
  final AudioState audio;
  final List<String> played;
}

Future<_Rig> _setUp(WidgetTester tester, {bool soundOn = true}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  VoiceService.instance.backend = _SilentBackend();
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final audio = AudioState();
  late YagaRoadConfig cfg;
  await tester.runAsync(() async {
    await StoryData.instance.load();
    await VoiceService.instance.load();
    cfg = await YagaRoadConfig.load(
        reload: true,
        source: File(YagaRoadConfig.assetPath).readAsStringSync());
    if (!soundOn) await audio.toggle();
  });
  return _Rig(cfg, audio, <String>[]);
}

Widget _app(_Rig rig) {
  final sfx = RoadSfx(
    audio: rig.audio,
    seconds: rig.config.sounds,
    play: (path, audio) async => rig.played.add(path),
    stop: () async {},
    stopVoice: () {},
  );
  return LanguageScope(
    notifier: LanguageState(),
    child: AudioStateScope(
      notifier: rig.audio,
      child: MaterialApp(
        home: YagaRoadScreen(
          config: rig.config,
          sfx: sfx,
          frameProbe: (_) async => true,
        ),
      ),
    ),
  );
}

/// Pumps [ms] of fake time in small slices so timers and animations run.
Future<void> _run(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 20) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

int _printCount(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(find.byKey(const Key('road_footprints')));
  return (paint.painter! as GlowPrintsPainter).prints.length;
}

double _fogOpacity(WidgetTester tester) =>
    tester.widget<RoadFog>(find.byKey(const Key('road_fog'))).opacity;

double _darkOpacity(WidgetTester tester) {
  final box = find.descendant(
      of: find.byKey(const Key('road_dark')),
      matching: find.byType(AnimatedOpacity));
  return tester.renderObject<RenderAnimatedOpacity>(box).opacity.value;
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
}

void main() {
  testWidgets('three steps leave three footprints and thinner fog',
      (tester) async {
    final rig = await _setUp(tester);
    final steps = rig.config.road.steps;
    final fog = rig.config.road.fog;
    expect(steps.count, 3);
    expect(rig.config.road.footprints.length, greaterThanOrEqualTo(3));

    await tester.pumpWidget(_app(rig));
    await _run(tester, 100);
    expect(_printCount(tester), 0);
    final startOpacity = _fogOpacity(tester);
    expect(startOpacity, closeTo(fog.startOpacity, 1e-9));

    // One print per step, in the order of the steps.
    var shown = 0;
    var elapsed = 100;
    for (var k = 0; k < steps.count; k++) {
      await _run(tester, steps.timesMs[k] - elapsed + 40);
      elapsed = steps.timesMs[k] + 40;
      shown++;
      expect(_printCount(tester), shown, reason: 'after step ${k + 1}');
    }

    // Step 3 has landed; the camera move is still running, so fog is there.
    await _run(tester, steps.cameraMs - 100);
    expect(find.byKey(const Key('road_fog')), findsOneWidget);
    final end = _fogOpacity(tester);
    expect(end, lessThan(startOpacity));
    expect(end,
        closeTo(foggedOpacity(fog.startOpacity, fog.reducePerStep, 3), 0.02));
    expect(_printCount(tester), 3);
    expect(rig.played, contains('assets/audio/footsteps.mp3'));

    await _leave(tester);
  });

  testWidgets('fog takes no taps and the top bar sits above it',
      (tester) async {
    final rig = await _setUp(tester);
    await tester.pumpWidget(_app(rig));
    await _run(tester, 400);

    final fog = find.byKey(const Key('road_fog'));
    expect(fog, findsOneWidget);
    expect(
        find.descendant(of: fog, matching: find.byType(IgnorePointer)),
        findsWidgets);

    // The screen's own stack: fog index < top bar index.
    final stack = tester.widget<Stack>(find
        .ancestor(of: find.byType(TopBar), matching: find.byType(Stack))
        .first);
    final topIdx = stack.children.indexWhere((w) => w is TopBar);
    final fogIdx = stack.children.indexWhere((w) =>
        find.descendant(of: find.byWidget(w), matching: fog).evaluate().isNotEmpty);
    expect(topIdx, greaterThan(-1));
    expect(fogIdx, greaterThan(-1));
    expect(topIdx, greaterThan(fogIdx));
    expect(topIdx, stack.children.length - 1);

    await _leave(tester);
  });

  testWidgets('no controls at the bottom of the screen', (tester) async {
    final rig = await _setUp(tester);
    await tester.pumpWidget(_app(rig));
    await _run(tester, 400);

    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    // The bar's Align fills the screen, so measure its controls instead.
    expect(tester.getRect(find.byType(CornerControls)).bottom,
        lessThan(size.height * 0.2));
    expect(tester.getRect(find.byType(BookButton)).center.dy,
        lessThan(size.height * 0.2));

    final lower = find.byWidgetPredicate((w) =>
        w is ElevatedButton ||
        w is TextButton ||
        w is OutlinedButton ||
        w is IconButton ||
        w is FloatingActionButton ||
        w is BottomNavigationBar);
    for (final e in lower.evaluate()) {
      final r = tester.getRect(find.byElementPredicate((x) => x == e));
      expect(r.center.dy, lessThan(size.height * 0.5));
    }

    await _leave(tester);
  });

  testWidgets('with the sound off the steps and footprints still show',
      (tester) async {
    final rig = await _setUp(tester, soundOn: false);
    expect(rig.audio.isSoundOn, isFalse);
    final steps = rig.config.road.steps;

    await tester.pumpWidget(_app(rig));
    await _run(tester, steps.timesMs.last + steps.cameraMs - 300);

    expect(_printCount(tester), 3);
    expect(find.byKey(const Key('road_fog')), findsOneWidget);
    expect(_fogOpacity(tester),
        lessThan(rig.config.road.fog.startOpacity));
    expect(rig.played, isEmpty);

    await _leave(tester);
  });

  testWidgets('dark stage: candle_out plays and the screen goes fully black',
      (tester) async {
    final rig = await _setUp(tester);
    final steps = rig.config.road.steps;
    await tester.pumpWidget(_app(rig));

    await _run(tester, 200);
    expect(_darkOpacity(tester), 0);
    expect(rig.played, isNot(contains('assets/audio/candle_out.mp3')));

    // The walk ends, the dark stage begins.
    await _run(tester, steps.timesMs.last + steps.cameraMs + 100);
    expect(rig.played, contains('assets/audio/candle_out.mp3'));

    await _run(tester,
        (rig.config.dark.candleOutSec * 1000).round() + 100);
    expect(_darkOpacity(tester), 1.0);

    await _leave(tester);
  });
}
