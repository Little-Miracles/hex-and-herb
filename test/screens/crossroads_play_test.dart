// The crossroads goal line, the Keeper's missing-part lines with the sign
// pulse, and the brew steps done by taps instead of drags.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/data/play_clear_config.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/widgets/crossroads_props.dart';
import 'package:hex_and_herb/widgets/finale/brew_layer.dart';
import 'package:hex_and_herb/widgets/finale/give_layer.dart';
import 'package:hex_and_herb/widgets/finale/stir_pad.dart';
import 'package:hex_and_herb/widgets/play/hand_pointer.dart';
import 'package:hex_and_herb/widgets/story_bubble.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';

import '../helpers/quiet_fonts.dart';
import '../helpers/wizard_rig.dart';
import '../helpers/z_order.dart';

const Size _laptop = Size(1280, 800);
const Size _phone = Size(390, 844);
const String _marker = 'TODO: text from author';

Map<String, dynamic> _json(String path) => Map<String, dynamic>.from(
    jsonDecode(File(path).readAsStringSync()) as Map);

BrewConfig _brewCfg() => BrewConfig.fromJson(Map<String, dynamic>.from(
    _json('assets/data/finale_brew.json')['vodyanoy'] as Map));

QuestDef _quest() => QuestDef.fromJson(
    'vodyanoy',
    Map<String, dynamic>.from(
        (_json('assets/data/finale_quest.json')['quests'] as Map)['vodyanoy']
            as Map));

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

class _World {
  _World(this.rig, this.scene, this.journal, this.satchel, this.progress,
      this.play);
  final WizardRig rig;
  final SceneDef scene;
  final JournalState journal;
  final ArtifactsState satchel;
  final FinaleProgress progress;
  final PlayClearConfig? play;

  bool has(String id) => satchel.carried.any((i) => i.id == id);

  Widget app() => wizardScopes(
        rig,
        MaterialApp(
          navigatorObservers: [rig.routes],
          home: CrossroadsScreen(
            startUnlocked: true,
            scene: scene,
            frameProbe: (_) async => false,
            quest: _quest(),
            brewConfig: _brewCfg(),
            journal: journal,
            satchel: satchel,
            finaleProgress: progress,
            play: play,
          ),
          onGenerateRoute: (s) => MaterialPageRoute<Object?>(
              settings: s, builder: (_) => const Scaffold()),
        ),
      );
}

/// [met]: the first guest was met (his task is in the journal), so the
/// Keeper has a quest to talk about.
Future<_World> _world(WidgetTester tester,
    {List<String> carried = const [],
    FinalePhase phase = FinalePhase.none,
    Size size = _laptop,
    bool met = true,
    PlayClearConfig? play}) async {
  final rig = await makeWizardRig(tester, size);
  final scene = (await tester.runAsync(
      () => SceneDef.load('assets/data/scenes/crossroads.json')))!;
  final journal = JournalState.fromDefs(const [
    JournalEntryDef(id: 'guest_vodyanoy', text: 'Vodyanoy', points: [30]),
  ]);
  if (met) journal.open('guest_vodyanoy');
  return _World(rig, scene, journal, _satchel(carried),
      FinaleProgress.forTesting()..advance(phase), play);
}

Future<void> _pump(WidgetTester tester, _World w) async {
  await tester.pumpWidget(w.app());
  await pumpFor(tester, 500);
}

/// Pumps until the goal line shows (the screen reads its data first).
Future<void> _pumpGoal(WidgetTester tester, _World w) async {
  await _pump(tester, w);
  await pumpUntil(tester, () => _goal.evaluate().isNotEmpty, 8000, step: 50);
  await pumpFor(tester, 400);
}

/// A widget test whose body ignores the failed font downloads.
void testQ(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) => quietFonts(() => body(tester)));

final Finder _goal = find.byKey(const Key('crossroads_goal'));

/// The goal sentence without the painted boxes, or null when none shows.
String? _goalText(WidgetTester tester) {
  if (_goal.evaluate().isEmpty) return null;
  final rich = find.descendant(of: _goal, matching: find.byType(RichText));
  return tester
      .widget<RichText>(rich.last)
      .text
      .toPlainText(includePlaceholders: false);
}

int _filledTicks() => find
    .descendant(of: _goal, matching: find.byKey(const ValueKey<bool>(true)))
    .evaluate()
    .length;

Future<({String speaker, String text})> _nextBubble(WidgetTester tester) async {
  await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 12000,
      step: 50);
  expect(bubbleEntries(tester), isNotEmpty, reason: 'a bubble was expected');
  final e = bubbleEntries(tester).first;
  return (speaker: e.speaker ?? '', text: e.text);
}

Future<void> _dismiss(WidgetTester tester) =>
    tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);

Finder _card(String id) => find.byKey(BrewLayer.cardKey(id));
Finder _pulse(String sign) => find.byKey(Key('pulse_$sign'));
Finder _cauldronPulse() => find.byKey(const Key('brew_pulse_cauldron'));

Offset _cauldron(WidgetTester tester) =>
    tester.getCenter(find.byKey(BrewLayer.cauldronKey));

Future<void> _drag(WidgetTester tester, Finder card, Offset to) async {
  final g = await tester.startGesture(tester.getCenter(card));
  await tester.pump(const Duration(milliseconds: 16));
  await g.moveTo(to);
  await tester.pump(const Duration(milliseconds: 16));
  await g.up();
}

/// The brew, resumed after the warmth: both cards on the strip.
Future<_World> _mixing(WidgetTester tester, {Size size = _laptop}) async {
  final w = await _world(tester,
      carried: ['herbal_base', 'magician_part'],
      phase: FinalePhase.warm,
      size: size);
  await _pump(tester, w);
  await pumpUntil(
      tester, () => _card('herbal_base').evaluate().isNotEmpty, 8000);
  await pumpFor(tester, 500);
  return w;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  final quest = _quest();
  final brew = _brewCfg();

  group('the goal line with the two ticks', () {
    for (final size in const [_laptop, _phone]) {
      testQ('shows the data text word for word, inside the screen, at $size',
          (tester) async {
        final w = await _world(tester, size: size, met: false);
        await _pumpGoal(tester, w);
        expect(_goalText(tester),
            quest.text('goal_ticks').replaceAll('\u2610', ''));
        final box = tester.getRect(_goal);
        expect(box.left, greaterThanOrEqualTo(0));
        expect(box.right, lessThanOrEqualTo(size.width));
        expect(box.top, greaterThanOrEqualTo(0));
        expect(box.bottom, lessThanOrEqualTo(size.height));
        expect(_filledTicks(), 0);
        await leaveWizard(tester);
      });
    }

    testQ('the ticks follow the satchel and stay filled when a part is used',
        (tester) async {
      final w = await _world(tester, carried: ['herbal_base'], met: false);
      await _pumpGoal(tester, w);
      expect(_filledTicks(), 1);

      w.satchel.collect('magician_part');
      await pumpFor(tester, 300);
      expect(_filledTicks(), 2);

      // A part that goes into the brew keeps its tick.
      w.satchel.consume('satchel', 'herbal_base');
      await pumpFor(tester, 300);
      expect(_filledTicks(), 2);
      await leaveWizard(tester);
    });

    testQ('the ticks keep their state when the brew starts', (tester) async {
      final w = await _world(tester, carried: ['herbal_base', 'magician_part']);
      await _pumpGoal(tester, w);
      final first = await _nextBubble(tester);
      expect(first.text, brew.text('start_keeper'));
      expect(_goalText(tester),
          quest.text('goal_ticks').replaceAll('\u2610', ''));
      expect(_filledTicks(), 2);
      await leaveWizard(tester);
    });

    testQ('the goal line is above an open bubble', (tester) async {
      final w = await _world(tester, carried: ['herbal_base']);
      await _pumpGoal(tester, w);
      await _nextBubble(tester);
      expect(paintsAbove(_goal, find.byType(BubbleStage)), isTrue);
      expect(paintsAbove(find.byType(TopBar), _goal), isTrue);
      await leaveWizard(tester);
    });

    testQ('the data file holds the author sentence with two boxes',
        (tester) async {
      expect(quest.text('goal_ticks'),
          "Bring \u2610 Baba Yaga's herbs and \u2610 the Wizard's starlight.");
      expect(
          PlayClearConfig.fromJson(_json('assets/data/play_clear.json'))
              .signPulseMaxMs,
          10000);
    });
  });

  group('the brew goal lines', () {
    for (final size in const [_laptop, _phone]) {
      testQ('warm step: the line from the data at $size', (tester) async {
        final w = await _world(tester,
            carried: ['herbal_base', 'magician_part'],
            phase: FinalePhase.brewStarted,
            size: size);
        await _pump(tester, w);
        await pumpUntil(tester,
            () => find.byKey(BrewLayer.gaugeKey).evaluate().isNotEmpty, 8000);
        await pumpFor(tester, 500);
        expect(_goalText(tester), brew.text('goal_warm'));
        expect(_filledTicks(), 0, reason: 'no ticks during a brew step');
        final box = tester.getRect(_goal);
        expect(box.right, lessThanOrEqualTo(size.width));
        expect(box.bottom, lessThanOrEqualTo(size.height));
        await leaveWizard(tester);
      });

      testQ('herbs step: the line from the data at $size', (tester) async {
        await _mixing(tester, size: size);
        expect(_goalText(tester), brew.text('goal_herbs'));
        await leaveWizard(tester);
      });
    }

    testQ('stir, starlight, then gone; the order is the old one',
        (tester) async {
      final w = await _mixing(tester);
      await tester.tap(_card('herbal_base'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(BrewLayer.cauldronTapKey));
      await pumpFor(tester, 700);
      expect(_goalText(tester), brew.text('goal_stir'));

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(StirPad.padKey));
        await pumpFor(tester, 100);
      }
      await pumpFor(tester, 500);
      expect(w.progress.stirs, 3);
      expect(_goalText(tester), brew.text('goal_starlight'));

      await tester.tap(_card('magician_part'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(BrewLayer.cauldronTapKey));
      await pumpFor(tester, 500);
      expect(w.progress.phase, FinalePhase.mixed);
      expect(_goal, findsNothing, reason: 'removed within 500 ms');
      await leaveWizard(tester);
    });

    testQ('give step: the line from the data, gone when the elixir is given',
        (tester) async {
      final w = await _world(tester,
          carried: ['elixir', 'flaxseed_oil_spoon'], phase: FinalePhase.mixed);
      await _pump(tester, w);
      await pumpUntil(tester,
          () => find.byKey(GiveLayer.glassKey).evaluate().isNotEmpty, 12000,
          step: 50);
      await pumpFor(tester, 2000);
      expect(_goalText(tester), brew.text('goal_give'));

      // The spoon and the glass are taps already: oil first, then the elixir.
      await tester.tap(find.byKey(GiveLayer.spoonKey));
      await pumpFor(tester, 700);
      expect(w.progress.oilGiven, isTrue);
      await tester.tap(find.byKey(GiveLayer.glassKey));
      await pumpUntil(
          tester, () => w.journal.entry('guest_vodyanoy')!.done, 6000,
          step: 50);
      expect(w.journal.entry('guest_vodyanoy')!.done, isTrue);
      expect(w.has('elixir'), isFalse);
      expect(w.has('flaxseed_oil_spoon'), isFalse);
      await pumpFor(tester, 700);
      expect(_goal, findsNothing);
      await leaveWizard(tester);
    });
  });

  group('the Keeper names what is missing', () {
    testQ('herbs only: his line, and only the Wizard sign pulses',
        (tester) async {
      final w = await _world(tester, carried: ['herbal_base']);
      await _pump(tester, w);
      final b = await _nextBubble(tester);
      expect(b.speaker, 'keeper_road');
      expect(b.text, quest.text('need_magician'));
      expect(b.text,
          "You have Baba Yaga's herbs. The Wizard still owes you his starlight.");
      expect(_pulse('sign_wizard'), findsOneWidget);
      expect(_pulse('sign_yaga'), findsNothing);
      await leaveWizard(tester);
    });

    testQ('starlight only: his line, and only the Baba Yaga sign pulses',
        (tester) async {
      final w = await _world(tester, carried: ['magician_part']);
      await _pump(tester, w);
      final b = await _nextBubble(tester);
      expect(b.speaker, 'keeper_road');
      expect(b.text, quest.text('need_herbs'));
      expect(b.text,
          "Starlight, yes \u2014 but the herbs are still at Baba Yaga's.");
      expect(_pulse('sign_yaga'), findsOneWidget);
      expect(_pulse('sign_wizard'), findsNothing);
      await leaveWizard(tester);
    });

    testQ('neither: his line, and both signs pulse', (tester) async {
      final w = await _world(tester);
      await _pump(tester, w);
      final b = await _nextBubble(tester);
      expect(b.speaker, 'keeper_road');
      expect(b.text, quest.text('need_both'));
      expect(b.text,
          'The recipe needs two halves: herbs from Baba Yaga and starlight from the Wizard.');
      expect(_pulse('sign_wizard'), findsOneWidget);
      expect(_pulse('sign_yaga'), findsOneWidget);
      await leaveWizard(tester);
    });

    testQ('the line comes on every arrival, not only the first',
        (tester) async {
      final w = await _world(tester);
      for (var visit = 0; visit < 3; visit++) {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        await _pump(tester, w);
        final b = await _nextBubble(tester);
        expect(b.text, quest.text('need_both'), reason: 'visit $visit');
      }
      await leaveWizard(tester);
    });

    testQ('both parts: the brew starts, no missing-part line, no pulse',
        (tester) async {
      final w = await _world(tester, carried: ['herbal_base', 'magician_part']);
      await _pump(tester, w);
      final b = await _nextBubble(tester);
      expect(b.text, brew.text('start_keeper'));
      expect(_pulse('sign_wizard'), findsNothing);
      expect(_pulse('sign_yaga'), findsNothing);
      for (final t in [
        quest.text('need_magician'),
        quest.text('need_herbs'),
        quest.text('need_both'),
      ]) {
        expect(bubbleEntries(tester).map((e) => e.text), isNot(contains(t)));
      }
      await leaveWizard(tester);
    });

    testQ('no line right after the opening story in the same visit',
        (tester) async {
      final rig = await makeWizardRig(tester, _laptop);
      final scene = (await tester.runAsync(
          () => SceneDef.load('assets/data/scenes/crossroads.json')))!;
      // The shared journal: the story opens the first guest's task in it.
      final journal = JournalState.instance;
      await tester.pumpWidget(wizardScopes(
        rig,
        MaterialApp(
          home: CrossroadsScreen(
            playStory: true,
            scene: scene,
            frameProbe: (_) async => false,
            quest: quest,
            brewConfig: brew,
            journal: journal,
            satchel: _satchel(const []),
            finaleProgress: FinaleProgress.forTesting(),
          ),
        ),
      ));
      final seen = <String>{};
      for (var i = 0; i < 700 && !journal.has('magician_essence'); i++) {
        await tester.pump(const Duration(milliseconds: 500));
        seen.addAll(bubbleEntries(tester).map((e) => e.text));
      }
      expect(journal.has('magician_essence'), isTrue,
          reason: 'the story reached its end');
      // The story is over; give the screen time to say a line, if it would.
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        seen.addAll(bubbleEntries(tester).map((e) => e.text));
      }
      for (final key in ['need_magician', 'need_herbs', 'need_both']) {
        expect(seen, isNot(contains(quest.text(key))), reason: key);
      }
      expect(seen, isNotEmpty);
      await leaveWizard(tester);
    });
  });

  group('the sign pulse', () {
    testQ('stops when the Keeper bubble closes', (tester) async {
      final w = await _world(tester);
      await _pump(tester, w);
      await _nextBubble(tester);
      expect(_pulse('sign_wizard'), findsOneWidget);
      await _dismiss(tester);
      await pumpFor(tester, 400);
      expect(_pulse('sign_wizard'), findsNothing);
      expect(_pulse('sign_yaga'), findsNothing);
      await leaveWizard(tester);
    });

    testQ('stops when a sign is tapped, and the sign still works',
        (tester) async {
      final w = await _world(tester);
      await _pump(tester, w);
      await _nextBubble(tester);
      expect(_pulse('sign_yaga'), findsOneWidget);
      final sign = find.byWidgetPredicate(
          (x) => x is Signpost && x.pointsLeft == true,
          skipOffstage: false);
      await tester.tapAt(tester.getCenter(sign.first));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_pulse('sign_wizard'), findsNothing);
      expect(_pulse('sign_yaga'), findsNothing);
      await leaveWizard(tester);
    });

    testQ('stops after the time limit even while the bubble is open',
        (tester) async {
      final w = await _world(tester,
          play: const PlayClearConfig(signPulseMaxMs: 2000));
      await _pump(tester, w);
      await _nextBubble(tester);
      expect(_pulse('sign_wizard'), findsOneWidget);
      await pumpFor(tester, 1000);
      expect(_pulse('sign_wizard'), findsOneWidget);
      await pumpFor(tester, 1300);
      expect(bubbleEntries(tester), isNotEmpty,
          reason: 'the bubble is still being read');
      expect(_pulse('sign_wizard'), findsNothing);
      expect(_pulse('sign_yaga'), findsNothing);
      await leaveWizard(tester);
    });
  });

  group('the brew by taps gives the result of the drag', () {
    testQ('herbs: tap the card, the cauldron pulses, tap the cauldron',
        (tester) async {
      final w = await _mixing(tester);
      // The card that is next pulses; the cauldron does not yet.
      expect(find.byKey(const Key('brew_pulse_herbal_base')), findsOneWidget);
      expect(_cauldronPulse(), findsNothing);
      await tester.tap(_card('herbal_base'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(_cauldronPulse(), findsOneWidget);
      expect(w.progress.baseAdded, isFalse);
      await tester.tap(find.byKey(BrewLayer.cauldronTapKey));
      await pumpFor(tester, 700);
      expect(w.progress.baseAdded, isTrue);
      expect(_card('herbal_base'), findsNothing);
      expect(find.byKey(BrewLayer.cauldronTapKey), findsNothing);
      await leaveWizard(tester);
    });

    testQ('putting a picked card back, and one picked card at a time',
        (tester) async {
      final w = await _mixing(tester);
      await tester.tap(_card('herbal_base'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(_card('herbal_base'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(BrewLayer.cauldronTapKey), findsNothing,
          reason: 'put back');

      await tester.tap(_card('herbal_base'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(_card('magician_part'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(BrewLayer.cauldronTapKey));
      await pumpFor(tester, 700);
      expect(w.progress.baseAdded, isTrue,
          reason: 'the first card stayed the picked one');
      expect(w.has('magician_part'), isTrue);
      await leaveWizard(tester);
    });

    testQ('a card dropped too early stays picked, as a drag goes back',
        (tester) async {
      final w = await _mixing(tester);
      await tester.tap(_card('magician_part'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(BrewLayer.cauldronTapKey));
      await pumpFor(tester, 400);
      expect(find.byKey(BrewLayer.cauldronTapKey), findsOneWidget,
          reason: 'rejected: the card is still picked');
      expect(w.has('magician_part'), isTrue);
      expect(w.journal.entry('finale_elixir'), isNull);
      await leaveWizard(tester);
    });

    testQ(
        'herbs, three stirs, starlight by taps: the same result as the drag '
        'test (elixir and spoon, items used up, +10 once)', (tester) async {
      final w = await _mixing(tester);
      await tester.tap(_card('herbal_base'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(BrewLayer.cauldronTapKey));
      await pumpFor(tester, 700);
      expect(find.byKey(StirPad.padKey), findsOneWidget);

      for (var i = 1; i <= 3; i++) {
        await tester.tap(find.byKey(StirPad.padKey));
        await pumpFor(tester, 200);
        expect(w.progress.stirs, i);
      }
      expect(find.byKey(StirPad.padKey), findsNothing);

      await tester.tap(_card('magician_part'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(BrewLayer.cauldronTapKey));
      await pumpFor(tester, 300);
      expect(w.journal.entry('finale_elixir')!.points, 10);
      expect(w.journal.score, 10);
      expect(w.has('elixir'), isTrue);
      expect(w.has('flaxseed_oil_spoon'), isTrue);
      expect(w.has('herbal_base'), isFalse);
      expect(w.has('magician_part'), isFalse);
      expect(w.progress.phase, FinalePhase.mixed);
      await leaveWizard(tester);
    });

    testQ('a stroke that moves is a stir attempt, not a tap', (tester) async {
      final w = await _mixing(tester);
      await _drag(tester, _card('herbal_base'), _cauldron(tester));
      await pumpFor(tester, 700);
      expect(w.progress.baseAdded, isTrue, reason: 'the drag still works');
      final c = _cauldron(tester);
      final g = await tester.startGesture(c + const Offset(60, 0));
      for (var d = 10.0; d <= 300; d += 10) {
        await g.moveTo(c +
            Offset(math.cos(d * math.pi / 180), math.sin(d * math.pi / 180)) *
                60);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await pumpFor(tester, 300);
      expect(w.progress.stirs, 0);
      await leaveWizard(tester);
    });
  });

  group('the idle hint in the brew', () {
    testQ('after 6 s without input the hand shows and the helper repeats',
        (tester) async {
      final w = await _mixing(tester);
      final hand = find.byType(HandPointer);
      expect(tester.widget<HandPointer>(hand).visible, isFalse);
      await pumpFor(tester, 5000);
      expect(tester.widget<HandPointer>(hand).visible, isFalse);
      await pumpFor(tester, 1500);
      expect(tester.widget<HandPointer>(hand).visible, isTrue);
      final b = await _nextBubble(tester);
      expect(b.speaker, 'keeper_road');
      expect(b.text, _marker, reason: 'the author has not supplied it yet');
      expect(w.progress.baseAdded, isFalse);

      // Any input hides the hand again.
      await tester.tapAt(const Offset(5, 400));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<HandPointer>(hand).visible, isFalse);
      await leaveWizard(tester);
    });
  });
}
