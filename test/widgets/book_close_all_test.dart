// Regression (14 Nov): Continue in the Academy with the storeroom open over
// the book used to pop only the storeroom; the book stayed "open" and could
// not be opened again at the crossroads. Closing every popup route fixes it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/widgets/book_overlay.dart';
import 'package:hex_and_herb/widgets/storeroom_window.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/quiet_fonts.dart';

void main() {
  Future<BuildContext> pumpBookAndStoreroom(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    BookOverlay.resetForTesting();
    await tester.binding.setSurfaceSize(const Size(1000, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    late BuildContext ctx;
    await tester.pumpWidget(LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(
          routes: {'/next': (_) => const Scaffold(body: Text('next'))},
          home: Scaffold(body: Builder(builder: (c) {
            ctx = c;
            return const SizedBox.expand();
          })),
        ),
      ),
    ));
    BookOverlay.open(ctx);
    for (var i = 0; i < 20 && !BookOverlay.isOpen; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(seconds: 1));
    showStoreroom(ctx);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(StoreroomWindow), findsOneWidget);
    expect(BookOverlay.isOpen, isTrue);
    return ctx;
  }

  testWidgets('a plain close pops only the storeroom; the book stays open',
      (tester) async {
    await quietFonts(() async {
      final ctx = await pumpBookAndStoreroom(tester);
      BookOverlay.close(ctx);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(StoreroomWindow), findsNothing);
      expect(BookOverlay.isOpen, isTrue, reason: 'the old bug');
      tester.takeException();
    });
  });

  testWidgets('closing every popup route closes the book too',
      (tester) async {
    await quietFonts(() async {
      final ctx = await pumpBookAndStoreroom(tester);
      Navigator.of(ctx, rootNavigator: true)
          .popUntil((route) => route is! PopupRoute);
      Navigator.pushReplacementNamed(ctx, '/next');
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(BookOverlay.isOpen, isFalse);
      expect(find.text('next'), findsOneWidget);
      tester.takeException();
    });
  });
}
