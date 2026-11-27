// Widget test for the ropes of the Yaga road: a right pull of the full
// distance opens the glade, a shorter one does not, taps change nothing and a
// wrong pull costs exactly one point.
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
import 'package:hex_and_herb/game/rope_round.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/yaga_road_screen.dart';
import 'package:hex_and_herb/widgets/rope_stage.dart';
import 'package:hex_and_herb/widgets/wizard_view.dart';

import '../helpers/memory_ledger.dart';

class _SilentBackend implements VoiceBackend {
  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {}
  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {}
  @override
  Future<void> stop() async {}
}

/// Remembers the result the road screen was popped with.
class _Harness {
  RoadExit? result;
  bool popped = false;
}

const Size _screen = Size(1280, 800);

Future<YagaRoadConfig> _prepare(WidgetTester tester) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  VoiceService.instance.backend = _SilentBackend();
  await tester.runAsync(() async {
    await DialogueService.instance.load();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    await JournalState.instance.load();
  });
  return (await tester.runAsync(YagaRoadConfig.load))!;
}

Widget _app(
  YagaRoadConfig cfg,
  MemoryLedger ledger,
  int seed,
  _Harness harness,
) {
  final audio = AudioState();
  final sfx = RoadSfx(
    audio: audio,
    seconds: cfg.sounds,
    play: (path, a) async {},
    stop: () async {},
    stopVoice: () {},
  );
  return LanguageScope(
    notifier: LanguageState(),
    child: AudioStateScope(
      notifier: audio,
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('open_road'),
                onPressed: () async {
                  final r = await Navigator.of(context).pushNamed<RoadExit>(
                    '/road',
                  );
                  harness.popped = true;
                  harness.result = r;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
        onGenerateRoute: (s) => MaterialPageRoute<RoadExit>(
          settings: s,
          builder: (_) => YagaRoadScreen(
            args: const YagaRoadArgs(startAtRopes: true),
            config: cfg,
            random: Random(seed),
            sfx: sfx,
            ledger: ledger,
            frameProbe: (_) async => true,
          ),
        ),
      ),
    ),
  );
}

Future<void> _pumpFor(WidgetTester tester, int ms, {int step = 100}) async {
  for (var t = 0; t < ms; t += step) {
    await tester.pump(Duration(milliseconds: step));
  }
}

/// Opens the road at the ropes and waits until all three creatures hang.
Future<void> _openRopes(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('open_road')));
  await _pumpFor(tester, 800); // route transition and first frames
  await _pumpFor(tester, 3000); // creatures appear one after another
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

RopeRound _round(WidgetTester tester) =>
    tester.widget<RopeStage>(find.byType(RopeStage)).round;

Finder _creature(Creature c) => find.byKey(ValueKey<Creature>(c));

Creature _wrongOne(RopeRound r) =>
    Creature.values.firstWhere((c) => c != r.rightCreature);

/// Presses the creature, drags it down by [dy] and lets go.
Future<void> _drag(WidgetTester tester, Creature c, double dy) async {
  final centre = tester.getCenter(_creature(c));
  // A whole-number start keeps `start + dy - start` exact.
  final start = Offset(centre.dx.roundToDouble(), centre.dy.roundToDouble());
  final g = await tester.startGesture(start);
  await g.moveTo(Offset(start.dx, start.dy + dy));
  await g.up();
  await tester.pump();
}

Finder get _glade => find.byKey(const Key('road_glade'));
Finder get _ripples => find.byKey(const Key('road_ripples'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final seed in [1, 7, 42]) {
    testWidgets('seed $seed: a full pull of the right creature opens the glade',
        (tester) async {
      await tester.binding.setSurfaceSize(_screen);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final cfg = await _prepare(tester);
      final ledger = MemoryLedger(3);
      await tester.pumpWidget(_app(cfg, ledger, seed, _Harness()));
      await _openRopes(tester);

      final round = _round(tester);
      expect(round.phase, RoundPhase.running);
      expect(_glade, findsNothing);
      final right = round.rightCreature!;

      await _drag(tester, right, cfg.ropes.pullDistance * _screen.height);
      expect(_ripples, findsOneWidget);
      await _pumpFor(tester, 1000); // the rings reveal the glade
      expect(_glade, findsOneWidget);
      expect(round.gladeSignals, 1);
      expect(ledger.score, 4, reason: 'a right pull pays 1 (27 Nov)');
      await _dispose(tester);
    });
  }

  testWidgets('one logical pixel short of the pull distance keeps the glade '
      'closed', (tester) async {
    await tester.binding.setSurfaceSize(_screen);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final cfg = await _prepare(tester);
    final ledger = MemoryLedger(3);
    await tester.pumpWidget(_app(cfg, ledger, 5, _Harness()));
    await _openRopes(tester);

    final round = _round(tester);
    final right = round.rightCreature!;
    await _drag(tester, right, cfg.ropes.pullDistance * _screen.height - 1);
    await _pumpFor(tester, 300);

    expect(_glade, findsNothing);
    expect(_ripples, findsNothing);
    expect(round.gladeSignals, 0);
    expect(round.phase, RoundPhase.running);
    expect(ledger.score, 3);
    expect(find.byType(RopeStage), findsOneWidget);
    await _dispose(tester);
  });

  testWidgets('a short tap on each creature changes nothing', (tester) async {
    await tester.binding.setSurfaceSize(_screen);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final cfg = await _prepare(tester);
    final ledger = MemoryLedger(2);
    final harness = _Harness();
    await tester.pumpWidget(_app(cfg, ledger, 11, harness));
    await _openRopes(tester);

    final round = _round(tester);
    final roundNumber = round.round;
    final right = round.rightCreature;
    for (final c in Creature.values) {
      await tester.tapAt(tester.getCenter(_creature(c)));
      await tester.pump(const Duration(milliseconds: 50));
      expect(ledger.score, 2, reason: 'tap on $c');
      expect(round.round, roundNumber);
      expect(round.rightCreature, right);
      expect(round.phase, RoundPhase.running);
      expect(round.held, isNull);
      expect(_glade, findsNothing);
      expect(find.byType(WizardView), findsNothing);
      expect(find.byType(RopeStage), findsOneWidget);
    }
    expect(harness.popped, isFalse);
    await _dispose(tester);
  });

  for (final start in [3, 0]) {
    testWidgets('a wrong pull takes exactly one point (start $start)',
        (tester) async {
      await tester.binding.setSurfaceSize(_screen);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final cfg = await _prepare(tester);
      final ledger = MemoryLedger(start);
      final harness = _Harness();
      await tester.pumpWidget(_app(cfg, ledger, 21, harness));
      await _openRopes(tester);

      final round = _round(tester);
      final wrong = _wrongOne(round);
      await _drag(tester, wrong, cfg.ropes.pullDistance * _screen.height + 5);

      expect(ledger.score, start == 0 ? 0 : start - 1);
      expect(ledger.taken.length, start == 0 ? 0 : 1);
      expect(round.wrongPulls, 1);
      expect(_glade, findsNothing);

      // Flash, then the crossroads or the Wizard's road.
      await _pumpFor(tester, cfg.wrong.flashMs + cfg.wrong.afterFlashMs + 1500);
      expect(_glade, findsNothing);
      final onWizard = find.byType(WizardView).evaluate().isNotEmpty;
      expect(onWizard || harness.popped, isTrue,
          reason: 'crossroads or the Wizard view');
      if (harness.popped) expect(harness.result, RoadExit.wrongBack);
      expect(ledger.score, start == 0 ? 0 : start - 1,
          reason: 'nothing else is taken');
      await _dispose(tester);
    });
  }
}
