// Smoke test: the storeroom window packs the satchel by tapping items;
// needed items pay, useless ones cost every time, points never come back.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/storeroom_state.dart';
import 'package:hex_and_herb/widgets/storeroom_window.dart';
import 'package:shared_preferences/shared_preferences.dart';

int _fakeNow = 0;
int _clock() => _fakeNow;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tapping items packs the satchel; the check follows',
      (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    final state = StoreroomState.instance;
    await tester.runAsync(() async {
      await state.load();
      await JournalState.instance.reset();
      await JournalState.instance.load();
    });
    state.reset();

    await tester.pumpWidget(
      LanguageScope(
        notifier: LanguageState(),
        child: AudioStateScope(
          notifier: AudioState(),
          child: const MaterialApp(
            home: Scaffold(body: Center(child: StoreroomWindow(nowMs: _clock))),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(state.isCorrect, isFalse);

    Future<void> tap(String label) async {
      _fakeNow += 1000; // well apart: not a double tap
      await tester.tap(find.bySemanticsLabel(label).first);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    final j = JournalState.instance;
    await tap('A candle');
    expect(state.isInSatchel('candle'), isTrue);
    // A needed item pays, and its note says why under the satchel.
    expect(j.score, 5);
    expect(find.byKey(const ValueKey('storeroom_note')), findsOneWidget);

    // A useless item costs points every time it goes in; taking it out
    // gives nothing back. The score may go below 0.
    await tap('Apple');
    expect(state.isInSatchel('apple'), isTrue);
    expect(j.score, 0);
    expect(find.byIcon(Icons.close), findsWidgets);
    await tap('Apple');
    expect(state.isInSatchel('apple'), isFalse);
    expect(j.score, 0);
    await tap('Apple');
    expect(j.score, -5);

    // A needed item taken out costs back what it earned: no farming.
    await tap('A candle');
    expect(state.isInSatchel('candle'), isFalse);
    expect(j.score, -10);
    await tap('A candle');
    expect(j.score, -5);

    // The apple does not block the check.
    expect(state.isCorrect, isFalse);
    await tap('Scroll I');
    expect(state.isCorrect, isFalse, reason: 'Scroll II is needed too');
    // A packed scroll can be read right in the storeroom.
    await tester.runAsync(StoryData.instance.load);
    await tester.pump();
    expect(find.byKey(const ValueKey('storeroom_read_scroll')), findsOneWidget);
    await tester.ensureVisible(
        find.byKey(const ValueKey('storeroom_read_scroll')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('storeroom_read_scroll')));
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('scroll_text_window')), findsOneWidget);
    await tester.tap(find.byTooltip('Close').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tap('Scroll II');
    expect(state.isCorrect, isTrue);
    expect(state.canContinue, isTrue);
    expect(j.score, 5);
    semantics.dispose();
  });

  testWidgets('tapping the mark of a satchel item takes it back out',
      (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    final state = StoreroomState.instance;
    await tester.runAsync(() async {
      await state.load();
      await JournalState.instance.reset();
      await JournalState.instance.load();
    });
    state.reset();

    await tester.pumpWidget(
      LanguageScope(
        notifier: LanguageState(),
        child: AudioStateScope(
          notifier: AudioState(),
          child: const MaterialApp(
            home: Scaffold(body: Center(child: StoreroomWindow(nowMs: _clock))),
          ),
        ),
      ),
    );
    await tester.pump();

    // A wrong item (red cross) and a needed one (green check).
    for (final label in ['Apple', 'A candle']) {
      final id = state.items.firstWhere((i) => i.label == label).id;
      _fakeNow += 1000;
      await tester.tap(find.bySemanticsLabel(label).first);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(state.isInSatchel(id), isTrue, reason: '$label is packed');

      final mark = find.byKey(ValueKey('satchel_mark_$id'));
      expect(mark, findsOneWidget);
      // The mark lies on the card: inside the 100 px cell, not outside it.
      final cell = tester.getRect(
          find.ancestor(of: mark, matching: find.byType(SizedBox)).first);
      expect(cell.contains(tester.getCenter(mark)), isTrue);

      _fakeNow += 1000;
      await tester.tapAt(tester.getCenter(mark));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(state.isInSatchel(id), isFalse, reason: '$label back in its slot');
    }
    semantics.dispose();
  });

  testWidgets(
      'a packed satchel asks "ready?"; Not yet hides it, Yes asks to go',
      (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    final state = StoreroomState.instance;
    await tester.runAsync(() async {
      await state.load();
      await JournalState.instance.reset();
      await JournalState.instance.load();
    });
    state.reset();
    await tester.pumpWidget(
      LanguageScope(
        notifier: LanguageState(),
        child: AudioStateScope(
          notifier: AudioState(),
          child: const MaterialApp(
            home: Scaffold(body: Center(child: StoreroomWindow(nowMs: _clock))),
          ),
        ),
      ),
    );
    await tester.pump();
    Future<void> tap(String label) async {
      _fakeNow += 1000;
      await tester.tap(find.bySemanticsLabel(label).first);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    final question = find.byKey(const ValueKey('storeroom_ready_question'));
    await tap('A candle');
    expect(question, findsNothing, reason: 'not packed yet');
    await tap('Scroll I');
    expect(question, findsNothing, reason: 'not packed yet');
    await tap('Scroll II');
    expect(question, findsOneWidget);
    expect(find.text(state.readyBookHint), findsOneWidget);

    expect(state.readyDeclined, isFalse);
    await tester.tap(find.text(state.readyNo));
    await tester.pump();
    expect(question, findsNothing);
    // "Not yet" opens the other exit: the Academy's Continue.
    expect(state.readyDeclined, isTrue);
    // Still packed: after the next tap and 5 quiet seconds it asks again.
    await tap('Apple');
    expect(question, findsNothing);
    await tester.pump(const Duration(seconds: 5));
    expect(question, findsOneWidget);

    final before = state.goRequest.value;
    await tester.tap(find.text(state.readyYes));
    await tester.pump();
    expect(state.goRequest.value, before + 1);
    expect(question, findsNothing);
    semantics.dispose();
  });
}
