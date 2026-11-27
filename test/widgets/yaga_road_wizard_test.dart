// Task 7.2: the Wizard's road. The real crossroads opens the real road screen
// (the bat's rope: the bat always leads onto the Wizard's road); the three buttons,
// their sizes, the Wizard's voice and the thunder are checked from there.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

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
import 'package:hex_and_herb/game/road_plans.dart';
import 'package:hex_and_herb/game/road_sfx.dart';
import 'package:hex_and_herb/game/rope_round.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/main.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/screens/yaga_road_screen.dart';
import 'package:hex_and_herb/widgets/bevel_button.dart';
import 'package:hex_and_herb/widgets/crossroads_props.dart';
import 'package:hex_and_herb/widgets/wizard_view.dart';

const String _goOn = 'Go on to the Wizard';
const String _crossroads = 'Back to the crossroads';
const String _backYaga = 'Back to Baba Yaga';
const String _voicePath = 'assets/audio/voice_wizard.mp3';
const String _thunderPath = 'assets/audio/thunder.mp3';

/// Points the road takes from; never below 0.
class _Ledger implements PointsLedger {
  _Ledger(this._score);
  int _score;

  @override
  int get score => _score;

  @override
  int award(int amount, {String reason = ''}) {
    if (amount <= 0) return 0;
    _score += amount;
    return amount;
  }

  @override
  int deduct(int amount, {String reason = ''}) {
    final t = amount.clamp(0, _score);
    _score -= t;
    return t;
  }
}

/// Records every voice clip instead of playing it.
class _VoiceLog implements VoiceBackend {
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

/// Everything one test needs.
class _Rig {
  _Rig(this.scene, this.config, this.audio, this.ledger, this.voice, this.sfx,
      this.sfxPlays);
  final SceneDef scene;
  final YagaRoadConfig config;
  final AudioState audio;
  final _Ledger ledger;
  final _VoiceLog voice;
  final RoadSfx sfx;
  final List<String> sfxPlays;
}

/// A seed and the rope that carries the bat: the bat always leads onto the
/// Wizard's road (no roulette). It repeats the screen's only draw, the rope
/// shuffle.
({int seed, int rope}) _wizardSeed() {
  const s = 0;
  final assign = shuffleCreaturesOnRopes(Random(s));
  return (seed: s, rope: assign.indexOf(Creature.bat));
}

Future<_Rig> _rig(WidgetTester tester,
    {bool soundOn = true, int points = 5}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  final voice = _VoiceLog();
  final audio = AudioState();
  late SceneDef scene;
  late YagaRoadConfig config;
  await tester.runAsync(() async {
    await DialogueService.instance.load();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    await JournalState.instance.load();
    config = await YagaRoadConfig.load();
    scene = await SceneDef.load('assets/data/scenes/crossroads.json');
    if (!soundOn) await audio.toggle();
  });
  await _adoptVoiceQueue(tester);
  VoiceService.instance.backend = voice;
  final plays = <String>[];
  final sfx = RoadSfx(
    audio: audio,
    seconds: config.sounds,
    play: (path, _) async => plays.add(path),
    stop: () async {},
    stopVoice: () {},
  );
  addTearDown(sfx.dispose);
  return _Rig(scene, config, audio, _Ledger(points), voice, sfx, plays);
}

Widget _app(_Rig rig, int seed) => LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: rig.audio,
        child: MaterialApp(
          home: CrossroadsScreen(
            startUnlocked: true,
            scene: rig.scene,
            frameProbe: (_) async => false, // no clip: straight to the route
          ),
          onGenerateRoute: (s) {
            if (s.name == Routes.yaga) {
              return MaterialPageRoute<dynamic>(
                settings: s,
                builder: (_) => YagaRoadScreen(
                  args: const YagaRoadArgs(startAtRopes: true),
                  config: rig.config,
                  random: Random(seed),
                  sfx: rig.sfx,
                  ledger: rig.ledger,
                ),
              );
            }
            return MaterialPageRoute<dynamic>(
                settings: s, builder: (_) => const Scaffold());
          },
        ),
      ),
    );

Future<void> _pumpFor(WidgetTester tester, int ms, {int step = 100}) async {
  for (var t = 0; t < ms; t += step) {
    await tester.pump(Duration(milliseconds: step));
  }
}

final Finder _bubbles = find.byWidgetPredicate((w) =>
    w.key is ValueKey<String> &&
    (w.key! as ValueKey<String>).value.startsWith('bubble_rect_'));

Finder _button(String label) =>
    find.byWidgetPredicate((w) => w is BevelButton && w.label == label);

String _allText(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((w) => w.text.toPlainText())
    .join('\n');

/// Taps the first bubble (if any) and lets time pass, until [done] is true.
Future<void> _tapThroughUntil(WidgetTester tester, bool Function() done,
    {int maxSteps = 200}) async {
  for (var i = 0; i < maxSteps && !done(); i++) {
    await tester.pump(const Duration(milliseconds: 250));
    if (done()) return;
    if (_bubbles.evaluate().isNotEmpty) {
      await tester.tap(_bubbles.first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 16));
    }
  }
  expect(done(), isTrue, reason: 'condition not reached in time');
}

/// Crossroads -> Baba Yaga sign -> ropes -> a wrong pull -> the Wizard's
/// road with the three buttons showing.
Future<void> _toWizardRoad(WidgetTester tester, _Rig rig) async {
  final pick = _wizardSeed();
  await tester.pumpWidget(_app(rig, pick.seed));
  await _pumpFor(tester, 500);

  final sign = find.byWidgetPredicate(
      (w) => w is Signpost && !w.pointsLeft, skipOffstage: false);
  await tester.tapAt(tester.getCenter(sign.first));
  await _pumpFor(tester, 3500); // light path, then the road opens
  expect(find.byType(YagaRoadScreen), findsOneWidget);
  await _pumpFor(tester, 3000); // the three creatures come down

  final size = tester.getSize(find.byType(YagaRoadScreen));
  // The hit box of a rope covers the strip from the top to its creature.
  final boxes = find.descendant(
      of: find.byKey(const Key('road_ropes')), matching: find.byType(Listener));
  final rect = tester.getRect(boxes.at(pick.rope));
  // On a narrow screen a "Pull me!" bubble may sit on the strip: take a
  // point the pointer really reaches.
  final target = tester.renderObject(boxes.at(pick.rope));
  Offset? free;
  for (var y = rect.bottom - 10; y > rect.top + 60 && free == null; y -= 8) {
    for (final dx in const [0.0, -20.0, 20.0, -10.0, 10.0]) {
      final p = Offset(rect.center.dx + dx, y);
      final hit = tester.hitTestOnBinding(p);
      if (hit.path.any((e) => identical(e.target, target))) {
        free = p;
        break;
      }
    }
  }
  expect(free, isNotNull, reason: 'a reachable point on the rope strip');
  final start = free!;
  final pull = rig.config.ropes.pullDistance * size.height;
  final gesture = await tester.startGesture(start);
  var moved = 0.0;
  while (moved < pull + 10) {
    await gesture.moveBy(const Offset(0, 10));
    moved += 10;
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await _pumpFor(tester, 1500); // flash, then the Wizard's road
  expect(find.byType(WizardView), findsOneWidget,
      reason: 'seeded wrong pull must land on the Wizard road');

  await _tapThroughUntil(tester, () => _button(_goOn).evaluate().isNotEmpty);
}

/// `VoiceService.instance` chains every voice on one private future. A
/// future completed inside this test's fake clock would schedule the next
/// test's voices in a zone that never runs again, so the chain is moved onto
/// the real zone (with a throwaway backend, nothing is recorded).
Future<void> _settleVoiceQueue(WidgetTester tester) async {
  final voices = VoiceService.instance;
  final keep = voices.backend;
  voices.backend = _VoiceLog();
  await tester.runAsync(() async {
    await voices
        .speak('wizard', AudioState())
        .timeout(const Duration(seconds: 2), onTimeout: () {});
    voices.stop('wizard');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  voices.backend = keep;
}

/// The opposite step at the start of a test: the chain now ends in the real
/// zone, whose microtasks never run during `pump`. One silent call made from
/// this test's zone (let through by a short real wait) moves its end here.
Future<void> _adoptVoiceQueue(WidgetTester tester) async {
  final voices = VoiceService.instance;
  final keep = voices.backend;
  voices.backend = _VoiceLog();
  final done = voices.speak('wizard', AudioState());
  await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)));
  await tester.pump();
  await done;
  voices.stop('wizard');
  await tester.pump();
  voices.backend = keep;
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
  await _settleVoiceQueue(tester);
}

Future<void> _setSize(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('"Go on to the Wizard": one more point, crossroads, both lines',
      (tester) async {
    await _setSize(tester, const Size(1280, 800));
    final rig = await _rig(tester, points: 5);
    await _toWizardRoad(tester, rig);
    expect(rig.ledger.score, 4, reason: 'the wrong pull took one point');

    await tester.tap(_button(_goOn));
    await tester.pump(const Duration(milliseconds: 100));
    // The buttons are gone, so a second tap is impossible.
    expect(_button(_goOn), findsNothing);
    expect(rig.ledger.score, 4, reason: 'nothing is taken before the whirl');

    // Tap through the Wizard's bubble and the storm, then the road closes
    // and the crossroads shows both helper lines.
    final seen = <String>{};
    final dragon = rig.config.texts['dragon_anger']!;
    final keeper = rig.config.texts['keeper_anger']!;
    await _tapThroughUntil(tester, () {
      final text = _allText(tester);
      if (text.contains(dragon)) seen.add('dragon');
      if (text.contains(keeper)) seen.add('keeper');
      return seen.length == 2 && find.byType(YagaRoadScreen).evaluate().isEmpty;
    }, maxSteps: 400);

    expect(find.byType(YagaRoadScreen), findsNothing);
    expect(find.byType(CrossroadsScreen), findsOneWidget);
    expect(rig.ledger.score, 3, reason: 'exactly one more point (2 in total)');
    await _dispose(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('"Back to the crossroads": crossroads, one point taken',
      (tester) async {
    await _setSize(tester, const Size(1280, 800));
    final rig = await _rig(tester, points: 5);
    await _toWizardRoad(tester, rig);
    expect(rig.ledger.score, 4);

    await tester.tap(_button(_crossroads));
    await _pumpFor(tester, 1500);
    expect(find.byType(YagaRoadScreen), findsNothing);
    expect(find.byType(WizardView), findsNothing);
    expect(find.byType(CrossroadsScreen), findsOneWidget);
    // 27 Nov: running off to the crossroads costs 1.
    expect(rig.ledger.score, 3);
    await _dispose(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('"Back to Baba Yaga": ropes again, one point paid',
      (tester) async {
    await _setSize(tester, const Size(1280, 800));
    final rig = await _rig(tester, points: 5);
    await _toWizardRoad(tester, rig);
    expect(rig.ledger.score, 4);

    await tester.tap(_button(_backYaga));
    await _pumpFor(tester, 1000);
    expect(find.byType(YagaRoadScreen), findsOneWidget);
    expect(find.byType(WizardView), findsNothing);
    expect(find.byKey(const Key('road_ropes')), findsOneWidget);
    // 27 Nov: going back to Baba Yaga is the right choice: +1.
    expect(rig.ledger.score, 5);
    await _dispose(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  for (final size in const [Size(1280, 800), Size(360, 640)]) {
    testWidgets(
        'every Wizard button is at least 44x44 and on screen at '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await _setSize(tester, size);
      final rig = await _rig(tester);
      await _toWizardRoad(tester, rig);
      for (final label in [_goOn, _crossroads, _backYaga]) {
        final f = _button(label);
        expect(f, findsOneWidget, reason: label);
        final box = tester.getRect(f);
        expect(box.width, greaterThanOrEqualTo(44), reason: label);
        expect(box.height, greaterThanOrEqualTo(44), reason: label);
        expect(box.left, greaterThanOrEqualTo(0), reason: label);
        expect(box.top, greaterThanOrEqualTo(0), reason: label);
        expect(box.right, lessThanOrEqualTo(size.width), reason: label);
        expect(box.bottom, lessThanOrEqualTo(size.height), reason: label);
      }
      await _dispose(tester);
    }, timeout: const Timeout(Duration(minutes: 3)));
  }

  testWidgets(
      'the Wizard voice plays once when his bubble starts; thunder only '
      'after the bubble is done', (tester) async {
    await _setSize(tester, const Size(1280, 800));
    final rig = await _rig(tester);
    await _toWizardRoad(tester, rig);
    expect(rig.voice.plays.where((p) => p == _voicePath), isEmpty);

    await tester.tap(_button(_goOn));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_bubbles, findsWidgets);
    expect(rig.voice.plays.where((p) => p == _voicePath), hasLength(1));

    // The bubble is still on screen: no thunder, and no second voice.
    await _pumpFor(tester, 1500);
    expect(_bubbles, findsWidgets);
    expect(rig.sfxPlays.where((p) => p == _thunderPath), isEmpty);
    expect(rig.voice.plays.where((p) => p == _voicePath), hasLength(1));

    await _tapThroughUntil(
        tester, () => rig.sfxPlays.contains(_thunderPath));
    expect(_bubbles, findsNothing);
    expect(rig.voice.plays.where((p) => p == _voicePath), hasLength(1));
    await _tapThroughUntil(
        tester, () => find.byType(YagaRoadScreen).evaluate().isEmpty,
        maxSteps: 400);
    await _dispose(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('with the sound off nothing plays, the storm still runs',
      (tester) async {
    await _setSize(tester, const Size(1280, 800));
    final rig = await _rig(tester, soundOn: false, points: 5);
    expect(rig.audio.isSoundOn, isFalse);
    await _toWizardRoad(tester, rig);

    await tester.tap(_button(_goOn));
    await _tapThroughUntil(
        tester, () => find.byType(YagaRoadScreen).evaluate().isEmpty,
        maxSteps: 400);
    expect(rig.voice.plays, isEmpty);
    expect(rig.sfxPlays, isEmpty);
    expect(rig.ledger.score, 3);
    await _dispose(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('dialogue.json maps the Wizard to voice_wizard, and the clip exists',
      () {
    final json = jsonDecode(File('assets/data/dialogue.json').readAsStringSync())
        as Map<String, dynamic>;
    final wizard = (json['voices'] as Map<String, dynamic>)['wizard'];
    expect((wizard as Map<String, dynamic>)['start'], 'voice_wizard');
    expect(File('assets/audio/voice_wizard.mp3').existsSync(), isTrue);
  });
}
