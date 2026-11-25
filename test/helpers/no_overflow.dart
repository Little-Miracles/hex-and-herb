// Pumps a panel at a phone width and a laptop width and fails on any
// exception (a RenderFlex overflow is reported as one).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quiet_fonts.dart';

/// The language and sound scopes most panels read.
Widget withScopes(Widget child) => LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(notifier: AudioState(), child: child),
    );

/// Pumps [panel] full screen at 320 and at 1280 wide, and expects no
/// exception. [prepare] loads data first (it may use [WidgetTester.runAsync]).
Future<void> expectNoOverflow(
  WidgetTester tester,
  Widget panel, {
  Future<void> Function()? prepare,
  Size narrow = const Size(320, 640),
  Size wide = const Size(1280, 800),
}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  addTearDown(tester.view.reset);
  await quietFonts(() async {
    if (prepare != null) await prepare();
    for (final size in [narrow, wide]) {
      // The view itself (not only the surface), so MediaQuery sees it too.
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size;
      await tester.pumpWidget(withScopes(
          MaterialApp(home: Scaffold(body: Material(child: panel)))));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'at ${size.width}');
    }
  });
}

/// The shared top bar (corner controls, fixed size by the layout rules) is
/// not a panel; its own width is checked elsewhere. Errors that come from
/// `top_bar.dart` are dropped for the rest of the test.
void ignoreTopBarOverflow() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.toString().contains('top_bar.dart')) return;
    previous?.call(details);
  };
  addTearDown(() => FlutterError.onError = previous);
}
