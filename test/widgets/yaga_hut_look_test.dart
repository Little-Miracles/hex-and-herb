// The kitchen fills the screen height; on a narrow screen the player looks
// around by dragging, on a wide screen there is nothing to drag.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/yaga_hut_screen.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/road_rig.dart';
import 'package:hex_and_herb/game/hut_steps.dart';

YagaRoadConfig _config() => YagaRoadConfig.fromJson(Map<String, dynamic>.from(
    jsonDecode(File('assets/data/scenes/yaga_road.json').readAsStringSync())
        as Map));

Future<YagaRoadConfig> _pumpHut(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final cfg = _config();
  final kc = kitchenConfig();
  await prepareRoad(tester);
  await tester.runAsync(() async {
    await StoryData.instance.load();
    await VoiceService.instance.load();
  });
  await tester.pumpWidget(LanguageScope(
    notifier: LanguageState(),
    child: AudioStateScope(
      notifier: AudioState(),
      child: MaterialApp(
        // A later visit: the first visit has its own entrance and view.
        home: YagaHutScreen(
          config: cfg,
          kitchen: kc,
          steps: HutSteps(kc.hunt, MemoryKitchenLedger())..markIntroSeen(),
        ),
      ),
    ),
  ));
  await tester.pump();
  return cfg;
}

double _viewX(WidgetTester tester) => tester
    .widget<Image>(find.byKey(const Key('hut_picture')))
    .alignment
    .resolve(TextDirection.ltr)
    .x;

double _hintOpacity(WidgetTester tester) =>
    tester.widget<AnimatedOpacity>(find.byKey(const Key('hut_drag_hint'))).opacity;

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

void main() {
  testWidgets('390x844: starts at the left, glides to the centre, then a hint',
      (tester) async {
    final cfg = await _pumpHut(tester, const Size(390, 844));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_viewX(tester), closeTo(-1, 0.05));
    expect(_hintOpacity(tester), 0);

    await tester.pump(Duration(milliseconds: cfg.hut.glideMs ~/ 2));
    final mid = _viewX(tester);
    expect(mid, greaterThan(-1));
    expect(mid, lessThan(0));

    await tester.pump(Duration(milliseconds: cfg.hut.glideMs ~/ 2 + 200));
    expect(_viewX(tester), closeTo(0, 0.01));
    await tester.pump(const Duration(milliseconds: 600));
    expect(_hintOpacity(tester), 1);
    expect(find.text('\u2039 drag to look around \u203a'), findsOneWidget);

    await tester.pump(Duration(milliseconds: cfg.hut.hintMs + 100));
    await tester.pump(const Duration(milliseconds: 600));
    expect(_hintOpacity(tester), 0);
    await _leave(tester);
  });

  testWidgets('390x844: a drag moves the picture and stops at both edges',
      (tester) async {
    final cfg = await _pumpHut(tester, const Size(390, 844));
    await tester.pump(Duration(milliseconds: cfg.hut.glideMs + 200));
    final centre = _viewX(tester);

    // Drag right: the picture follows the finger, the view moves left.
    await tester.dragFrom(const Offset(200, 400), const Offset(60, 0));
    await tester.pump();
    expect(_viewX(tester), lessThan(centre));

    await tester.dragFrom(const Offset(20, 400), const Offset(360, 0));
    await tester.dragFrom(const Offset(20, 400), const Offset(360, 0));
    await tester.pump();
    expect(_viewX(tester), -1.0);

    // Drag left until the right edge; it stops there.
    for (var i = 0; i < 6; i++) {
      await tester.dragFrom(const Offset(380, 400), const Offset(-360, 0));
    }
    await tester.pump();
    expect(_viewX(tester), 1.0);
    await _leave(tester);
  });

  testWidgets('a drag during the glide takes over and hides the hint',
      (tester) async {
    await _pumpHut(tester, const Size(390, 844));
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.dragFrom(const Offset(300, 400), const Offset(-40, 0));
    await tester.pump();
    final x = _viewX(tester);
    await tester.pump(const Duration(seconds: 6));
    expect(_viewX(tester), closeTo(x, 0.001));
    expect(_hintOpacity(tester), 0);
    await _leave(tester);
  });

  testWidgets('1600x750: the whole picture fits, no drag, no hint',
      (tester) async {
    await _pumpHut(tester, const Size(1600, 750));
    await tester.pump(const Duration(milliseconds: 200));
    final before = _viewX(tester);
    expect(before, 0);
    await tester.dragFrom(const Offset(800, 400), const Offset(-300, 0));
    await tester.pump();
    expect(_viewX(tester), before);
    await tester.pump(const Duration(seconds: 9));
    expect(_viewX(tester), before);
    expect(_hintOpacity(tester), 0);
    await _leave(tester);
  });
}
