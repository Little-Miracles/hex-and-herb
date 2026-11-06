// Smoke test: the storeroom window packs the satchel by tapping items.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/storeroom_state.dart';
import 'package:hex_and_herb/widgets/storeroom_window.dart';

int _fakeNow = 0;
int _clock() => _fakeNow;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tapping items packs the satchel; the check follows', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    final state = StoreroomState.instance;
    await tester.runAsync(state.load);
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

    await tap('Apple');
    expect(state.isInSatchel('apple'), isTrue);
    await tap('Apple'); // inside the satchel: takes it back out
    expect(state.isInSatchel('apple'), isFalse);

    // In-and-out by accident: a second tap within 400 ms is ignored.
    _fakeNow += 1000;
    await tester.tap(find.bySemanticsLabel('Apple').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(state.isInSatchel('apple'), isTrue);
    // The satchel marks it: a red cross (not needed).
    expect(find.byIcon(Icons.close), findsWidgets);
    _fakeNow += 100;
    await tester.tap(find.bySemanticsLabel('Apple').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(state.isInSatchel('apple'), isTrue);
    _fakeNow += 500;
    await tester.tap(find.bySemanticsLabel('Apple').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(state.isInSatchel('apple'), isFalse);

    await tap('The Crossroads Spell');
    await tap('A candle');
    expect(state.isCorrect, isTrue);
    expect(state.canContinue, isTrue);
    semantics.dispose();
  });
}
