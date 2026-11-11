// Task 7.3 (R15.4): what a wrong gate does. The real crossroads opens the real
// road screen (seeded so that the coin gives the outcome the test wants); the
// way back, the helper line, the glowing Wizard sign and the shortcut to the
// star space are checked from there.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/game/round_logic.dart';
import 'package:hex_and_herb/game/yaga_trip.dart';
import 'package:hex_and_herb/main.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/screens/wizard_road_screen.dart';
import 'package:hex_and_herb/widgets/crossroads_props.dart';
import 'package:hex_and_herb/widgets/bam_burst.dart';
import 'package:hex_and_herb/widgets/gate_stage.dart';
import 'package:hex_and_herb/widgets/guest_effects.dart';
import 'package:hex_and_herb/widgets/story_bubble.dart';

import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);

const List<String> _crossroadsLines = [
  'The stars winked at you and threw you out! Try again.',
  "Wrong gate, little one! The Wizard's tower plays tricks.",
  'Back so soon? The comets are still laughing!',
];
const List<String> _yagaLines = [
  "Ha! Baba Yaga's spoon is faster than any spell!",
  'You knocked on the wrong door. The Wizard is THAT way!',
];
const String _babaLine =
    "Who let you in?! This is my hut, not the Wizard's tower! Out you go!";

/// The swing picture on screen right now (its file name), or null.
String? _swingFrame(WidgetTester tester) {
  final f = find.byWidgetPredicate((w) =>
      w is Image &&
      w.image is AssetImage &&
      (w.image as AssetImage).assetName.contains('yaga_swing_'));
  if (f.evaluate().isEmpty) return null;
  final name = (tester.widget<Image>(f.first).image as AssetImage).assetName;
  return name.split('/').last;
}

final _navKey = GlobalKey<NavigatorState>();

/// A crossroads whose Wizard route builds the real road screen at the star
/// space, with the Round seeded by [seed].
Widget _crossroadsApp(WizardRig rig, SceneDef scene, int seed) {
  return wizardScopes(
    rig,
    MaterialApp(
      navigatorKey: _navKey,
      navigatorObservers: [rig.routes],
      home: CrossroadsScreen(
        startUnlocked: true,
        scene: scene,
        frameProbe: (_) async => false, // no clip: straight to the route
      ),
      onGenerateRoute: (s) {
        if (s.name == Routes.wizard) {
          return MaterialPageRoute<Object?>(
            settings: s,
            builder: (_) => roadScreen(rig, seed: seed, startAtStarSpace: true),
          );
        }
        return MaterialPageRoute<Object?>(
            settings: s, builder: (_) => const Scaffold());
      },
    ),
  );
}

Finder _sign(bool wizard) => find.byWidgetPredicate(
    (w) => w is Signpost && w.pointsLeft == wizard,
    skipOffstage: false);

Future<void> _tapSign(WidgetTester tester, bool wizard) async {
  await tester.tapAt(tester.getCenter(_sign(wizard).first));
  await tester.pump();
}

/// Opacity of the glow under one sign (0 when it is not lit).
double _glow(WidgetTester tester, bool wizard) {
  final all = find
      .byWidgetPredicate((w) => w is CustomPaint && w.painter is PathGlowPainter,
          skipOffstage: false)
      .evaluate()
      .toList();
  expect(all, hasLength(2));
  all.sort((a, b) => tester
      .getCenter(find.byElementPredicate((x) => x == a))
      .dx
      .compareTo(tester.getCenter(find.byElementPredicate((x) => x == b)).dx));
  final element = wizard ? all.first : all.last;
  final opacity = find.ancestor(
      of: find.byElementPredicate((x) => x == element),
      matching: find.byType(Opacity));
  return tester.widget<Opacity>(opacity.first).opacity;
}

Future<SceneDef> _scene(WidgetTester tester) async => (await tester.runAsync(
    () => SceneDef.load('assets/data/scenes/crossroads.json')))!;

/// Crossroads -> Wizard sign -> star space with a running Round.
Future<void> _toStarSpace(WidgetTester tester) async {
  await pumpFor(tester, 500);
  await _tapSign(tester, true);
  await pumpFor(tester, 3500); // the light path, then the road opens
  expect(find.byType(WizardRoadScreen), findsOneWidget);
  await pumpUntil(
      tester,
      () =>
          find.byType(GateStage).evaluate().isNotEmpty &&
          tester.widget<GateStage>(find.byType(GateStage)).round.phase ==
              GatePhase.running,
      6000,
      step: 50);
}

RoundLogic _round(WidgetTester tester) =>
    tester.widget<GateStage>(find.byType(GateStage)).round;

/// Holds a wrong gate for the whole hold time.
Future<void> _holdWrongGate(WidgetTester tester) async {
  final round = _round(tester);
  final wrong = Gate.values.firstWhere((g) => g != round.rightGate);
  final g = await tester.startGesture(
      tester.getCenter(find.byKey(GateStage.hitKey(wrong.index))));
  await pumpFor(tester, 2300, step: 50);
  await g.up();
  await tester.pump();
}

/// The helper's bubble at the crossroads (null when none).
BubbleEntry? _helperBubble(WidgetTester tester) {
  for (final b in bubbleEntries(tester)) {
    if (b.speaker == 'dragon_road' || b.speaker == 'keeper_road') return b;
  }
  return null;
}

/// Everything the flow promises once the player is back at the crossroads.
Future<void> _checkReturn(
    WidgetTester tester, WizardRig rig, List<String> lines) async {
  await pumpUntil(tester, () => _helperBubble(tester) != null, 6000, step: 100);
  final bubble = _helperBubble(tester);
  expect(bubble, isNotNull, reason: 'a helper teases the player');
  expect(bubbleEntries(tester), hasLength(1));
  expect(lines, contains(bubble!.text));

  // Nothing of the flow is left on the stack; the sign is dark and dead.
  expect(_navKey.currentState!.canPop(), isFalse);
  expect(find.byType(WizardRoadScreen), findsNothing);
  expect(_glow(tester, true), 0.0);
  await _tapSign(tester, true);
  await pumpFor(tester, 400);
  expect(rig.routes.names.where((n) => n == Routes.wizard), hasLength(1),
      reason: 'the sign does nothing while the helper talks');
  expect(_glow(tester, true), 0.0);

  // After the bubble the Wizard sign glows (and keeps glowing).
  await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
  await pumpFor(tester, 1000);
  expect(_glow(tester, true), greaterThan(0.0));
  expect(_glow(tester, false), 0.0);
  await pumpFor(tester, 2000);
  expect(_glow(tester, true), greaterThan(0.0));

  // A tap opens the star space directly (no clip, no tower).
  await _tapSign(tester, true);
  await pumpFor(tester, 1200);
  expect(rig.routes.names.where((n) => n == Routes.wizard), hasLength(2));
  final args = rig.routes.args[rig.routes.names.lastIndexOf(Routes.wizard)];
  expect(args, isA<WizardRoadArgs>());
  expect((args! as WizardRoadArgs).startAtStarSpace, isTrue);
  await pumpUntil(tester, () => find.byType(GateStage).evaluate().isNotEmpty, 3000);
  expect(find.byType(GateStage), findsOneWidget);
  expect(find.byKey(const Key('wizard_tower')), findsNothing);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'a wrong gate with the Yaga outcome: hut, Baba Yaga, kick, crossroads, '
      'helper line, glowing Wizard sign, shortcut to the star space',
      (tester) async {
    final rig = await makeWizardRig(tester, _laptop, points: 5);
    final scene = await _scene(tester);
    final seed = seedFor(Gate.moon, GateOutcome.yaga);
    await tester.pumpWidget(_crossroadsApp(rig, scene, seed));
    await _toStarSpace(tester);
    expect(_round(tester).rightGate, Gate.moon);

    await _holdWrongGate(tester);
    expect(rig.ledger.score, 4);
    expect(rig.ledger.taken, [1]);
    expect(rig.soundCount('spell_wrong'), 1);

    // The hut and Baba Yaga's line; the kick runs once; then we leave.
    await pumpUntil(
        tester, () => find.byKey(const Key('wizard_yaga_kick')).evaluate().isNotEmpty, 5000);
    expect(find.byKey(const Key('wizard_yaga_kick')), findsOneWidget);
    String? babaSpeaker;
    String? babaText;
    final frames = <String>[];
    var burstSeen = false;
    var bamBeforeBurst = 0;
    await tapThroughUntil(tester, () {
      final b = bubbleEntries(tester);
      if (b.isNotEmpty && b.first.speaker == 'yaga') {
        babaSpeaker = b.first.speaker;
        babaText = b.first.text;
      }
      final frame = _swingFrame(tester);
      if (frame != null && (frames.isEmpty || frames.last != frame)) {
        frames.add(frame);
      }
      if (!burstSeen && find.byType(BamBurst).evaluate().isNotEmpty) {
        burstSeen = true;
        bamBeforeBurst = rig.soundCount('bam');
      }
      return find.byType(WizardRoadScreen).evaluate().isEmpty;
    }, maxSteps: 400);
    expect(babaSpeaker, 'yaga');
    expect(babaText, _babaLine);
    expect(rig.soundCount('creak'), 1);

    // She starts on the first swing frame, the frames play on and the last
    // one (37) is where the burst and the sound come.
    expect(frames.first, 'yaga_swing_01.webp');
    expect(frames.last, 'yaga_swing_37.webp');
    expect(frames.length, greaterThan(5), reason: 'the swing is animated');
    expect(burstSeen, isTrue, reason: 'the BAM burst popped');
    expect(rig.soundCount('bam'), 1, reason: 'the hit sounds once');
    expect(bamBeforeBurst, lessThanOrEqualTo(1));
    expect(rig.soundCount('hut_stomp'), 0, reason: 'the stomp is gone');
    expect(rig.ledger.score, 4, reason: 'the hit costs nothing more');

    await _checkReturn(tester, rig, _yagaLines);
    expect(rig.ledger.score, 4);
    await leaveWizard(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets(
      'a wrong gate with the crossroads outcome: one helper bubble with one of '
      'the three lines, then the sign glows and opens the star space',
      (tester) async {
    final rig = await makeWizardRig(tester, _laptop, points: 5);
    final scene = await _scene(tester);
    final seed = seedFor(Gate.comet, GateOutcome.crossroads);
    await tester.pumpWidget(_crossroadsApp(rig, scene, seed));
    await _toStarSpace(tester);
    expect(_round(tester).rightGate, Gate.comet);

    await _holdWrongGate(tester);
    await pumpUntil(
        tester, () => find.byType(WizardRoadScreen).evaluate().isEmpty, 6000);
    expect(find.byKey(const Key('wizard_yaga_kick')), findsNothing,
        reason: 'no hut on this outcome');
    expect(rig.ledger.score, 4);

    await _checkReturn(tester, rig, _crossroadsLines);
    expect(rig.ledger.score, 4);
    await leaveWizard(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets(
      'after Baba Yaga the next wrong gate goes to the crossroads, even when '
      'the coin would give the hut', (tester) async {
    final rig = await makeWizardRig(tester, _laptop, points: 5);
    final scene = await _scene(tester);
    YagaTrip.instance.markYagaVisited();
    final seed = seedFor(Gate.moon, GateOutcome.yaga);
    await tester.pumpWidget(_crossroadsApp(rig, scene, seed));
    await _toStarSpace(tester);

    await _holdWrongGate(tester);
    await pumpUntil(
        tester, () => find.byType(WizardRoadScreen).evaluate().isEmpty, 6000);
    expect(find.byKey(const Key('wizard_yaga_kick')), findsNothing,
        reason: 'the hut already happened on this trip');
    expect(find.byType(CrossroadsScreen), findsOneWidget);
    await leaveWizard(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('a wrong gate at 0 points stays at 0 and still runs the outcome',
      (tester) async {
    final rig = await makeWizardRig(tester, _laptop, points: 0);
    final scene = await _scene(tester);
    final seed = seedFor(Gate.star, GateOutcome.crossroads);
    await tester.pumpWidget(_crossroadsApp(rig, scene, seed));
    await _toStarSpace(tester);

    await _holdWrongGate(tester);
    await pumpUntil(
        tester, () => find.byType(WizardRoadScreen).evaluate().isEmpty, 6000);
    expect(rig.ledger.score, 0);
    expect(rig.ledger.taken, isEmpty);
    expect(find.byType(CrossroadsScreen), findsOneWidget);
    await pumpUntil(tester, () => _helperBubble(tester) != null, 6000);
    expect(_helperBubble(tester), isNotNull);
    await leaveWizard(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('the seeds really force the outcome the tests ask for', () {
    for (final o in GateOutcome.values) {
      for (final g in Gate.values) {
        final r = Random(seedFor(g, o));
        expect(Gate.values[r.nextInt(3)], g);
        expect(r.nextBool() ? GateOutcome.yaga : GateOutcome.crossroads, o);
      }
    }
  });
}
