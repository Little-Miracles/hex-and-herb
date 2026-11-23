// The brew at the crossroads: the hints, the lab return, the brew that starts
// by itself, the Dragon's warmth, the strip, the stir pad and the finish.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/data/slot_config.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/exit_relay.dart';
import 'package:hex_and_herb/game/finale/brew_game.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/finale/lab_exit.dart';
import 'package:hex_and_herb/game/finale/warmth_game.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/main.dart' show Routes;
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/widgets/crossroads_props.dart';
import 'package:hex_and_herb/widgets/finale/brew_layer.dart';
import 'package:hex_and_herb/widgets/finale/cauldron.dart';
import 'package:hex_and_herb/widgets/finale/stir_pad.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/quiet_fonts.dart';
import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);

Map<String, dynamic> _json(String path) =>
    Map<String, dynamic>.from(jsonDecode(File(path).readAsStringSync()) as Map);

BrewConfig _brewCfg() => BrewConfig.fromJson(Map<String, dynamic>.from(
    _json('assets/data/finale_brew.json')['vodyanoy'] as Map));

QuestDef _quest() => QuestDef.fromJson(
    'vodyanoy',
    Map<String, dynamic>.from((_json('assets/data/finale_quest.json')['quests']
        as Map)['vodyanoy'] as Map));

ArtifactsState _satchel(List<String> carried) {
  ArtifactItem item(String id) => ArtifactItem(
      id: id,
      label: id,
      image: 'assets/images/finale/$id.webp',
      collected: carried.contains(id),
      gather: false);
  return ArtifactsState.fromItems([
    item('herbal_base'),
    item('magician_part'),
    item('elixir'),
    item('flaxseed_oil_spoon'),
  ]);
}

JournalState _journal() => JournalState.fromDefs(const [
      JournalEntryDef(id: 'guest_vodyanoy', text: 'Vodyanoy', points: [30]),
    ]);

class _World {
  _World(this.rig, this.scene, this.cfg, this.journal, this.satchel,
      this.progress);
  final WizardRig rig;
  final SceneDef scene;
  final BrewConfig cfg;
  final JournalState journal;
  final ArtifactsState satchel;
  final FinaleProgress progress;
  int finaleCalls = 0;

  Widget app({RouteFactory? routes}) => wizardScopes(
        rig,
        MaterialApp(
          navigatorObservers: [rig.routes],
          home: CrossroadsScreen(
            startUnlocked: true,
            scene: scene,
            frameProbe: (_) async => false,
            quest: _quest(),
            brewConfig: cfg,
            journal: journal,
            satchel: satchel,
            finaleProgress: progress,
            onFinale: () => finaleCalls++,
          ),
          onGenerateRoute: routes ??
              (s) => MaterialPageRoute<Object?>(
                  settings: s, builder: (_) => const Scaffold()),
        ),
      );
}

Future<_World> _world(WidgetTester tester,
    {List<String> carried = const [],
    FinalePhase phase = FinalePhase.none,
    Size size = _laptop}) async {
  final rig = await makeWizardRig(tester, size);
  final scene = (await tester
      .runAsync(() => SceneDef.load('assets/data/scenes/crossroads.json')))!;
  final progress = FinaleProgress.forTesting()..advance(phase);
  return _World(
      rig, scene, _brewCfg(), _journal(), _satchel(carried), progress);
}

Future<void> _pump(WidgetTester tester, _World w,
    {RouteFactory? routes}) async {
  await tester.pumpWidget(w.app(routes: routes));
  await pumpFor(tester, 500);
}

/// Waits for the next bubble and returns who speaks and what.
Future<({String speaker, String text})> _nextBubble(WidgetTester tester) async {
  await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 12000,
      step: 50);
  expect(bubbleEntries(tester), isNotEmpty, reason: 'a bubble was expected');
  final e = bubbleEntries(tester).first;
  return (speaker: e.speaker ?? '', text: e.text);
}

Future<void> _dismissBubbles(WidgetTester tester) =>
    tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);

Finder _card(String id) => find.byKey(BrewLayer.cardKey(id));

/// A widget test whose body ignores the failed font downloads of the test
/// environment (the goal line and the bubbles use web fonts).
void testQ(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) => quietFonts(() => body(tester)));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('hints', () {
    testQ('herbs only: the Keeper says the Magician still owes his part',
        (tester) async {
      final w = await _world(tester, carried: ['herbal_base']);
      await _pump(tester, w);
      final b = await _nextBubble(tester);
      expect(b.speaker, 'keeper_road');
      expect(b.text,
          "You have Baba Yaga's herbs. The Wizard still owes you his starlight.");
      await _dismissBubbles(tester);
      expect(find.byKey(BrewLayer.cauldronKey), findsNothing,
          reason: 'the brew does not start');
      expect(w.progress.phase, FinalePhase.none);
      await leaveWizard(tester);
    });

    testQ("the part only: the herbs are still at Baba Yaga's", (tester) async {
      final w = await _world(tester, carried: ['magician_part']);
      await _pump(tester, w);
      final b = await _nextBubble(tester);
      expect(b.speaker, 'keeper_road');
      expect(
          b.text, "Starlight, yes — but the herbs are still at Baba Yaga's.");
      await _dismissBubbles(tester);
      expect(find.byKey(BrewLayer.cauldronKey), findsNothing);
      await leaveWizard(tester);
    });

    testQ('nothing carried: nothing is said and no brew starts',
        (tester) async {
      final w = await _world(tester);
      await _pump(tester, w);
      await pumpFor(tester, 5000);
      expect(bubbleEntries(tester), isEmpty);
      expect(find.byKey(BrewLayer.cauldronKey), findsNothing);
      await leaveWizard(tester);
    });
  });

  group('the lab return', () {
    // The wizard road replaces itself with the laboratory, as the app does;
    // the laboratory takes what it gives and pops its exit later.
    RouteFactory routes(_World w, LabExit exit, List<String> collect) => (s) {
          if (s.name == Routes.wizard) {
            return MaterialPageRoute<Object?>(
              settings: s,
              builder: (c) => TextButton(
                key: const Key('road'),
                onPressed: () => ExitRelay.handOver(Navigator.of(c)
                    .pushReplacementNamed<Object?, Object?>('/lab')),
                child: const Text('road'),
              ),
            );
          }
          if (s.name == '/lab') {
            return MaterialPageRoute<Object?>(
              settings: s,
              builder: (c) => TextButton(
                key: const Key('lab'),
                onPressed: () {
                  for (final id in collect) {
                    w.satchel.collect(id);
                  }
                  if (collect.contains('magician_part')) {
                    w.progress.advance(FinalePhase.labDone);
                  }
                  Navigator.of(c).pop(exit);
                },
                child: const Text('lab'),
              ),
            );
          }
          return MaterialPageRoute<Object?>(
              settings: s, builder: (_) => const Scaffold());
        };

    Future<void> goToLabAndBack(WidgetTester tester) async {
      // Wait until the choice is open, then take the Wizard's road.
      final sign = find.byWidgetPredicate(
          (w) => w is Signpost && w.pointsLeft == true,
          skipOffstage: false);
      await pumpFor(tester, 4000);
      await tester.tapAt(tester.getCenter(sign.first));
      await pumpUntil(tester,
          () => find.byKey(const Key('road')).evaluate().isNotEmpty, 8000);
      await tester.tap(find.byKey(const Key('road')));
      await pumpFor(tester, 800);
      expect(find.byKey(const Key('lab')), findsOneWidget);
      await tester.tap(find.byKey(const Key('lab')));
      await pumpFor(tester, 800);
    }

    testQ(
        'with the part only: a helper says the starlight line, then the '
        'Keeper asks for the herbs', (tester) async {
      final w = await _world(tester);
      await _pump(tester, w,
          routes: routes(w, LabExit.leftWithEssence, ['magician_part']));
      await goToLabAndBack(tester);
      final first = await _nextBubble(tester);
      expect(['dragon_road', 'keeper_road'], contains(first.speaker));
      expect(first.text,
          'Starlight in a bottle! Now let us see what the old book says.');
      await _dismissBubbles(tester);
      // (The Keeper's next line may already be waiting.)
      final second = await _nextBubble(tester);
      expect(second.speaker, 'keeper_road');
      expect(second.text,
          "Starlight, yes — but the herbs are still at Baba Yaga's.");
      expect(find.byKey(BrewLayer.cauldronKey), findsNothing);
      await leaveWizard(tester);
    });

    testQ('with both parts: the line, then the brew starts by itself',
        (tester) async {
      final w = await _world(tester);
      await _pump(tester, w,
          routes: routes(
              w, LabExit.leftWithEssence, ['herbal_base', 'magician_part']));
      await goToLabAndBack(tester);
      final first = await _nextBubble(tester);
      expect(first.text,
          'Starlight in a bottle! Now let us see what the old book says.');
      await _dismissBubbles(tester);
      final keeper = await _nextBubble(tester);
      expect(keeper.speaker, 'keeper_road');
      expect(keeper.text,
          'Back with both hands full! Herbs from the hut and starlight from the tower.');
      await leaveWizard(tester);
    });

    testQ('leaving the lab without the part says no starlight line',
        (tester) async {
      final w = await _world(tester);
      await _pump(tester, w, routes: routes(w, LabExit.left, const []));
      await goToLabAndBack(tester);
      await pumpFor(tester, 3000);
      expect(bubbleEntries(tester), isEmpty);
      await leaveWizard(tester);
    });
  });

  group('the brew starts by itself', () {
    testQ('both parts: the Keeper, then the Dragon, then the gauge',
        (tester) async {
      final w = await _world(tester, carried: ['herbal_base', 'magician_part']);
      await _pump(tester, w);
      final keeper = await _nextBubble(tester);
      expect(keeper.speaker, 'keeper_road');
      expect(keeper.text,
          'Back with both hands full! Herbs from the hut and starlight from the tower.');
      // The cauldron stands in front of the stump, fully on the screen.
      final box = tester.getRect(find.byKey(BrewLayer.cauldronKey));
      expect(box.left, greaterThanOrEqualTo(0));
      expect(box.right, lessThanOrEqualTo(_laptop.width));
      expect(box.top, greaterThanOrEqualTo(0));
      expect(box.bottom, lessThanOrEqualTo(_laptop.height));
      expect(w.progress.phase, FinalePhase.brewStarted);
      expect(find.byKey(BrewLayer.gaugeKey), findsNothing);
      // Never two voices at once: one bubble at a time, in strict order.
      expect(bubbleEntries(tester), hasLength(1));
      await tapThroughUntil(tester,
          () => bubbleEntries(tester).any((b) => b.speaker == 'dragon_road'));
      expect(bubbleEntries(tester), hasLength(1));
      expect(bubbleEntries(tester).single.text,
          'And the warm water is mine. Warm, not boiling — this is a morning drink, not a soup!');
      await _dismissBubbles(tester);
      await pumpFor(tester, 600);
      expect(find.byKey(BrewLayer.gaugeKey), findsOneWidget);
      await leaveWizard(tester);
    });

    testQ('re-entering after the start: no start lines, the gauge is there',
        (tester) async {
      final w = await _world(tester,
          carried: ['herbal_base', 'magician_part'],
          phase: FinalePhase.brewStarted);
      await _pump(tester, w);
      await pumpUntil(tester,
          () => find.byKey(BrewLayer.cauldronKey).evaluate().isNotEmpty, 8000);
      await pumpFor(tester, 1500);
      expect(find.byKey(BrewLayer.cauldronKey), findsOneWidget);
      expect(bubbleEntries(tester), isEmpty);
      expect(find.byKey(BrewLayer.gaugeKey), findsOneWidget);
      await leaveWizard(tester);
    });

    testQ('too hot: the Keeper says it once, bubbles never stack',
        (tester) async {
      final w = await _world(tester,
          carried: ['herbal_base', 'magician_part'],
          phase: FinalePhase.brewStarted);
      await _pump(tester, w);
      await pumpUntil(tester,
          () => find.byKey(BrewLayer.dragonKey).evaluate().isNotEmpty, 8000);
      final g = await tester
          .startGesture(tester.getCenter(find.byKey(BrewLayer.dragonKey)));
      var seen = false;
      for (var i = 0; i < 700; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final bubbles = bubbleEntries(tester);
        expect(bubbles.length, lessThanOrEqualTo(1));
        if (bubbles.isNotEmpty) {
          expect(bubbles.single.text, 'Too hot! Aloe does not like boiling.');
          expect(bubbles.single.speaker, 'keeper_road');
          seen = true;
        }
      }
      await g.up();
      expect(seen, isTrue);
      expect(w.journal.score, 0, reason: 'the red zone costs nothing');
      await leaveWizard(tester);
    });

    testQ('the cauldron fits on every layout', (tester) async {
      for (final size in const [
        Size(1280, 800),
        Size(768, 1024),
        Size(390, 844),
        Size(844, 390),
      ]) {
        final w = await _world(tester,
            carried: ['herbal_base', 'magician_part'],
            phase: FinalePhase.brewStarted,
            size: size);
        await _pump(tester, w);
        await pumpUntil(tester,
            () => find.byKey(BrewLayer.gaugeKey).evaluate().isNotEmpty, 8000);
        for (final key in [BrewLayer.cauldronKey, BrewLayer.gaugeKey]) {
          final r = tester.getRect(find.byKey(key));
          expect(r.left, greaterThanOrEqualTo(-0.5), reason: '$key $size');
          expect(r.right, lessThanOrEqualTo(size.width + 0.5),
              reason: '$key $size');
          expect(r.top, greaterThanOrEqualTo(-0.5), reason: '$key $size');
          expect(r.bottom, lessThanOrEqualTo(size.height + 0.5),
              reason: '$key $size');
        }
        await leaveWizard(tester);
      }
    });
  });

  group('the strip, the stirs and the finish', () {
    Future<_World> mixing(WidgetTester tester) async {
      final w = await _world(tester,
          carried: ['herbal_base', 'magician_part'], phase: FinalePhase.warm);
      await _pump(tester, w);
      await pumpUntil(
          tester, () => _card('herbal_base').evaluate().isNotEmpty, 8000);
      await pumpFor(tester, 300);
      return w;
    }

    Future<void> drag(WidgetTester tester, Finder card, Offset to) async {
      final g = await tester.startGesture(tester.getCenter(card));
      await tester.pump(const Duration(milliseconds: 16));
      await g.moveTo(to);
      await tester.pump(const Duration(milliseconds: 16));
      await g.up();
    }

    Offset cauldron(WidgetTester tester) =>
        tester.getCenter(find.byKey(BrewLayer.cauldronKey));

    Future<void> stirOnce(WidgetTester tester, {double degrees = 370}) async {
      final c = cauldron(tester);
      Offset at(double d) =>
          c +
          Offset(math.cos(d * math.pi / 180), math.sin(d * math.pi / 180)) * 60;
      final g = await tester.startGesture(at(0));
      for (var d = 10.0; d <= degrees; d += 10) {
        await g.moveTo(at(d));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await tester.pump(const Duration(milliseconds: 500));
    }

    testQ('both cards show; resuming after the warmth says nothing',
        (tester) async {
      final w = await mixing(tester);
      expect(_card('herbal_base'), findsOneWidget);
      expect(_card('magician_part'), findsOneWidget);
      expect(find.byKey(BrewLayer.gaugeKey), findsNothing);
      expect(bubbleEntries(tester), isEmpty);
      expect(w.progress.phase, FinalePhase.warm);
      await leaveWizard(tester);
    });

    testQ('a part dropped early returns to the strip and changes nothing',
        (tester) async {
      final w = await mixing(tester);
      final home = tester.getCenter(_card('magician_part'));
      await drag(tester, _card('magician_part'), cauldron(tester));
      // Before the base: back in 300 ms.
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.getCenter(_card('magician_part')), home);
      expect(w.journal.entry('finale_elixir'), isNull);
      expect(w.satchel.carried.any((i) => i.id == 'magician_part'), isTrue);

      // The base into the cauldron; then the part before the stirs.
      await drag(tester, _card('herbal_base'), cauldron(tester));
      await tester.pump(const Duration(milliseconds: 400));
      expect(_card('herbal_base'), findsNothing);
      expect(w.progress.baseAdded, isTrue);
      // (The strip now holds one card, so it rests in the middle.)
      final home2 = tester.getCenter(_card('magician_part'));
      await drag(tester, _card('magician_part'), cauldron(tester));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.getCenter(_card('magician_part')), home2);
      expect(w.journal.entry('finale_elixir'), isNull);
      expect(w.satchel.carried.any((i) => i.id == 'magician_part'), isTrue);
      await leaveWizard(tester);
    });

    testQ('a base dropped outside the cauldron goes back', (tester) async {
      final w = await mixing(tester);
      final home = tester.getCenter(_card('herbal_base'));
      await drag(tester, _card('herbal_base'), const Offset(100, 200));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.getCenter(_card('herbal_base')), home);
      expect(w.progress.baseAdded, isFalse);
      await leaveWizard(tester);
    });

    testQ(
        'base, three stirs, the part in the middle: elixir and spoon are '
        'collected, the items are used up, +10 once', (tester) async {
      final w = await mixing(tester);
      await drag(tester, _card('herbal_base'), cauldron(tester));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(StirPad.padKey), findsOneWidget);

      // Less than a full circle counts for nothing.
      await stirOnce(tester, degrees: 300);
      expect(w.progress.stirs, 0);
      for (var i = 1; i <= 3; i++) {
        await stirOnce(tester);
        expect(w.progress.stirs, i);
      }
      expect(find.byKey(StirPad.padKey), findsNothing,
          reason: 'the arrow is gone after three stirs');

      // The part off the middle of the swirl goes back.
      final c = cauldron(tester);
      final width = tester.getSize(find.byKey(BrewLayer.cauldronKey)).width;
      await drag(tester, _card('magician_part'), c + Offset(width * 0.4, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(w.journal.entry('finale_elixir'), isNull);

      await drag(tester, _card('magician_part'), c);
      await tester.pump(const Duration(milliseconds: 100));
      expect(w.journal.entry('finale_elixir')!.points, 10);
      expect(w.journal.entry('finale_elixir')!.text, 'The elixir is ready');
      expect(w.journal.score, 10);
      bool has(String id) => w.satchel.carried.any((i) => i.id == id);
      expect(has('elixir'), isTrue);
      expect(has('flaxseed_oil_spoon'), isTrue);
      expect(has('herbal_base'), isFalse);
      expect(has('magician_part'), isFalse);
      expect(w.progress.phase, FinalePhase.mixed);
      expect(_card('magician_part'), findsNothing);
      final b = await _nextBubble(tester);
      expect(b.speaker, 'keeper_road');
      expect(
          b.text, 'By root, warm breath and starlight — the elixir is ready.');
      await leaveWizard(tester);
    });
  });

  group('the Dragon\'s warmth (BrewLayer)', () {
    late SceneDef scene;

    Future<({WarmthGame warm, MemoryKitchenLedger ledger, List<int> done})>
        pumpLayer(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(_laptop);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      scene = (await tester.runAsync(
          () => SceneDef.load('assets/data/scenes/crossroads.json')))!;
      final cfg = _brewCfg();
      final ledger = MemoryKitchenLedger();
      final satchel = _satchel(['herbal_base', 'magician_part']);
      final warm = WarmthGame(cfg, ledger);
      final brew = BrewGame(cfg, ledger, satchel);
      final done = <int>[];
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: BrewLayer(
            cfg: cfg,
            warm: warm,
            brew: brew,
            satchel: satchel,
            dragonRect: scene.characters['dragon']!,
            snout: scene.snouts['dragon']!,
            showGauge: true,
            onWarmDone: () => done.add(1),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 16));
      return (warm: warm, ledger: ledger, done: done);
    }

    testQ('press raises the needle at 25 per second, release lowers it',
        (tester) async {
      final r = await pumpLayer(tester);
      final dragon = tester.getCenter(find.byKey(BrewLayer.dragonKey));
      expect(find.byKey(BrewLayer.flameKey), findsNothing);
      final g = await tester.startGesture(dragon);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byKey(BrewLayer.flameKey), findsOneWidget);
      // About 0.64 s at 25 per second.
      expect(r.warm.needle, inInclusiveRange(12, 20));
      await g.up();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byKey(BrewLayer.flameKey), findsNothing);
      final high = r.warm.needle;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(r.warm.needle, lessThan(high));
    });

    testQ('three seconds of green end the step: +10 once, presses ignored',
        (tester) async {
      final r = await pumpLayer(tester);
      final dragon = tester.getCenter(find.byKey(BrewLayer.dragonKey));
      TestGesture? g;
      for (var i = 0; i < 1500 && !r.warm.done; i++) {
        final want = r.warm.needle < 50;
        if (want && g == null) g = await tester.startGesture(dragon);
        if (!want && g != null) {
          await g.up();
          g = null;
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      if (g != null) await g.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(r.warm.done, isTrue);
      expect(r.done, hasLength(1));
      expect(r.ledger.events.single.text, 'The water is warm');
      expect(r.ledger.events.single.points, 10);
      // Further presses change nothing.
      final needle = r.warm.needle;
      expect(find.byKey(BrewLayer.dragonKey), findsNothing);
      await tester.tapAt(dragon);
      await tester.pump(const Duration(milliseconds: 200));
      expect(r.warm.needle, needle);
      expect(r.ledger.events, hasLength(1));
    });

    testQ('too hot: steam, the needle goes back to 50, no points',
        (tester) async {
      final r = await pumpLayer(tester);
      final dragon = tester.getCenter(find.byKey(BrewLayer.dragonKey));
      final g = await tester.startGesture(dragon);
      for (var i = 0; i < 400 && r.warm.redEntries == 0; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(r.warm.redEntries, 1);
      expect(r.warm.needle, 50);
      expect(r.warm.burstActive, isTrue);
      expect(r.ledger.events, isEmpty);
      // The burst lasts 1 s.
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(r.warm.burstActive, isFalse);
      await g.up();
      await tester.pump(const Duration(milliseconds: 16));
    });
  });

  group('the cauldron picture slot', () {
    final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

    Widget host(Set<String> files) => Directionality(
          textDirection: TextDirection.ltr,
          child: DefaultAssetBundle(
            bundle: _Bundle(files, png),
            child: const Center(
              child: CauldronArt(
                size: 200,
                liquid: Rect.fromLTWH(0.18, 0.26, 0.64, 0.14),
                fill: 1,
                glow: 0,
                ladleTurns: null,
                slots: SlotConfig(
                    {'cauldron': 'assets/images/crossroads/cauldron.webp'}),
              ),
            ),
          ),
        );

    testQ('with the picture: drawn as a picture, water still in code',
        (tester) async {
      await tester.pumpWidget(host({'assets/images/crossroads/cauldron.webp'}));
      await tester.pump();
      await tester.pump();
      expect(find.byType(Image), findsOneWidget);
      expect(tester.getSize(find.byType(CauldronArt)), const Size(200, 200));
      expect(find.byKey(CauldronArt.liquidKey), findsOneWidget);
    });

    testQ('without the picture: the code drawing fills the same box',
        (tester) async {
      await tester.pumpWidget(host(<String>{}));
      await tester.pump();
      await tester.pump();
      expect(find.byType(Image), findsNothing);
      expect(tester.getSize(find.byType(CauldronArt)), const Size(200, 200));
      expect(find.byKey(CauldronArt.liquidKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

class _Bundle extends CachingAssetBundle {
  _Bundle(this.files, this.png);
  final Set<String> files;
  final Uint8List png;
  @override
  Future<ByteData> load(String key) async {
    if (!files.contains(key)) throw FlutterError('missing $key');
    return ByteData.sublistView(png);
  }
}
