// Spec game-start, task 7.7: FrameAnimationWidget.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/widgets/frame_animation.dart';
import 'package:hex_and_herb/widgets/placeholder_asset.dart';

const List<String> _missing = [
  'assets/images/none/frame_01.webp',
  'assets/images/none/frame_02.webp',
  'assets/images/none/frame_03.webp',
];

/// Lets the (failing) precache finish with real time, then runs the ticker.
Future<void> _start(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// Precaching a missing file is reported to FlutterError.onError (the widget
/// itself ignores it and shows the placeholder). Expected here, so only that
/// report is let through silently.
void _ignorePrecacheReports() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('assets/images/none/')) {
      return;
    }
    previous?.call(details);
  };
  addTearDown(() => FlutterError.onError = previous);
}

void main() {
  testWidgets('missing frame assets show the labeled placeholder',
      (tester) async {
    _ignorePrecacheReports();
    await tester.pumpWidget(MaterialApp(
      home: FrameAnimationWidget(
        frames: _missing,
        fps: 10,
        placeholderColor: Colors.teal,
        placeholderLabel: 'Dragon',
      ),
    ));
    await _start(tester);
    await tester.pump(const Duration(milliseconds: 500));
    final placeholder = find.byType(PlaceholderWidget);
    expect(placeholder, findsOneWidget);
    expect(tester.widget<PlaceholderWidget>(placeholder).label, 'Dragon');
    expect(tester.widget<PlaceholderWidget>(placeholder).color, Colors.teal);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('onComplete fires once after the last frame when loop is false',
      (tester) async {
    _ignorePrecacheReports();
    var done = 0;
    await tester.pumpWidget(MaterialApp(
      home: FrameAnimationWidget(
        frames: _missing,
        fps: 10,
        loop: false,
        onComplete: () => done++,
      ),
    ));
    // Nothing is complete before the frames are ready.
    expect(done, 0);
    await _start(tester);
    // 3 frames at 10 fps: the last one shows 200 ms after the ticker starts.
    await tester.pump(const Duration(milliseconds: 500));
    expect(done, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(done, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a looping animation never completes', (tester) async {
    _ignorePrecacheReports();
    var done = 0;
    await tester.pumpWidget(MaterialApp(
      home: FrameAnimationWidget(
        frames: _missing,
        fps: 10,
        onComplete: () => done++,
      ),
    ));
    await _start(tester);
    await tester.pump(const Duration(seconds: 2));
    expect(done, 0);
    await tester.pumpWidget(const SizedBox());
  });
}
