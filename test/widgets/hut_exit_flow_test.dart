// Leaving Baba Yaga's hut and the Wizard's laboratory through their doors:
// the real crossroads opens the real screen, the question appears, Yes goes
// back to the crossroads with everything kept, Stay stays. After the herbal
// base a helper says one line at the crossroads.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/data/yaga_kitchen_config.dart';
import 'package:hex_and_herb/game/hut_hit.dart';
import 'package:hex_and_herb/game/hut_steps.dart';
import 'package:hex_and_herb/main.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/screens/yaga_hut_screen.dart';
import 'package:hex_and_herb/widgets/crossroads_props.dart';
import 'package:hex_and_herb/widgets/exit_question.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/road_rig.dart' show prepareRoad;
import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);
const String _line = 'The hut smells of herbs on you. Now the Wizard!';

Finder _sign(bool wizard) => find.byWidgetPredicate(
    (w) => w is Signpost && w.pointsLeft == wizard,
    skipOffstage: false);

Future<void> _tapSign(WidgetTester tester, bool wizard) async {
  await tester.tapAt(tester.getCenter(_sign(wizard).first));
  await tester.pump();
}

Future<void> _leaveHutThroughDoor(WidgetTester tester, HutSteps steps,
    YagaKitchenConfig kc) async {
  // Look at the left of the room, where the door is: drag until the door
  // is on the screen (as many drags as a player would need).
  late PictureMap map;
  for (var i = 0; i < 4; i++) {
    // Start low in the room, away from the speech bubbles.
    await tester.dragFrom(const Offset(200, 740), const Offset(700, 0));
    await pumpFor(tester, 300);
    final image = tester.widget<Image>(find.byKey(const Key('hut_picture')));
    map = PictureMap(
        _laptop, image.alignment.resolve(TextDirection.ltr), kc.picture);
    if (map.toScreen(kc.door.center).dx > 20) break;
  }
  await tester.tapAt(map.toScreen(kc.door.center));
  await pumpFor(tester, 300);
  expect(find.byKey(ExitQuestion.questionKey), findsOneWidget);
  await tester.tap(find.byKey(ExitQuestion.yesKey));
  await pumpFor(tester, 1500);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final withBase in [true, false]) {
    testWidgets(
        withBase
            ? 'leaving the hut with the base: a helper says the line, then '
                'the Wizard sign works'
            : 'leaving the hut without the base: no line, the signs work',
        (tester) async {
      final rig = await makeWizardRig(tester, _laptop, points: 5);
      final road = await prepareRoad(tester);
      final kc = kitchenConfig();
      final ledger = MemoryKitchenLedger(5);
      final steps = HutSteps(kc.hunt, ledger)..markIntroSeen();
      if (withBase) {
        for (final id in ['thyme', 'marjoram', 'rosemary']) {
          steps.tapBundle(id);
        }
        for (var i = 0; i < kc.hunt.grindSteps; i++) {
          steps.grind();
        }
      } else {
        steps.tapBundle('thyme');
      }
      final scene = (await tester.runAsync(
          () => SceneDef.load('assets/data/scenes/crossroads.json')))!;
      await tester.pumpWidget(wizardScopes(
        rig,
        MaterialApp(
          navigatorObservers: [rig.routes],
          home: CrossroadsScreen(
            startUnlocked: true,
            scene: scene,
            frameProbe: (_) async => false,
          ),
          onGenerateRoute: (s) {
            if (s.name == Routes.yaga) {
              return MaterialPageRoute<Object?>(
                settings: s,
                builder: (_) => YagaHutScreen(
                    config: road, kitchen: kc, steps: steps, random: Random(1)),
              );
            }
            return MaterialPageRoute<Object?>(
                settings: s, builder: (_) => const Scaffold());
          },
        ),
      ));
      await pumpFor(tester, 500);
      await _tapSign(tester, false);
      await pumpFor(tester, 3500);
      expect(find.byType(YagaHutScreen), findsOneWidget);

      await _leaveHutThroughDoor(tester, steps, kc);
      expect(find.byType(YagaHutScreen), findsNothing);
      expect(find.byType(CrossroadsScreen), findsOneWidget);
      expect(steps.found.contains('thyme') || steps.step == HutStep.done, isTrue,
          reason: 'progress is kept');

      if (withBase) {
        await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 8000,
            step: 100);
        final b = bubbleEntries(tester).single;
        expect(b.text, _line);
        expect(['dragon_road', 'keeper_road'], contains(b.speaker));
        // While the helper talks the signs do nothing.
        await _tapSign(tester, true);
        await pumpFor(tester, 300);
        expect(rig.routes.names.where((n) => n == Routes.wizard), isEmpty);
        await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
      } else {
        await pumpFor(tester, 3000);
        expect(bubbleEntries(tester), isEmpty);
      }
      // The signs work as usual (no shortcut).
      await pumpFor(tester, 800);
      await _tapSign(tester, true);
      await pumpFor(tester, 3500);
      expect(rig.routes.names, contains(Routes.wizard));
      await leaveWizard(tester);
    }, timeout: const Timeout(Duration(minutes: 3)));
  }

  testWidgets('the laboratory has a door button: Stay stays, Yes goes back',
      (tester) async {
    final rig = await makeWizardRig(tester, _laptop);
    final popped = <Object?>[];
    await tester.pumpWidget(wizardApp(
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const Key('open_lab'),
            onPressed: () async => popped.add(await Navigator.of(context)
                .push<Object?>(MaterialPageRoute<Object?>(
                    builder: (_) => WizardLabScreen(
                        config: rig.cfg, random: Random(1))))),
            child: const Text('open'),
          ),
        ),
      ),
      rig,
    ));
    await tester.tap(find.byKey(const Key('open_lab')));
    await pumpFor(tester, 2000);
    expect(find.byType(WizardLabScreen), findsOneWidget);
    expect(find.byKey(ExitDoorButton.buttonKey), findsOneWidget);
    expect(tester.getSize(find.byKey(ExitDoorButton.buttonKey)).shortestSide,
        greaterThanOrEqualTo(44));

    await tester.tap(find.byKey(ExitDoorButton.buttonKey));
    await pumpFor(tester, 300);
    expect(find.byKey(ExitQuestion.questionKey), findsOneWidget);
    expect(allText(tester), contains('Back to the crossroads?'));
    await tester.tap(find.byKey(ExitQuestion.stayKey));
    await pumpFor(tester, 300);
    expect(find.byKey(ExitQuestion.questionKey), findsNothing);
    expect(find.byType(WizardLabScreen), findsOneWidget);

    await tester.tap(find.byKey(ExitDoorButton.buttonKey));
    await pumpFor(tester, 300);
    await tester.tap(find.byKey(ExitQuestion.yesKey));
    await pumpFor(tester, 1500);
    expect(find.byType(WizardLabScreen), findsNothing);
    expect(popped, hasLength(1));
    await leaveWizard(tester);
  });
}
