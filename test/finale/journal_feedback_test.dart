// The journal feedback layer: reasons on awards, the float, the progress
// chip, the completion banner, the gold seal and the journal page rows.
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart' as w;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/widgets/finale/completion_banner.dart';
import 'package:hex_and_herb/widgets/finale/gold_seal.dart';
import 'package:hex_and_herb/widgets/finale/progress_chip.dart';
import 'package:hex_and_herb/widgets/journal_page.dart';
import 'package:hex_and_herb/widgets/points_float.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/quiet_fonts.dart';

const _defs = [
  JournalEntryDef(id: 'walk', text: 'Walked', points: [10]),
  JournalEntryDef(
      id: 'task_a', text: 'Task: do a', doneText: 'Did a', points: [20]),
  JournalEntryDef(id: 'task_zero', text: 'Task: zero', points: []),
];

Widget _app(Widget child) => LanguageScope(
      notifier: LanguageState(),
      child: MaterialApp(home: Scaffold(body: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('signedText', () {
    test('examples from the requirements', () {
      expect(signedText(const PointsAward(1, 5, text: 'Herb found: Thyme')),
          '+5 \u00B7 Herb found: Thyme');
      expect(signedText(const PointsAward(2, -1, text: 'Not this one: Dill')),
          '\u22121 \u00B7 Not this one: Dill');
      expect(signedText(const PointsAward(3, 20, text: 'Herbal base ready')),
          '+20 \u00B7 Herbal base ready');
    });

    test('a new task reads New task: and the text', () {
      expect(
          signedText(const PointsAward(4, 0,
              text: 'Task: do a', kind: AwardKind.newTask)),
          'New task: Task: do a');
    });

    test('the old two-argument award still works', () {
      const a = PointsAward(7, 3);
      expect(a.shown, 3);
      expect(a.text, '');
      expect(a.kind, AwardKind.points);
      expect(signedText(a), '+3');
    });
  });

  group('JournalState awards', () {
    test('an event carries its reason; a repeat shows no second float', () {
      final j = JournalState.fromDefs(_defs);
      j.record('e1', text: 'Found: Lemon', points: 5);
      final first = j.lastAward.value!;
      expect(first.text, 'Found: Lemon');
      expect(first.points, 5);
      expect(j.record('e1', text: 'Found: Lemon', points: 5), isFalse);
      expect(identical(j.lastAward.value, first), isTrue);
    });

    test('a penalty at 0 is taken in full: the score goes below 0', () {
      final j = JournalState.fromDefs(_defs);
      j.record('w1', text: 'Not this one: Lime', points: -1);
      final a = j.lastAward.value!;
      expect(j.score, -1);
      expect(a.points, -1);
      expect(a.shown, -1);
      expect(signedText(a), '\u22121 \u00B7 Not this one: Lime');
      expect(j.entry('w1')!.penalty, isTrue);
      // The same wrong item again changes nothing.
      expect(j.record('w1', text: 'Not this one: Lime', points: -1), isFalse);
      expect(identical(j.lastAward.value, a), isTrue);
    });

    test('opening a task announces it; completing sets lastCompleted', () {
      final j = JournalState.fromDefs(_defs);
      j.open('task_a', announce: true);
      expect(j.lastAward.value!.kind, AwardKind.newTask);
      expect(j.lastAward.value!.text, 'Task: do a');
      expect(j.complete('task_a'), isTrue);
      expect(j.lastCompleted.value!.id, 'task_a');
      expect(j.lastCompleted.value!.text, 'Task: do a');
      expect(j.lastAward.value!.kind, AwardKind.taskDone);
      expect(j.lastAward.value!.points, 20);
    });

    test('a task worth 0 points still sets lastCompleted', () {
      final j = JournalState.fromDefs(_defs);
      j.open('task_zero');
      j.complete('task_zero');
      expect(j.lastCompleted.value!.id, 'task_zero');
      expect(j.score, 0);
    });

    test('a plain event is not announced as a completed task', () {
      final j = JournalState.fromDefs(_defs);
      j.complete('walk');
      expect(j.lastCompleted.value, isNull);
    });

    test('reset clears entries, score and notifiers', () async {
      final j = JournalState.fromDefs(_defs);
      j.record('e1', text: 't', points: 5);
      await j.reset();
      expect(j.score, 0);
      expect(j.entries, isEmpty);
      expect(j.lastAward.value, isNull);
    });

    test('magician_essence completes with 20 points (real data)', () async {
      SharedPreferences.setMockInitialValues({});
      final j = JournalState();
      await j.load();
      expect(j.taskCompletedPrefix, 'Task completed:');
      expect(j.newTaskPrefix, 'New task:');
      j.open('magician_essence');
      expect(j.complete('magician_essence'), isTrue);
      expect(j.score, 20);
      expect(j.entry('magician_essence')!.points, 20);
      expect(j.complete('magician_essence'), isFalse);
      expect(j.score, 20);
    });
  });

  group('PointsRise', () {
    testWidgets('shows the number with the reason under it for 2 seconds',
        (tester) async {
      await quietFonts(() async {
        var done = 0;
        var taps = 0;
        await tester.pumpWidget(_app(Stack(children: [
          Center(
              child: TextButton(
                  onPressed: () => taps++, child: const w.Text('below'))),
          PointsRise(
              points: 5, reason: 'Found: Lemon', onDone: () => done++),
        ])));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('+5'), findsOneWidget);
        final number = tester.getRect(find.text('+5'));
        final reason = tester.getRect(find.byKey(PointsRise.reasonKey));
        expect(reason.top, greaterThanOrEqualTo(number.center.dy));
        expect(find.text('Found: Lemon'), findsOneWidget);
        // It never blocks input.
        await tester.tap(find.text('below'));
        expect(taps, 1);
        await tester.pump(const Duration(milliseconds: 1800));
        expect(done, 0);
        await tester.pump(const Duration(milliseconds: 250));
        expect(done, 1);
        await tester.pumpWidget(const SizedBox());
      });
    });

    test('lasts 2 seconds', () {
      expect(PointsRise.duration, const Duration(seconds: 2));
    });
  });

  group('ProgressChip', () {
    testWidgets('counts, sits under the top bar and hides', (tester) async {
      await quietFonts(() async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        Widget chip(int n, {bool visible = true}) => _app(Stack(children: [
              ProgressChip(
                  label: "The Magician's part",
                  found: n,
                  total: 3,
                  visible: visible),
            ]));
        await tester.pumpWidget(chip(1));
        await tester.pump(const Duration(milliseconds: 400));
        expect(
            tester.widget<w.Text>(find.byKey(ProgressChip.countKey)).data,
            ' 1/3');
        expect(find.text("The Magician's part"), findsOneWidget);
        expect(ProgressChip.textFor("The Magician's part", 1, 3),
            "The Magician's part 1/3");
        final r = tester.getRect(find.byKey(ProgressChip.chipKey));
        expect(r.top, greaterThanOrEqualTo(TopBar.barHeight));
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(360));

        await tester.pumpWidget(chip(2));
        await tester.pump(const Duration(milliseconds: 400));
        expect(
            tester.widget<w.Text>(find.byKey(ProgressChip.countKey)).data,
            ' 2/3');

        await tester.pumpWidget(chip(3, visible: false));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byKey(ProgressChip.chipKey), findsNothing);
        await tester.pumpWidget(const SizedBox());
      });
    });
  });

  group('CompletionBanner', () {
    testWidgets('shows Task completed: text for 2 seconds, no blocking',
        (tester) async {
      await quietFonts(() async {
        final j = JournalState.fromDefs(_defs);
        var taps = 0;
        await tester.pumpWidget(_app(Stack(children: [
          Center(
              child: TextButton(
                  onPressed: () => taps++, child: const w.Text('below'))),
          CompletionBanner(journal: j),
        ])));
        j.open('task_a');
        j.complete('task_a');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byKey(CompletionBanner.bannerKey), findsOneWidget);
        expect(find.text('Task completed: Task: do a'), findsOneWidget);
        expect(find.byKey(GoldSeal.sealKey), findsOneWidget);
        await tester.tap(find.text('below'));
        expect(taps, 1);
        await tester.pump(const Duration(milliseconds: 1800));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(CompletionBanner.bannerKey), findsNothing);
        await tester.pumpWidget(const SizedBox());
      });
    });
  });

  group('JournalPage', () {
    testWidgets('gold seal on done, red minus on a penalty, score last',
        (tester) async {
      await quietFonts(() async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        SharedPreferences.setMockInitialValues({});
        final j = JournalState.instance;
        await tester.runAsync(() async {
          await j.reset();
          await j.load();
        });
        j.complete('forest_walk');
        j.open('yaga_base');
        j.record('page_pen', text: 'Not this one: Dill', points: -1);
        j.record('page_gain', text: 'Found: Honey', points: 5);
        await tester.pumpWidget(_app(const SizedBox(
            width: 600, height: 700, child: JournalPage(greeting: 'hi'))));
        await tester.pump();

        for (final id in ['forest_walk', 'page_gain']) {
          expect(
              find.descendant(
                  of: find.byKey(JournalPage.markerKey(id)),
                  matching: find.byKey(GoldSeal.sealKey)),
              findsOneWidget,
              reason: id);
        }
        // Penalty: a red minus and no seal.
        expect(
            find.descendant(
                of: find.byKey(JournalPage.markerKey('page_pen')),
                matching: find.byIcon(Icons.remove_circle)),
            findsOneWidget);
        expect(
            find.descendant(
                of: find.byKey(JournalPage.markerKey('page_pen')),
                matching: find.byKey(GoldSeal.sealKey)),
            findsNothing);
        // An open task has no seal yet.
        expect(
            find.descendant(
                of: find.byKey(JournalPage.markerKey('yaga_base')),
                matching: find.byKey(GoldSeal.sealKey)),
            findsNothing);
        // Exactly one marker per entry.
        expect(
            find.byWidgetPredicate((wd) =>
                wd.key is ValueKey<String> &&
                (wd.key! as ValueKey<String>)
                    .value
                    .startsWith('journal_marker_')),
            findsNWidgets(j.entries.length));

        // The total for the night is the last row (the only score row).
        final row = find.byKey(JournalPage.scoreRowKey);
        expect(row, findsOneWidget);
        expect(find.text('${j.scoreLabel}:'), findsOneWidget);
        expect(j.scoreLabel, 'Total stars tonight');
        expect(
            tester.widget<w.Text>(find.byKey(JournalPage.scoreValueKey)).data,
            '${j.score}');
        final rowTop = tester.getRect(row).top;
        for (final e in j.entries) {
          expect(tester.getRect(find.byKey(JournalPage.markerKey(e.def.id))).top,
              lessThan(rowTop));
        }
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(j.reset);
      });
    });
  });
}
