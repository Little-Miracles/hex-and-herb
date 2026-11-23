// Play again: the button forgets everything and opens the title screen.
// (Own file: the test reads shared singletons that need a fresh isolate.)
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
import 'package:hex_and_herb/widgets/book_overlay.dart';
import 'package:hex_and_herb/widgets/finale/dawn_overlay.dart';
import 'package:hex_and_herb/widgets/finale/recipes_tab.dart';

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
      'Play again forgets everything and shows the title',
      (tester) => quietFonts(() async {
            await _pumpDawnScreen(tester);
            await tester.tap(find.byIcon(Icons.close));
            await tester.pump(const Duration(seconds: 2));
            expect(BookOverlay.isOpen, isFalse);

            await tester.tap(find.byKey(PlayAgainButton.buttonKey));
            for (var i = 0; i < 40; i++) {
              await tester.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 50)));
              await tester.pump(const Duration(milliseconds: 100));
              if (find.text('TITLE SCREEN').evaluate().isNotEmpty) break;
            }
            await tester.pump(const Duration(seconds: 1));
            expect(find.text('TITLE SCREEN'), findsOneWidget);
            expect(find.byType(CrossroadsScreen), findsNothing);
            expect(FinaleProgress.instance.phase, FinalePhase.none);
            expect(JournalState.instance.score, 0);
            await leaveWizard(tester);
          }));
}
