// Property-based widget test for TypewriterText.
//
// Uses testWidgets (so a Ticker-driven reveal can be pumped) and loops over
// seeded Random iterations by hand, mirroring the reporting style of the
// propTest helper. Only dart:math and flutter_test; no extra package.

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/widgets/typewriter_text.dart';

import '../helpers/prop_test.dart';

/// Pumps [child] inside a minimal MaterialApp so Directionality/Ticker exist.
Future<void> _mount(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: Center(child: child))),
  );
}

/// The text currently shown by the single TypewriterText on screen.
String _shown(WidgetTester tester) {
  final text = tester.widget<Text>(find.byType(Text));
  return text.data ?? '';
}

void main() {
  const iterations = 60;
  const baseSeed = 42;

  // Property: for any text and any speed in 10..60 cps, after completion
  // (natural or completeNow) the shown text equals the full target.
  // — Validates: requirement 8.
  testWidgets('typewriter shows the full target after completion',
      (tester) async {
    for (var i = 0; i < iterations; i++) {
      final iterationSeed = baseSeed + i;
      try {
        final gen = Gen(Random(iterationSeed));

        final text = gen.string(maxLen: 30);
        final cps = gen.doubleInRange(10, 60);
        // Half the iterations finish naturally; the other half via completeNow.
        final useCompleteNow = gen.boolean();
        final controller = TypewriterController();

        await _mount(
          tester,
          TypewriterText(
            text: text,
            charsPerSecond: cps,
            controller: controller,
          ),
        );

        if (useCompleteNow) {
          controller.completeNow();
          await tester.pump();
        } else {
          // Advance well past the time needed to reveal every character:
          // length / cps seconds, plus a safety margin and a settle.
          final seconds = text.isEmpty ? 0.0 : text.length / cps;
          await tester.pump(
            Duration(milliseconds: (seconds * 1000).ceil() + 500),
          );
          await tester.pump();
        }

        expect(
          _shown(tester),
          text,
          reason: 'iteration $i (seed $iterationSeed): '
              'text="$text", cps=$cps, completeNow=$useCompleteNow',
        );

        // Tear the widget down before the next iteration so the Ticker is
        // disposed and does not leak into the next pump.
        await tester.pumpWidget(const SizedBox.shrink());
      } catch (error, stack) {
        fail(
          'Typewriter property failed on iteration $i '
          '(reproduce with seed $iterationSeed).\n'
          'Underlying failure: $error\n$stack',
        );
      }
    }
  });
}
