// Task 7.7 (requirements 1.10, 14.2): a missing or broken wizard_road.json
// sends the road back to the previous route within 2 s without a scene and
// without touching the saved score; the laboratory stays a dark room with the
// Top_Bar.
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/screens/wizard_road_screen.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';
import '../helpers/wizard_rig.dart';

const String _asset = 'assets/data/scenes/wizard_road.json';

/// Makes the config asset unreadable ([body] null = missing) and forgets the
/// config that was read before. Everything is restored when the test ends.
void _breakConfig(WidgetTester tester, String? body) {
  final saved = WizardRoadConfig.lastGood;
  WizardRoadConfig.lastGood = null;
  rootBundle.evict(_asset);
  tester.binding.defaultBinaryMessenger.setMockMessageHandler('flutter/assets',
      (ByteData? message) async {
    final key = utf8.decode(message!.buffer.asUint8List());
    if (body != null && key == _asset) {
      return ByteData.sublistView(Uint8List.fromList(utf8.encode(body)));
    }
    return null;
  });
  addTearDown(() {
    tester.binding.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null);
    rootBundle.evict(_asset);
    WizardRoadConfig.lastGood = saved;
  });
}

Future<WizardRig> _rigWithoutConfig(WidgetTester tester, String? body) async {
  final rig = await makeWizardRig(tester, const Size(1280, 800));
  _breakConfig(tester, body);
  return rig;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final entry in <String, String?>{
    'missing': null,
    'broken': '{ this is not json',
  }.entries) {
    testWidgets('a ${entry.key} config sends the road back within 2 s',
        (tester) async {
      final rig = await _rigWithoutConfig(tester, entry.value);
      final scoreBefore = JournalState.instance.score;
      await tester.pumpWidget(wizardApp(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const Key('open_road'),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const WizardRoadScreen())),
              child: const Text('open'),
            ),
          ),
        ),
        rig,
      ));
      await tester.tap(find.byKey(const Key('open_road')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(WizardRoadScreen), findsOneWidget);
      // No scene: no gate windows, no tower cards, no picture of the tower.
      expect(gateWindows(), findsNothing);
      expect(
          find.byWidgetPredicate((w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName.contains('road')),
          findsNothing);

      await pumpFor(tester, 2000);
      expect(find.byType(WizardRoadScreen), findsNothing);
      expect(find.byKey(const Key('open_road')), findsOneWidget);
      expect(JournalState.instance.score, scoreBefore);
      await leaveWizard(tester);
    });
  }

  testWidgets('the laboratory without a config is a dark room with the Top_Bar',
      (tester) async {
    final rig = await _rigWithoutConfig(tester, null);
    await tester.pumpWidget(wizardApp(const WizardLabScreen(), rig));
    await pumpFor(tester, 1000);

    expect(tester.takeException(), isNull);
    expect(find.byType(WizardLabScreen), findsOneWidget);
    expect(find.byType(TopBar), findsOneWidget);
    expect(find.byKey(const Key('lab_picture')), findsNothing);
    expect(bubbleEntries(tester), isEmpty);
    await leaveWizard(tester);
  });
}
