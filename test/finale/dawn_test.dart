// The ending: after the finished book closes, the crossroads is empty with
// a warm tint and a Play again button; the button forgets everything and
// opens the title screen.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/data/guest_data.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/widgets/ambient_life.dart';
import 'package:hex_and_herb/widgets/finale/brew_layer.dart';
import 'package:hex_and_herb/widgets/finale/dawn_overlay.dart';
import 'package:hex_and_herb/widgets/finale/recipes_tab.dart';
import 'package:hex_and_herb/widgets/guest_stage.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';

import '../helpers/quiet_fonts.dart';
import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);

BrewConfig _brewCfg() => BrewConfig.fromJson(Map<String, dynamic>.from(
    (jsonDecode(File('assets/data/finale_brew.json').readAsStringSync())
        as Map)['vodyanoy'] as Map));

Future<void> _pumpDawnScreen(WidgetTester tester) async {
  // Read the finale data in real time first (an earlier test's cached read
  // would not be delivered inside this test's fake clock).
  await tester.runAsync(() async {
    await BrewConfig.load('vodyanoy');
    await QuestDef.load('vodyanoy');
    await FinaleProgress.instance.load();
    // The finale comes after the Water Spirit's task: the book knows the
    // recipe.
    await JournalState.instance.load();
    JournalState.instance.open('guest_vodyanoy');
  });
  final rig = await makeWizardRig(tester, _laptop);
  final scene = (await tester
      .runAsync(() => SceneDef.load('assets/data/scenes/crossroads.json')))!;
  await tester.runAsync(() => GuestData.instance.load());
  // The shared progress says the finale was reached.
  FinaleProgress.instance.advance(FinalePhase.finale);
  await tester.pumpWidget(wizardScopes(
    rig,
    MaterialApp(
      initialRoute: '/start',
      onGenerateRoute: (s) => MaterialPageRoute<void>(
        settings: s,
        builder: (_) => s.name == '/'
            ? const Scaffold(body: Text('TITLE SCREEN'))
            : CrossroadsScreen(
                startUnlocked: true,
                scene: scene,
                frameProbe: (_) async => false,
                brewConfig: _brewCfg(),
                openFinaleBook: true,
              ),
      ),
    ),
  ));
  // The book loads its data from the bundle (real time).
  for (var i = 0; i < 40; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 100));
    if (find.byType(RecipesTab).evaluate().isNotEmpty) break;
  }
  await tester.pump(const Duration(seconds: 2));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets(
      'the book opens on Recipes; closing it brings the dawn',
      (tester) => quietFonts(() async {
            await _pumpDawnScreen(tester);
            expect(find.byType(RecipesTab), findsOneWidget);
            expect(find.byKey(PlayAgainButton.buttonKey), findsNothing,
                reason: 'not before the book is closed');

            await tester.tap(find.byIcon(Icons.close));
            await tester.pump();
            // The button is there within a second.
            await tester.pump(const Duration(milliseconds: 900));
            expect(find.byType(RecipesTab), findsNothing);
            final button = find.byKey(PlayAgainButton.buttonKey);
            expect(button, findsOneWidget);
            expect(find.text('Play again'), findsOneWidget);
            expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
            expect(tester.getSize(button).width, greaterThanOrEqualTo(56));
            // At the top, just under the top bar; nothing at the bottom.
            expect(tester.getTopLeft(button).dy,
                greaterThanOrEqualTo(TopBar.barHeight));
            expect(tester.getTopLeft(button).dy, lessThan(_laptop.height / 4));

            // The stage is empty: no characters, guest, cauldron or ambient life.
            expect(find.byType(GuestStage), findsNothing);
            expect(find.byType(BrewLayer), findsNothing);
            expect(find.byType(AmbientLife), findsNothing);
            expect(find.byKey(DawnOverlay.tintKey), findsOneWidget);
            await leaveWizard(tester);
          }));
}
