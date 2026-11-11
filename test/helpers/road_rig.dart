// Shared setup for the widget tests of the Yaga road: the real config, a
// silent voice backend, a fake sound player and helpers that pull a rope.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/road_sfx.dart';
import 'package:hex_and_herb/game/rope_hint.dart';
import 'package:hex_and_herb/game/rope_round.dart';
import 'package:hex_and_herb/game/spell_choice.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/yaga_road_screen.dart';
import 'package:hex_and_herb/widgets/rope_stage.dart';
import 'package:hex_and_herb/widgets/spell_cards.dart';

import 'memory_ledger.dart';

class SilentVoice implements VoiceBackend {
  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {}
  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {}
  @override
  Future<void> stop() async {}
}

/// One road screen under test.
class RoadRig {
  RoadRig(this.cfg, this.ledger, this.sounds, this.audio);
  final YagaRoadConfig cfg;
  final MemoryLedger ledger;

  /// Every sound path played, in order.
  final List<String> sounds;
  final AudioState audio;
}

/// Loads the real config and the story data; call once per test.
Future<YagaRoadConfig> prepareRoad(WidgetTester tester) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  VoiceService.instance.backend = SilentVoice();
  await tester.runAsync(() async {
    await DialogueService.instance.load();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    await JournalState.instance.load();
  });
  return (await tester.runAsync(
      () => YagaRoadConfig.load(reload: true)))!;
}

/// Puts the road on screen at [size]. [probe] replaces the frame check.
Future<RoadRig> pumpRoad(
  WidgetTester tester,
  Size size, {
  int seed = 3,
  int points = 10,
  bool startAtRopes = true,
  int wrongInRow = 0,
  Future<bool> Function(String path)? probe,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  RopeStage.resetGestureForTesting();
  RopeHintTracker.instance.reset();
  for (var i = 0; i < wrongInRow; i++) {
    RopeHintTracker.instance.recordWrong();
  }
  final cfg = await prepareRoad(tester);
  final audio = AudioState();
  final sounds = <String>[];
  final ledger = MemoryLedger(points);
  final sfx = RoadSfx(
    audio: audio,
    seconds: cfg.sounds,
    play: (path, _) async => sounds.add(path),
    stop: () async {},
    stopVoice: () {},
  );
  addTearDown(sfx.dispose);
  await tester.pumpWidget(LanguageScope(
    notifier: LanguageState(),
    child: AudioStateScope(
      notifier: audio,
      child: MaterialApp(
        home: YagaRoadScreen(
          args: YagaRoadArgs(startAtRopes: startAtRopes),
          config: cfg,
          random: Random(seed),
          sfx: sfx,
          ledger: ledger,
          frameProbe: probe ?? (_) async => true,
        ),
      ),
    ),
  ));
  return RoadRig(cfg, ledger, sounds, audio);
}

Future<void> pumpFor(WidgetTester tester, int ms, {int step = 100}) async {
  for (var t = 0; t < ms; t += step) {
    await tester.pump(Duration(milliseconds: step));
  }
}

Future<void> pumpUntil(WidgetTester tester, bool Function() done, int maxMs,
    {int step = 100}) async {
  for (var t = 0; t < maxMs && !done(); t += step) {
    await tester.pump(Duration(milliseconds: step));
  }
}

/// Pulls the right creature all the way down (opens the glade).
Future<void> pullRightCreature(WidgetTester tester, RoadRig rig) async {
  final round = tester.widget<RopeStage>(find.byType(RopeStage)).round;
  final c = round.rightCreature!;
  final size = tester.getSize(find.byKey(const Key('road_ropes')));
  final centre = tester.getCenter(find.byKey(ValueKey<Creature>(c)));
  // Whole numbers keep `start + dy - start` exact.
  final start = Offset(centre.dx.roundToDouble(), centre.dy.roundToDouble());
  final g = await tester.startGesture(start);
  await g.moveBy(Offset(0, rig.cfg.ropes.pullDistance * size.height + 2));
  await g.up();
  await tester.pump();
}

Finder cardFinder(SpellCardId id) => find.byKey(SpellCards.keyOf(id));

/// Ends the test cleanly: the screen leaves the tree and timers run out.
Future<void> leaveRoad(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}
