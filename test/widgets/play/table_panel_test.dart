// TablePanel: six items in the data order and one size, each at least 44 px,
// one row without overlap at both screen sizes, a tap reports the item, and
// only the needed items that are not found glow.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/data/slot_config.dart';
import 'package:hex_and_herb/widgets/play/pulse_glow.dart';
import 'package:hex_and_herb/widgets/play/table_panel.dart';

const Size _laptop = Size(1280, 800);
const Size _phone = Size(390, 844);

LabConfig _cfg() => LabConfig.fromJson(Map<String, dynamic>.from(
    jsonDecode(File('assets/data/finale_lab.json').readAsStringSync()) as Map));

List<LabItemDef> _ordered(LabConfig cfg) =>
    [for (final id in cfg.table.order) cfg.item(id)!];

class _Host extends StatefulWidget {
  const _Host({required this.found, required this.taps});
  final Set<String> found;
  final List<String> taps;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final AnimationController clock = makePulseClock(this);

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TablePanel(
        items: _ordered(_cfg()),
        found: widget.found,
        pulseClock: clock,
        slots: const SlotConfig({}),
        onItemTap: (item, rect) => widget.taps.add(item.id),
      );
}

Future<void> _pump(WidgetTester tester, Size size,
    {Set<String> found = const {}, List<String>? taps}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: _Host(found: found, taps: taps ?? <String>[]))));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  final ids = _ordered(_cfg()).map((i) => i.id).toList();

  for (final size in [_laptop, _phone]) {
    testWidgets('six items in order, one size, one row, at ${size.width.toInt()}',
        (tester) async {
      await _pump(tester, size);
      expect(ids, [
        'lemon',
        'honey',
        'olive_oil',
        'lime',
        'flaxseed_oil',
        'maple_syrup'
      ]);
      final rects = [
        for (final id in ids) tester.getRect(find.byKey(TablePanel.itemKey(id)))
      ];
      for (final r in rects) {
        expect(r.width, greaterThanOrEqualTo(44));
        expect(r.height, greaterThanOrEqualTo(44));
        expect(r.size, rects.first.size, reason: 'all at the same size');
        expect(r.top, rects.first.top, reason: 'one row');
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(size.width));
      }
      for (var i = 1; i < rects.length; i++) {
        expect(rects[i].left, greaterThanOrEqualTo(rects[i - 1].right),
            reason: 'no overlap');
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [_laptop, _phone]) {
    testWidgets('itemRect gives the boxes the build uses at ${size.width.toInt()}',
        (tester) async {
      await _pump(tester, size);
      for (var i = 0; i < ids.length; i++) {
        final real = tester.getRect(find.byKey(TablePanel.itemKey(ids[i])));
        final calc = TablePanel.itemRect(size, ids.length, i);
        expect((real.center - calc.center).distance, lessThan(1), reason: ids[i]);
        expect(real.width, closeTo(calc.width, 0.5));
      }
    });
  }

  testWidgets('a tap reports the item; a found item takes no tap',
      (tester) async {
    final taps = <String>[];
    await _pump(tester, _laptop, found: {'lemon'}, taps: taps);
    await tester.tap(find.byKey(TablePanel.itemKey('lime')));
    await tester.tap(find.byKey(TablePanel.itemKey('honey')));
    await tester.tap(find.byKey(TablePanel.itemKey('lemon')));
    expect(taps, ['lime', 'honey']);
  });

  testWidgets('only needed items that are not found glow', (tester) async {
    await _pump(tester, _laptop, found: {'lemon'});
    expect(find.byKey(TablePanel.pulseKey('honey')), findsOneWidget);
    expect(find.byKey(TablePanel.pulseKey('flaxseed_oil')), findsOneWidget);
    expect(find.byKey(TablePanel.pulseKey('lemon')), findsNothing);
    for (final id in ['olive_oil', 'lime', 'maple_syrup']) {
      expect(find.byKey(TablePanel.pulseKey(id)), findsNothing, reason: id);
    }
  });
}
