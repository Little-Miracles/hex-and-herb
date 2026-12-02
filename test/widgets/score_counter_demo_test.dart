// A replay of the demo (2 Dec): the stars still count but buy nothing, so
// the number is grey with "demo" above it; the first run keeps the gold.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/academy_texts.dart';
import 'package:hex_and_herb/data/replay_mode.dart';
import 'package:hex_and_herb/theme.dart';
import 'package:hex_and_herb/widgets/book_button.dart';
import 'package:hex_and_herb/widgets/score_counter.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';

import '../helpers/wizard_rig.dart';

Color? _numberColor(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(ScoreCounter.textKey)).style?.color;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => ReplayMode.on.value = false);

  for (final size in const [Size(1280, 800), Size(360, 640)]) {
    testWidgets(
        'replay: grey number and "demo"; first run: gold, no label '
        '(${size.width.toInt()}x${size.height.toInt()})', (tester) async {
      final rig = await makeWizardRig(tester, size);
      await tester.pumpWidget(wizardApp(
          const Scaffold(
              body: Stack(children: [TopBar(bookButton: BookButton())])),
          rig));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(ScoreCounter.demoKey), findsNothing);
      expect(_numberColor(tester), isNot(HexColors.silverMid));

      ReplayMode.on.value = true;
      await tester.pump();
      expect(find.byKey(ScoreCounter.demoKey), findsOneWidget);
      expect(_numberColor(tester), HexColors.silverMid);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  test('the Academy scroll ends with the replay rules only in a replay',
      () async {
    AcademyTexts.instance.resetForTesting();
    await AcademyTexts.instance.load();
    const note = 'This is a replay of the demo.';
    expect(AcademyTexts.instance.scrollText, isNot(contains(note)));
    ReplayMode.on.value = true;
    expect(AcademyTexts.instance.scrollText, contains(note));
  });
}
