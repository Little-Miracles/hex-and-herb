// Shared setup for the widget tests of the Wizard's road: the real config, a
// recording voice backend, a fake sound player, a seeded Random and a few
// helpers. Mirrors road_rig.dart.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/road_sfx.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/game/yaga_trip.dart';
import 'package:hex_and_herb/main.dart' show FadeRoute;
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/screens/wizard_road_screen.dart';
import 'package:hex_and_herb/widgets/gate_stage.dart';
import 'package:hex_and_herb/widgets/play/steady_tap.dart';
import 'package:hex_and_herb/game/tower_spell_choice.dart';
import 'package:hex_and_herb/widgets/story_bubble.dart';
import 'package:hex_and_herb/widgets/tower_cards.dart';

import 'memory_ledger.dart';

/// Route name of the laboratory (the same string as `Routes.wizardLab`).
const String kLabRoute = '/wizard-lab';

/// Records every voice clip instead of playing it.
class RecordingVoice implements VoiceBackend {
  /// Asset paths in the order they were started.
  final List<String> plays = [];

  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {
    plays.add(assetPath);
  }

  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {
    plays.add(startPath);
  }

  @override
  Future<void> stop() async {}
}

/// Remembers the routes that were pushed or replaced.
class RouteLog extends NavigatorObserver {
  final List<String?> names = [];

  /// The arguments of each route in [names].
  final List<Object?> args = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    names.add(route.settings.name);
    args.add(route.settings.arguments);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    names.add(newRoute?.settings.name);
    args.add(newRoute?.settings.arguments);
  }
}

/// One road screen under test.
class WizardRig {
  WizardRig(
      this.cfg, this.ledger, this.sounds, this.audio, this.voice, this.routes);
  final WizardRoadConfig cfg;
  final MemoryLedger ledger;

  /// Every sound path played by the screen, in order.
  final List<String> sounds;
  final AudioState audio;
  final RecordingVoice voice;
  final RouteLog routes;

  int soundCount(String name) =>
      sounds.where((p) => p == 'assets/audio/$name.mp3').length;
}

/// Loads the real config and the story data; call once per test.
Future<WizardRoadConfig> prepareWizard(WidgetTester tester,
    {RecordingVoice? voice}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  // Every test starts a new trip: Baba Yaga's hut has not been seen yet.
  YagaTrip.instance.reset();
  SharedPreferences.setMockInitialValues({});
  await tester.runAsync(() async {
    await DialogueService.instance.load();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    await JournalState.instance.load();
    // The laboratory saves its step in the shared progress; every test starts
    // with a laboratory that was never visited.
    await FinaleProgress.instance.reset();
  });
  // A test that failed before leaveWizard leaves the chain stuck in its dead
  // fake clock; without this the next test hangs for 10 minutes.
  VoiceService.instance.resetQueueForTesting();
  await _adoptVoiceQueue(tester);
  VoiceService.instance.backend = voice ?? RecordingVoice();
  final result = await tester
      .runAsync(() => WizardRoadConfig.load(reload: true, source: null));
  return result!.config!;
}

/// Wraps [home] with the language and sound scopes. The laboratory route is
/// built with the real screen and a seeded Random.
Widget wizardApp(
  Widget home,
  WizardRig rig, {
  int labSeed = 1,
  GlobalKey<NavigatorState>? navKey,
}) =>
    wizardScopes(
        rig,
        MaterialApp(
          navigatorKey: navKey,
          navigatorObservers: [rig.routes],
          home: home,
          onGenerateRoute: (s) {
            if (s.name == kLabRoute) {
              // The same fade the app uses (main.dart).
              return FadeRoute<dynamic>(
                settings: s,
                duration: Duration(milliseconds: rig.cfg.open.fadeMs),
                builder: (_) => WizardLabScreen(
                    lensClean: true, config: rig.cfg, random: Random(labSeed)),
              );
            }
            return MaterialPageRoute<dynamic>(
                settings: s, builder: (_) => const Scaffold());
          },
        ));

/// The language and sound scopes every screen of the road expects.
Widget wizardScopes(WizardRig rig, Widget app) => LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: rig.audio,
        // Tests read the pixels of the whole screen through this boundary.
        child: RepaintBoundary(key: kScreenBoundary, child: app),
      ),
    );

/// The boundary around everything a rig puts on screen.
const Key kScreenBoundary = Key('rig_screen_boundary');

/// Builds the rig (config, ledger, fake sounds) without pumping anything.
Future<WizardRig> makeWizardRig(WidgetTester tester, Size size,
    {int points = 10, bool soundOn = true}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  // A test that fails before leaveWizard would leave the voice chain in its
  // dead fake clock, and the next test would hang for 10 minutes waiting on
  // it. Flush and move the chain here as well (twice is harmless).
  addTearDown(() async {
    await tester.pump();
    await _settleVoiceQueue(tester);
  });
  final voice = RecordingVoice();
  final cfg = await prepareWizard(tester, voice: voice);
  final audio = AudioState();
  if (!soundOn) await tester.runAsync(() => audio.toggle());
  return WizardRig(
      cfg, MemoryLedger(points), <String>[], audio, voice, RouteLog());
}

/// A sound player that only records what it was asked to play.
RoadSfx wizardSfx(WizardRig rig) {
  final sfx = RoadSfx(
    audio: rig.audio,
    seconds: rig.cfg.sounds,
    play: (path, _) async => rig.sounds.add(path),
    stop: () async {},
    stopVoice: () {},
  );
  addTearDown(sfx.dispose);
  return sfx;
}

/// The road screen, wired to the rig.
Widget roadScreen(WizardRig rig,
        {int seed = 3,
        bool startAtStarSpace = false,
        bool startAtCastle = false}) =>
    WizardRoadScreen(
      args: WizardRoadArgs(
          startAtStarSpace: startAtStarSpace, startAtCastle: startAtCastle),
      config: rig.cfg,
      random: Random(seed),
      sfx: wizardSfx(rig),
      ledger: rig.ledger,
    );

/// Puts the road on screen at [size].
Future<WizardRig> pumpWizard(
  WidgetTester tester,
  Size size, {
  int seed = 3,
  int points = 10,
  bool startAtStarSpace = false,
  bool startAtCastle = false,
  bool soundOn = true,
}) async {
  final rig =
      await makeWizardRig(tester, size, points: points, soundOn: soundOn);
  await tester.pumpWidget(wizardApp(
      roadScreen(rig,
          seed: seed,
          startAtStarSpace: startAtStarSpace,
          startAtCastle: startAtCastle),
      rig));
  return rig;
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

/// Every bubble rectangle on screen.
final Finder bubbleRects = find.byWidgetPredicate((w) =>
    w.key is ValueKey<String> &&
    (w.key! as ValueKey<String>).value.startsWith('bubble_rect_'));

/// The bubbles the screen currently asks for.
List<BubbleEntry> bubbleEntries(WidgetTester tester) {
  final f = find.byType(BubbleStage);
  if (f.evaluate().isEmpty) return const [];
  return tester.widget<BubbleStage>(f).entries;
}

/// All text on screen, one line per `RichText`.
String allText(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((w) => w.text.toPlainText())
    .join('\n');

/// Taps the first bubble (if any) and lets time pass, until [done] is true.
Future<void> tapThroughUntil(WidgetTester tester, bool Function() done,
    {int maxSteps = 200}) async {
  for (var i = 0; i < maxSteps && !done(); i++) {
    await tester.pump(const Duration(milliseconds: 250));
    if (done()) return;
    if (bubbleRects.evaluate().isNotEmpty) {
      await tester.tap(bubbleRects.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 16));
    }
  }
  expect(done(), isTrue, reason: 'condition not reached in time');
}

/// The three gate windows.
Finder gateWindows() =>
    find.byWidgetPredicate((w) => w.key is Key && _isGateKey(w.key!));

bool _isGateKey(Key k) {
  for (var i = 0; i < 3; i++) {
    if (k == GateStage.gateKey(i)) return true;
  }
  return false;
}

/// The blinking castle door (only there after the right words).
Finder castleDoor() => find.byKey(const ValueKey('castle_door'));

/// From the opened castle to the laboratory: the Wizard asks, the player
/// picks the right card, taps the blinking door.
Future<void> castleToLab(WidgetTester tester) async {
  final right = find.byKey(TowerCards.keyOf(TowerCard.right));
  await tapThroughUntil(tester, () => right.evaluate().isNotEmpty);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(right, warnIfMissed: false);
  // The Wizard says "Come up" first; the door shows after that bubble.
  await tapThroughUntil(tester, () => castleDoor().evaluate().isNotEmpty);
  await tester.tap(castleDoor());
  await pumpUntil(
      tester, () => find.byType(WizardLabScreen).evaluate().isNotEmpty, 8000,
      step: 100);
}

/// Ends the test cleanly: the screen leaves the tree and timers run out.
Future<void> leaveWizard(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
  await _settleVoiceQueue(tester);
}

// `VoiceService.instance` chains every voice on one private future. A future
// completed inside one test's fake clock would schedule the next test's voices
// in a zone that never runs again (same fix as in the Wizard road tests of
// the Yaga road): the chain is moved onto the real zone at the end of a test
// and back into the fake one at the start of the next.
Future<void> _settleVoiceQueue(WidgetTester tester) async {
  final voices = VoiceService.instance;
  final keep = voices.backend;
  voices.backend = RecordingVoice();
  await tester.runAsync(() async {
    await voices
        .speak('wizard', AudioState())
        .timeout(const Duration(seconds: 2), onTimeout: () {});
    voices.stop('wizard');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  voices.backend = keep;
}

Future<void> _adoptVoiceQueue(WidgetTester tester) async {
  final voices = VoiceService.instance;
  final keep = voices.backend;
  voices.backend = RecordingVoice();
  final done = voices.speak('wizard', AudioState());
  await tester
      .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pump();
  await done;
  voices.stop('wizard');
  await tester.pump();
  voices.backend = keep;
}

/// The laboratory table since 23 Nov: after his talk the Wizard sends the
/// player to the book on his desk; its page has "Find them", which starts the
/// search. Taps the bubbles away until the book glows, then reads it.
///
/// On a 390 px phone the row of the book page overflows with the square test
/// font only ("Flaxseed oil" = 180 px); that one overflow is taken here.
Future<void> readLabBook(WidgetTester tester) async {
  final book = find.byKey(const Key('lab_table_book'));
  await tapThroughUntil(tester, () => book.evaluate().isNotEmpty);
  await tester.pump(const Duration(milliseconds: 100));
  tester.widget<SteadyTap>(book).onTap();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byKey(const Key('lab_book_find')));
  await tester.pump(const Duration(milliseconds: 300));
  final e = tester.takeException();
  expect(e == null || '$e'.contains('overflowed'), isTrue, reason: '$e');
}

/// The Wizard's wave (24 Nov) is a FrameAnimationWidget: it precaches its 25
/// pictures before it plays, and the pictures only load on the real clock.
/// Waits for the wave to show, lets the pictures load, then lets it play out.
Future<void> letWaveFramesLoad(WidgetTester tester) async {
  final wave = find.byKey(const Key('lab_wizard_wave'));
  await pumpUntil(tester, () => wave.evaluate().isNotEmpty, 3000, step: 50);
  if (wave.evaluate().isEmpty) return;
  await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1500)));
  await pumpUntil(tester, () => wave.evaluate().isEmpty, 8000, step: 50);
}
