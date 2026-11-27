import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/pause_controller.dart';
import 'package:hex_and_herb/widgets/exit_door.dart';
import 'package:hex_and_herb/widgets/pause_host.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The exit door of the top bar (27 Nov): it pauses the game and asks
/// whether to keep the progress; Stay goes back, the two others leave.
void main() {
  late List<bool> left;

  Future<void> pump(WidgetTester tester, Size size) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(PauseController.instance.resume);
    left = [];
    await tester.pumpWidget(LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(
          builder: (context, child) => PauseHost(
            onLeave: ({required bool keepProgress}) async =>
                left.add(keepProgress),
            child: child!,
          ),
          home: const Scaffold(
            backgroundColor: Colors.black,
            body: TopBar(bookButton: SizedBox(width: 44, height: 44)),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('the door is in the top bar, next to the pause button',
      (tester) async {
    await pump(tester, const Size(1280, 800));
    expect(find.byKey(GameExitButton.buttonKey), findsOneWidget);
    expect(find.byKey(PauseButton.buttonKey), findsOneWidget);
    expect(
        tester.getCenter(find.byKey(GameExitButton.buttonKey)).dx,
        greaterThan(tester.getCenter(find.byKey(PauseButton.buttonKey)).dx));
  });

  testWidgets('a tap on the door pauses and asks; Stay goes back',
      (tester) async {
    await pump(tester, const Size(1280, 800));
    await tester.tap(find.byKey(GameExitButton.buttonKey));
    await tester.pump();
    expect(PauseController.instance.paused, isTrue);
    expect(find.byKey(ExitVeil.veilKey), findsOneWidget);
    expect(find.byKey(PauseVeil.resumeKey), findsNothing);
    await tester.tap(find.byKey(ExitVeil.stayKey));
    await tester.pump();
    expect(PauseController.instance.paused, isFalse);
    expect(find.byKey(ExitVeil.veilKey), findsNothing);
    expect(left, isEmpty);
  });

  testWidgets('Save and leave keeps the progress', (tester) async {
    await pump(tester, const Size(1280, 800));
    await tester.tap(find.byKey(GameExitButton.buttonKey));
    await tester.pump();
    await tester.tap(find.byKey(ExitVeil.saveKey));
    await tester.pump();
    expect(left, [true]);
    expect(PauseController.instance.paused, isFalse);
  });

  testWidgets('Leave without saving erases it', (tester) async {
    await pump(tester, const Size(1280, 800));
    await tester.tap(find.byKey(GameExitButton.buttonKey));
    await tester.pump();
    await tester.tap(find.byKey(ExitVeil.discardKey));
    await tester.pump();
    expect(left, [false]);
  });

  testWidgets('the plain pause still shows the resume button', (tester) async {
    await pump(tester, const Size(1280, 800));
    await tester.tap(find.byKey(PauseButton.buttonKey));
    await tester.pump();
    expect(find.byKey(PauseVeil.resumeKey), findsOneWidget);
    expect(find.byKey(ExitVeil.veilKey), findsNothing);
    PauseController.instance.resume();
    await tester.pump();
  });

  for (final size in const [Size(320, 640), Size(390, 844), Size(844, 390)]) {
    testWidgets(
        'rubber ${size.width.toInt()}x${size.height.toInt()}: the bar and the question fit',
        (tester) async {
      await pump(tester, size);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(GameExitButton.buttonKey));
      await tester.pump();
      expect(tester.takeException(), isNull);
      for (final k in [ExitVeil.saveKey, ExitVeil.discardKey, ExitVeil.stayKey]) {
        final r = tester.getRect(find.byKey(k));
        expect(r.left >= 0 && r.right <= size.width, isTrue, reason: '$k $r');
        expect(r.top >= 0 && r.bottom <= size.height, isTrue, reason: '$k $r');
      }
      PauseController.instance.resume();
      await tester.pump();
    });
  }
}
