// The Herbarium page: words from the data, three drawings of the right size,
// the "Find them" button, a failed picture, long translated text, and the
// book overlay around it.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/academy_texts.dart';
import 'package:hex_and_herb/data/yaga_kitchen_config.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/widgets/book_overlay.dart';
import 'package:hex_and_herb/widgets/journal_page.dart';
import 'package:hex_and_herb/widgets/play/herb_cutout.dart';
import 'package:hex_and_herb/widgets/play/herbarium_page.dart';
import 'package:hex_and_herb/widgets/tr_text.dart' as tr;
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/quiet_fonts.dart';

const _names = {
  'thyme': 'Thyme',
  'marjoram': 'Marjoram',
  'rosemary': 'Rosemary',
};
const _hints = {
  'thyme': 'Tiny round leaves on thin woody stems',
  'marjoram': 'Soft, fluffy grey-green sprigs',
  'rosemary': 'Silver-green needles, like a little pine',
};
const _bottom = "Find these three bundles under Baba Yaga's ceiling.";

Future<YagaKitchenConfig> _config(WidgetTester t,
    {String Function(String)? stretch}) async {
  if (stretch == null) {
    return (await t.runAsync(() => YagaKitchenConfig.load()))!;
  }
  final raw =
      jsonDecode(File('assets/data/yaga_kitchen.json').readAsStringSync())
          as Map<String, dynamic>;
  final texts = Map<String, dynamic>.from(raw['texts'] as Map);
  for (final k in texts.keys.toList()) {
    if (k.startsWith('herbarium_') || k == 'find_them') {
      texts[k] = stretch(texts[k] as String);
    }
  }
  raw['texts'] = texts;
  return YagaKitchenConfig.fromJson(raw);
}

Future<Uint8List> _picture(WidgetTester t) async => (await t.runAsync(() async {
      final rec = ui.PictureRecorder();
      Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 1536, 719),
          Paint()..color = const Color(0xFF446644));
      final img = await rec.endRecording().toImage(1536, 719);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      return Uint8List.view(d!.buffer);
    }))!;

Widget _page(YagaKitchenConfig kc, double width,
    {VoidCallback? onFind, ImageProvider? provider, double height = 600}) {
  return LanguageScope(
    notifier: LanguageState(),
    child: MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            height: height,
            child: HerbariumPage(
              kitchen: kc,
              backdropPath: 'unused',
              provider: provider,
              onFind: onFind,
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 15; i++) {
    await t
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  // Right-page paper width in the open book: 1280x800 and 390x844.
  const wideWidth = 467.0, narrowWidth = 178.0;

  testWidgets('three names, three hints and the bottom line, word for word',
      (tester) async {
    await quietFonts(() async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final kc = await _config(tester);
      final png = await _picture(tester);
      await tester.pumpWidget(_page(kc, wideWidth, provider: MemoryImage(png)));
      await _settle(tester);
      for (final id in kHerbariumHerbs) {
        expect(find.byKey(herbariumNameKey(id)), findsOneWidget);
        expect(tester.widget<tr.Text>(find.byKey(herbariumNameKey(id))).data,
            _names[id]);
        expect(tester.widget<tr.Text>(find.byKey(herbariumHintKey(id))).data,
            _hints[id]);
      }
      expect(tester.widget<tr.Text>(find.byKey(kHerbariumBottomKey)).data,
          _bottom);
      // Three drawings, in the order thyme, marjoram, rosemary.
      expect(find.byType(HerbCutout), findsNWidgets(3));
      final xs = [
        for (final id in kHerbariumHerbs)
          tester.getCenter(find.byKey(herbariumFrameKey(id))).dx
      ];
      expect(xs[0], lessThan(xs[1]));
      expect(xs[1], lessThan(xs[2]));
      expect(find.byKey(kHerbariumFindKey), findsNothing);
    });
  });

  testWidgets(
      'drawings are at least 25 % (wide) and 40 % (narrow) of the paper',
      (tester) async {
    await quietFonts(() async {
      final kc = await _config(tester);
      final png = await _picture(tester);
      for (final c in [
        (wideWidth, 0.25, const Size(1280, 800)),
        (narrowWidth, 0.40, const Size(390, 844)),
      ]) {
        await tester.binding.setSurfaceSize(c.$3);
        await tester.pumpWidget(
            _page(kc, c.$1, provider: MemoryImage(png), height: 700));
        await _settle(tester);
        for (final id in kHerbariumHerbs) {
          final frame = tester.getSize(find.byKey(herbariumFrameKey(id)));
          expect(frame.width / c.$1, greaterThanOrEqualTo(c.$2),
              reason: '$id at ${c.$3}');
        }
      }
      addTearDown(() => tester.binding.setSurfaceSize(null));
    });
  });

  testWidgets('the drawing is the bundle rectangle, never stretched',
      (tester) async {
    await quietFonts(() async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final kc = await _config(tester);
      final png = await _picture(tester);
      await tester.pumpWidget(_page(kc, wideWidth, provider: MemoryImage(png)));
      await _settle(tester);
      final cutouts = tester.widgetList<HerbCutout>(find.byType(HerbCutout));
      for (final c in cutouts) {
        final zone = kc.hunt.zone(c.name.toLowerCase())!;
        expect(c.source, zone.rect);
      }
      for (final id in kHerbariumHerbs) {
        final r = tester.getSize(find.descendant(
            of: find.byKey(herbariumFrameKey(id)),
            matching: find.byType(HerbCutout)));
        final rect = kc.hunt.zone(id)!.rect;
        expect(r.width / r.height, closeTo(rect.width / rect.height, 1e-6));
      }
    });
  });

  testWidgets('"Find them" shows only when asked, is 44 px and calls back',
      (tester) async {
    await quietFonts(() async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final kc = await _config(tester);
      final png = await _picture(tester);
      var found = 0;
      await tester.pumpWidget(_page(kc, wideWidth,
          provider: MemoryImage(png), onFind: () => found++));
      await _settle(tester);
      final btn = find.byKey(kHerbariumFindKey);
      expect(btn, findsOneWidget);
      final size = tester.getSize(btn);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      expect(find.text('Find them'), findsOneWidget);
      await tester.tap(btn);
      expect(found, 1);
    });
  });

  testWidgets(
      'a picture that fails still shows names, hints, bottom line '
      'and a usable button', (tester) async {
    await quietFonts(() async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final kc = await _config(tester);
      var found = 0;
      await tester.pumpWidget(_page(kc, narrowWidth,
          height: 700,
          provider: MemoryImage(Uint8List.fromList([1, 2, 3])),
          onFind: () => found++));
      await _settle(tester);
      tester.takeException();
      for (final id in kHerbariumHerbs) {
        // Placeholder label and the name under the drawing.
        expect(find.text(_names[id]!), findsNWidgets(2));
        expect(find.text(_hints[id]!), findsOneWidget);
      }
      expect(find.text(_bottom), findsOneWidget);
      await tester.ensureVisible(find.byKey(kHerbariumFindKey));
      await tester.tap(find.byKey(kHerbariumFindKey));
      expect(found, 1);
    });
  });

  testWidgets(
      '30 % longer text on a narrow page: nothing clipped sideways, '
      'scrolls vertically to the end', (tester) async {
    await quietFonts(() async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final kc = await _config(tester,
          stretch: (s) => '$s ${s.substring(0, (s.length * 0.3).ceil())}');
      final png = await _picture(tester);
      var found = 0;
      await tester.pumpWidget(_page(kc, narrowWidth,
          height: 640, provider: MemoryImage(png), onFind: () => found++));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      // Every text stays inside the page width.
      final page = tester.getRect(find.byType(HerbariumPage));
      for (final id in kHerbariumHerbs) {
        final r = tester.getRect(find.byKey(herbariumHintKey(id)));
        expect(r.left, greaterThanOrEqualTo(page.left - 0.5));
        expect(r.right, lessThanOrEqualTo(page.right + 0.5));
      }
      final sc = find.descendant(
          of: find.byType(HerbariumPage),
          matching: find.byType(SingleChildScrollView));
      expect(tester.widget<SingleChildScrollView>(sc).scrollDirection,
          Axis.vertical);
      await tester.ensureVisible(find.byKey(kHerbariumFindKey));
      await tester.pump();
      final btn = tester.getRect(find.byKey(kHerbariumFindKey));
      expect(btn.bottom, lessThanOrEqualTo(page.bottom + 0.5));
      expect(btn.top, greaterThanOrEqualTo(page.top - 0.5));
      await tester.tap(find.byKey(kHerbariumFindKey));
      expect(found, 1);
    });
  });

  group('in the book overlay', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      BookOverlay.resetForTesting();
    });

    Widget app({required bool findThem, required VoidCallback onClosed}) =>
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
                      initialTab: BookTab.herbarium,
                      findThem: findThem,
                      onClosed: onClosed,
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );

    Future<void> open(WidgetTester tester,
        {required bool findThem,
        required VoidCallback onClosed,
        bool taskTaken = true}) async {
      await tester.runAsync(() async {
        await YagaKitchenConfig.load();
        await AcademyTexts.instance.load();
        await JournalState.instance.reset();
        await JournalState.instance.load();
        // After the Water Spirit's task the book knows the herbs.
        if (taskTaken) JournalState.instance.open('guest_vodyanoy');
      });
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(app(findThem: findThem, onClosed: onClosed));
      await tester.tap(find.byKey(const Key('open_book')));
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 100));
        if (find.byType(HerbariumPage).evaluate().isNotEmpty) break;
      }
      await tester.pump(const Duration(seconds: 2));
    }

    testWidgets('opens on the Herbarium tab with its ribbon', (tester) async {
      await quietFonts(() async {
        await open(tester, findThem: false, onClosed: () {});
        expect(find.byType(HerbariumPage), findsNWidgets(2),
            reason: 'drawings on the right page, heading on the left');
        expect(find.text('Herbarium'), findsNWidgets(2),
            reason: 'the ribbon and the heading');
        expect(find.byKey(herbariumNameKey('thyme')), findsOneWidget);
        expect(find.byKey(kHerbariumFindKey), findsNothing);
        tester.takeException();
      });
    });

    testWidgets('before the Water Spirit\'s task: no herbs, only the promise',
        (tester) async {
      await quietFonts(() async {
        await open(tester, findThem: false, onClosed: () {}, taskTaken: false);
        expect(find.byType(HerbariumPage), findsNothing);
        expect(find.byKey(herbariumNameKey('thyme')), findsNothing);
        expect(AcademyTexts.instance.lockedPage('herbarium'), isNotEmpty);
        // Only the promise: no journal entries or total on this page.
        expect(find.byKey(const ValueKey('book_locked_page')), findsOneWidget);
        expect(find.byKey(JournalPage.scoreRowKey), findsNothing);
        expect(
            find.textContaining('These pages are still empty',
                findRichText: true),
            findsWidgets);
        tester.takeException();
      });
    });

    testWidgets('"Find them" closes the book and tells the caller',
        (tester) async {
      await quietFonts(() async {
        var closed = 0;
        await open(tester, findThem: true, onClosed: () => closed++);
        expect(find.byKey(kHerbariumFindKey), findsOneWidget);
        await tester.ensureVisible(find.byKey(kHerbariumFindKey));
        await tester.pump();
        await tester.tap(find.byKey(kHerbariumFindKey));
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(HerbariumPage), findsNothing);
        expect(closed, 1);
        expect(BookOverlay.isOpen, isFalse);
        tester.takeException();
      });
    });

    testWidgets('the other tabs are still there', (tester) async {
      await quietFonts(() async {
        await open(tester, findThem: false, onClosed: () {});
        for (final label in ['Tonight', 'Artifacts', 'Recipes']) {
          expect(find.text(label), findsOneWidget);
        }
        tester.takeException();
      });
    });
  });
}
