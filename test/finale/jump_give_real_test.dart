// The "Vodyanoy: give" jump with the shared game state (no injected stores):
// the crossroads opens the window with the spoon and the glass.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/guest_data.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/game/finale/finale_debug.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/widgets/finale/give_layer.dart';

import '../helpers/quiet_fonts.dart';
import '../helpers/wizard_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets(
      'give jump: the shared state starts the give step',
      (tester) => quietFonts(() async {
            final rig = await makeWizardRig(tester, const Size(1280, 800));
            final scene = (await tester.runAsync(
                () => SceneDef.load('assets/data/scenes/crossroads.json')))!;
            await tester.runAsync(() async {
              await GuestData.instance.load();
              await FinaleDebug().prepareGive();
            });
            await tester.pumpWidget(wizardScopes(
              rig,
              MaterialApp(
                home: CrossroadsScreen(
                  scene: scene,
                  frameProbe: (_) async => false,
                ),
              ),
            ));
            for (var i = 0; i < 160; i++) {
              if (find.byKey(GiveLayer.glassKey).evaluate().isNotEmpty) break;
              await tester.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 20)));
              await tester.pump(const Duration(milliseconds: 100));
            }
            expect(find.byKey(GiveLayer.spoonKey), findsOneWidget);
            expect(find.byKey(GiveLayer.glassKey), findsOneWidget);
            await leaveWizard(tester);
          }));
}
