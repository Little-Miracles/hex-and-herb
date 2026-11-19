import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/hut_hit.dart';
import 'package:hex_and_herb/widgets/hut_visitors.dart';

void main() {
  testWidgets('one visitor at a time crosses the hut and leaves (19 Nov)',
      (tester) async {
    const size = Size(800, 600);
    final map = PictureMap(size, Alignment.center, const Size(1536, 719));
    await tester.pumpWidget(MaterialApp(
      home: SizedBox.fromSize(
        size: size,
        child: Stack(children: [HutVisitors(map: map, random: Random(3))]),
      ),
    ));
    Finder any() => find.byWidgetPredicate((w) =>
        w.key is ValueKey<String> &&
        (w.key as ValueKey<String>).value.startsWith('hut_visitor_'));
    expect(any(), findsNothing, reason: 'nobody in the first seconds');
    var seen = 0;
    for (var i = 0; i < 400; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      final n = any().evaluate().length;
      expect(n, lessThanOrEqualTo(1));
      if (n == 1) seen++;
    }
    expect(seen, greaterThan(0), reason: 'someone came within 40 s');
  });
}
