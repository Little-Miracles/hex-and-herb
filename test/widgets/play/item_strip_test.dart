// ItemStrip: grey and colour slots, counter text from the template, tap
// target, and no state change on a tap.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/widgets/play/item_strip.dart';

import '../../helpers/quiet_fonts.dart';

const _ids = ['thyme', 'marjoram', 'rosemary'];

Widget _app(Set<String> found, {VoidCallback? onTap, List<GlobalKey>? keys}) {
  return LanguageScope(
    notifier: LanguageState(),
    child: MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: ItemStrip(
            counterTemplate: 'Herbs {n}/3',
            onTap: onTap,
            slots: [
              for (var i = 0; i < _ids.length; i++)
                ItemStripSlot(
                  id: _ids[i],
                  found: found.contains(_ids[i]),
                  landingKey: keys?[i],
                  label: 'TODO: text from author',
                ),
            ],
            slotBuilder: (_, id, size) =>
                SizedBox(key: ValueKey('pic_$id'), width: size, height: size),
          ),
        ),
      ),
    ),
  );
}

ColorFilter _filterOf(WidgetTester t, int slot) {
  final f = find.descendant(
      of: find.byType(ItemStrip), matching: find.byType(ColorFiltered));
  return t.widget<ColorFiltered>(f.at(slot)).colorFilter;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('three slots: grey when not found, colour when found',
      (tester) async {
    await quietFonts(() async {
      await tester.pumpWidget(_app({'marjoram'}));
      await tester.pump(const Duration(milliseconds: 600));
      expect(_filterOf(tester, 0),
          ColorFilter.matrix(saturationMatrix(0)));
      expect(_filterOf(tester, 1),
          ColorFilter.matrix(saturationMatrix(1)));
      expect(_filterOf(tester, 2),
          ColorFilter.matrix(saturationMatrix(0)));
    });
  });

  testWidgets('a find turns only that slot to colour within 500 ms',
      (tester) async {
    await quietFonts(() async {
      await tester.pumpWidget(_app({}));
      await tester.pumpWidget(_app({'thyme'}));
      await tester.pump(const Duration(milliseconds: 500));
      expect(_filterOf(tester, 0),
          ColorFilter.matrix(saturationMatrix(1)));
      expect(_filterOf(tester, 1),
          ColorFilter.matrix(saturationMatrix(0)));
    });
  });

  testWidgets('the counter fills {n} and counts found slots', (tester) async {
    await quietFonts(() async {
      await tester.pumpWidget(_app({}));
      expect(find.text('Herbs 0/3'), findsOneWidget);
      await tester.pumpWidget(_app({'thyme', 'rosemary'}));
      expect(find.text('Herbs 2/3'), findsOneWidget);
      await tester.pumpWidget(_app({'thyme', 'rosemary', 'marjoram'}));
      expect(find.text('Herbs 3/3'), findsOneWidget);
    });
  });

  testWidgets('slots stay in the given order, left to right', (tester) async {
    await quietFonts(() async {
      await tester.pumpWidget(_app({}));
      final xs = [
        for (final id in _ids)
          tester.getCenter(find.byKey(ValueKey('pic_$id'))).dx
      ];
      expect(xs[0], lessThan(xs[1]));
      expect(xs[1], lessThan(xs[2]));
    });
  });

  testWidgets('a tap calls onTap and changes nothing', (tester) async {
    await quietFonts(() async {
      var taps = 0;
      await tester.pumpWidget(_app({'thyme'}, onTap: () => taps++));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.byType(ItemStrip));
      await tester.pump(const Duration(milliseconds: 600));
      expect(taps, 1);
      expect(find.text('Herbs 1/3'), findsOneWidget);
      expect(_filterOf(tester, 0),
          ColorFilter.matrix(saturationMatrix(1)));
      expect(_filterOf(tester, 1),
          ColorFilter.matrix(saturationMatrix(0)));
    });
  });

  testWidgets('the strip is a tap target of at least 44 px', (tester) async {
    await quietFonts(() async {
      await tester.pumpWidget(_app({}));
      final r = tester.getRect(find.byType(ItemStrip));
      expect(r.width, greaterThanOrEqualTo(44));
      expect(r.height, greaterThanOrEqualTo(44));
    });
  });

  testWidgets('landing keys sit on the slots; the marker label is unchanged',
      (tester) async {
    await quietFonts(() async {
      final keys = [for (final _ in _ids) GlobalKey()];
      await tester.pumpWidget(_app({}, keys: keys));
      for (var i = 0; i < keys.length; i++) {
        final box = keys[i].currentContext!.findRenderObject()! as RenderBox;
        expect(box.size.width, greaterThanOrEqualTo(44));
      }
      expect(find.bySemanticsLabel('TODO: text from author'), findsWidgets);
    });
  });

  test('saturation matrix: 1 keeps colour, 0 gives equal grey rows', () {
    final id = saturationMatrix(1);
    expect(id[0], 1);
    expect(id[6], 1);
    expect(id[12], 1);
    final grey = saturationMatrix(0);
    expect(grey.sublist(0, 3), grey.sublist(5, 8));
  });
}
