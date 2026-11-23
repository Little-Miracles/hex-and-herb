import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/widgets/finale/lens_wipe.dart';
import 'package:hex_and_herb/widgets/finale/stir_pad.dart';

void main() {
  testWidgets('four circles on the dusty lens wipe it clean', (tester) async {
    var done = 0;
    await tester.pumpWidget(LanguageScope(
      notifier: LanguageState(),
      child: MaterialApp(
        home: Scaffold(
          body: LensWipe(
              hint: 'Wipe', onDone: () => done++, onClose: () {}, circles: 4),
        ),
      ),
    ));
    final pad = find.byKey(StirPad.padKey);
    expect(pad, findsOneWidget);
    // A tap that barely moves counts as one circle (the pad's fallback).
    for (var i = 0; i < 3; i++) {
      await tester.tap(pad, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(done, 0);
    await tester.tap(pad, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(StirPad.padKey), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(done, 1);
  });
}
