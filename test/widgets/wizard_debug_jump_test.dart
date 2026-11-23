// Task 7.6 (requirement 1.11): the two debug icons on the title screen open
// the star space of the Wizard's road and the Wizard's laboratory.
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/main.dart' show Routes;
import 'package:hex_and_herb/screens/title_screen.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/screens/wizard_road_screen.dart';
import '../helpers/wizard_rig.dart';

/// The title screen with the real Wizard screens behind the two routes.
Future<WizardRig> _pumpTitle(WidgetTester tester) async {
  final rig = await makeWizardRig(tester, const Size(1280, 800));
  await tester.pumpWidget(wizardScopes(
    rig,
    MaterialApp(
      navigatorObservers: [rig.routes],
      home: const TitleScreen(),
      onGenerateRoute: (s) {
        if (s.name == Routes.wizard) {
          final a = s.arguments;
          return MaterialPageRoute<dynamic>(
            settings: s,
            builder: (_) => WizardRoadScreen(
              args: a is WizardRoadArgs ? a : null,
              config: rig.cfg,
              random: Random(3),
              sfx: wizardSfx(rig),
              ledger: rig.ledger,
            ),
          );
        }
        if (s.name == Routes.wizardLab) {
          return MaterialPageRoute<dynamic>(
            settings: s,
            builder: (_) =>
                WizardLabScreen(config: rig.cfg, random: Random(1)),
          );
        }
        return null;
      },
    ),
  ));
  // The title screen loads dialogue and precaches an image first.
  final key = find.byKey(const ValueKey('debug_jump_wizard_road'));
  for (var i = 0; i < 50 && key.evaluate().isEmpty; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  return rig;
}

void main() {
  // The full debug row (only three jumps show by default, 23 Nov).
  TitleScreen.allDebugJumps = true;
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('debug_jump_wizard_road opens the star space', (tester) async {
    final rig = await _pumpTitle(tester);
    expect(find.byKey(const ValueKey('debug_jump_wizard_road')),
        findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('debug_jump_wizard_road')));
    await tester.pump();

    expect(rig.routes.names.last, Routes.wizard);
    final args = rig.routes.args.last;
    expect(args, isA<WizardRoadArgs>());
    expect((args as WizardRoadArgs).startAtStarSpace, isTrue);

    await pumpUntil(tester, () => gateWindows().evaluate().length == 3, 6000);
    expect(gateWindows(), findsNWidgets(3));
    await leaveWizard(tester);
  });

  testWidgets('debug_jump_wizard_yaga goes straight to the hut and the hit',
      (tester) async {
    final rig = await _pumpTitle(tester);
    expect(find.byKey(const ValueKey('debug_jump_wizard_yaga')),
        findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('debug_jump_wizard_yaga')));
    await tester.pump();

    expect(rig.routes.names.last, Routes.wizard);
    final args = rig.routes.args.last as WizardRoadArgs;
    expect(args.startAtYaga, isTrue);
    expect(args.startAtStarSpace, isFalse);

    // No gate: the hut, Baba Yaga and her bubble come by themselves.
    await pumpUntil(
        tester,
        () => find.byKey(const Key('wizard_yaga_kick')).evaluate().isNotEmpty,
        3000);
    expect(find.byKey(const Key('wizard_yaga_kick')), findsOneWidget);
    expect(gateWindows(), findsNothing);
    await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 6000);
    expect(bubbleEntries(tester).first.speaker, 'yaga');
    expect(rig.ledger.taken, isEmpty, reason: 'no point was lost');
    await leaveWizard(tester);
  });

  testWidgets('debug_jump_wizard_lab opens the laboratory', (tester) async {
    final rig = await _pumpTitle(tester);
    expect(
        find.byKey(const ValueKey('debug_jump_wizard_lab')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('debug_jump_wizard_lab')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(rig.routes.names.last, Routes.wizardLab);
    expect(find.byType(WizardLabScreen), findsOneWidget);
    expect(find.byKey(const Key('lab_picture')), findsOneWidget);
    await leaveWizard(tester);
  });
}
