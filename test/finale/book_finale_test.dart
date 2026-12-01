// The finished book: opens on the Recipes tab, shows Print / Save as PDF once
// the guest task is done, keeps the book open when printing is not possible,
// and tells the caller when it closed.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/widgets/book_overlay.dart';
import 'package:hex_and_herb/widgets/finale/recipes_tab.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/quiet_fonts.dart';

const String _unavailable =
    'Printing is not available here. Open the game in a web browser to save your book.';

Widget _app({
  required BookTab tab,
  required bool finale,
  required VoidCallback onClosed,
}) =>
    LanguageScope(
      notifier: LanguageState(),
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('open_book'),
                onPressed: () => BookOverlay.open(
                  context,
                  initialTab: tab,
                  finale: finale,
                  onClosed: onClosed,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    BookOverlay.resetForTesting();
  });

  Future<void> openBook(WidgetTester tester,
      {required bool finale, required VoidCallback onClosed}) async {
    // Warm the bundle in real time: a cached asset read from an earlier test's
    // fake-async zone would otherwise never be delivered here.
    await tester.runAsync(() => BrewConfig.load('vodyanoy'));
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
        _app(tab: BookTab.recipes, finale: finale, onClosed: onClosed));
    await tester.tap(find.byKey(const Key('open_book')));
    // The overlay loads its data from the asset bundle (real async).
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
      if (find.byType(RecipesTab).evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('by default the finale book has no print button (1 Dec)',
      (tester) async {
    await quietFonts(() async {
      await tester.runAsync(() async {
        await JournalState.instance.reset();
        await JournalState.instance.load();
        JournalState.instance.complete('guest_vodyanoy');
      });
      await openBook(tester, finale: true, onClosed: () {});
      expect(find.byType(RecipesTab), findsOneWidget);
      expect(find.byKey(kBookPrintButtonKey), findsNothing);
    });
  });

  testWidgets('the finale book opens on Recipes and prints with a message '
      '(when switched on)', (tester) async {
    BookOverlay.printInBook = true;
    addTearDown(() => BookOverlay.printInBook = false);
    await quietFonts(() async {
      await tester.runAsync(() async {
        await JournalState.instance.reset();
        await JournalState.instance.load();
        JournalState.instance.complete('guest_vodyanoy');
      });
      var closed = 0;
      await openBook(tester, finale: true, onClosed: () => closed++);
      expect(find.byType(RecipesTab), findsOneWidget);
      final print = find.byKey(kBookPrintButtonKey);
      expect(print, findsOneWidget);
      expect(find.text('Print / Save as PDF'), findsOneWidget);
      expect(tester.getSize(print).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(print).width, greaterThanOrEqualTo(44));

      // No print dialog here (the stub says no): the book stays open.
      await tester.tap(print);
      await tester.pump();
      expect(find.byKey(kBookPrintMessageKey), findsOneWidget);
      expect(find.text(_unavailable), findsOneWidget);
      expect(find.byType(RecipesTab), findsOneWidget);
      expect(closed, 0);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 6));
      expect(find.byType(RecipesTab), findsNothing);
      expect(closed, 1);
    });
  });

  testWidgets('no print button before the guest task is done', (tester) async {
    BookOverlay.printInBook = true;
    addTearDown(() => BookOverlay.printInBook = false);
    await quietFonts(() async {
      await tester.runAsync(() async {
        await JournalState.instance.reset();
        await JournalState.instance.load();
        // The task is taken (the recipe shows) but not done yet.
        JournalState.instance.open('guest_vodyanoy');
      });
      await openBook(tester, finale: true, onClosed: () {});
      expect(find.byType(RecipesTab), findsOneWidget);
      expect(find.byKey(kBookPrintButtonKey), findsNothing);
    });
  });

  testWidgets('a normal book has no print button', (tester) async {
    await quietFonts(() async {
      await tester.runAsync(() async {
        await JournalState.instance.reset();
        await JournalState.instance.load();
        JournalState.instance.complete('guest_vodyanoy');
      });
      await openBook(tester, finale: false, onClosed: () {});
      expect(find.byKey(kBookPrintButtonKey), findsNothing);
    });
  });
}
