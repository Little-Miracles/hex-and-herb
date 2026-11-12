// The score counter in the top bar: one source of truth (JournalState), the
// "+N / -N" flies to it, and it is on every game screen.
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/widgets/book_button.dart';
import 'package:hex_and_herb/widgets/score_counter.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';

import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);
const Size _phone = Size(360, 640);

String _shown(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(ScoreCounter.textKey)).data!;

/// Lets the flight end and the number tick (the tick starts on the frame
/// after the landing).
Future<void> _settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 3500));
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 700));
}

Future<WizardRig> _pumpBar(WidgetTester tester, Size size) async {
  final rig = await makeWizardRig(tester, size);
  await tester.pumpWidget(wizardApp(
      const Scaffold(
          body: Stack(children: [TopBar(bookButton: BookButton())])),
      rig));
  await tester.pump(const Duration(milliseconds: 100));
  return rig;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in const [_laptop, _phone]) {
    testWidgets('the counter sits in the bar, left of the book, at '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await _pumpBar(tester, size);
      final counter = tester.getRect(find.byKey(ScoreCounter.counterKey));
      final book = tester.getRect(find.byType(BookButton));
      expect(counter.right, lessThanOrEqualTo(book.left));
      expect(counter.top, greaterThanOrEqualTo(0));
      expect(counter.bottom, lessThanOrEqualTo(TopBar.barHeight + 1));
      expect(counter.right, lessThanOrEqualTo(size.width));
      expect(_shown(tester), '${JournalState.instance.score}');
      await leaveWizard(tester);
    });
  }

  testWidgets('points fly to the counter, which then ticks to the total',
      (tester) async {
    await _pumpBar(tester, _laptop);
    final before = JournalState.instance.score;
    JournalState.instance.record('score_test_gain_a', text: 't', points: 7);
    await tester.pump(const Duration(milliseconds: 300));
    // The number is on its way: the counter still shows the old total.
    expect(find.text('+7'), findsOneWidget);
    expect(_shown(tester), '$before');
    await _settle(tester);
    expect(find.text('+7'), findsNothing);
    expect(_shown(tester), '${before + 7}');
    expect(JournalState.instance.score, before + 7);

    JournalState.instance.deduct(1);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('-1'), findsOneWidget);
    await _settle(tester);
    expect(_shown(tester), '${before + 6}');
    await leaveWizard(tester);
  });

  testWidgets('works with the sound off', (tester) async {
    final rig = await makeWizardRig(tester, _laptop, soundOn: false);
    await tester.pumpWidget(wizardApp(
        const Scaffold(
            body: Stack(children: [TopBar(bookButton: BookButton())])),
        rig));
    final before = JournalState.instance.score;
    JournalState.instance.record('score_test_gain_b', text: 't', points: 3);
    await _settle(tester);
    expect(_shown(tester), '${before + 3}');
    await leaveWizard(tester);
  });

  // Property: after any sequence of events the counter equals the journal.
  testWidgets('P the counter equals the JournalState score after any events',
      (tester) async {
    await _pumpBar(tester, _laptop);
    for (var i = 0; i < 12; i++) {
      final r = Random(42 + i);
      for (var k = 0; k < 1 + r.nextInt(6); k++) {
        switch (r.nextInt(4)) {
          case 0:
            JournalState.instance.record('score_prop_${i}_$k',
                text: 't', points: 1 + r.nextInt(9));
          case 1:
            JournalState.instance.record('score_prop_neg_${i}_$k',
                text: 't', points: -(1 + r.nextInt(4)));
          case 2:
            JournalState.instance.deduct(1 + r.nextInt(3));
          default:
            await tester.pump(Duration(milliseconds: r.nextInt(900)));
        }
      }
      await _settle(tester);
      expect(_shown(tester), '${JournalState.instance.score}',
          reason: 'iteration $i (seed ${42 + i})');
    }
    await leaveWizard(tester);
  });

  testWidgets('the counter is on the Wizard road screen', (tester) async {
    await pumpWizard(tester, _laptop);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(ScoreCounter.counterKey), findsOneWidget);
    await leaveWizard(tester);
  });

  // Every game screen builds its bar with the book button, which brings the
  // counter. A screen that forgets it would fail here.
  test('every game screen builds a TopBar with the book button', () {
    const screens = [
      'crossroads_screen.dart',
      'intro_screen.dart',
      'wizard_lab_screen.dart',
      'wizard_road_screen.dart',
      'yaga_hut_screen.dart',
      'yaga_road_screen.dart',
      'academy_screen.dart',
    ];
    for (final f in screens) {
      final src = File('lib/screens/$f').readAsStringSync();
      expect(src.contains('TopBar('), isTrue, reason: f);
      expect(src.contains('BookButton('), isTrue, reason: f);
    }
  });
}
