// The idle hint on the fake clock: nothing at 5 s 999 ms, the hand at 6 s,
// any input restarts the count, one spoken repeat per idle period.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/widgets/play/idle_hint_layer.dart';

const Rect _target = Rect.fromLTWH(100, 100, 40, 40);

Widget _app({
  Rect? target = _target,
  bool bubble = false,
  bool active = true,
  required VoidCallback onSpeak,
}) =>
    MaterialApp(
      home: IdleHintLayer(
        targetRect: target,
        helperBubbleOpen: bubble,
        active: active,
        onSpeak: onSpeak,
        child: const ColoredBox(color: Colors.black),
      ),
    );

Finder get _hand => find.byType(AnimatedOpacity);

bool _shown(WidgetTester t) {
  final f = _hand;
  return f.evaluate().isNotEmpty && t.widget<AnimatedOpacity>(f).opacity == 1;
}

Future<void> _end(WidgetTester t) => t.pumpWidget(const SizedBox());

void main() {
  const ms = Duration(milliseconds: 1);

  testWidgets('no hand at 5 s 999 ms, the hand at 6 s 0 ms', (tester) async {
    var spoken = 0;
    await tester.pumpWidget(_app(onSpeak: () => spoken++));
    await tester.pump(ms * 5999);
    expect(_shown(tester), isFalse);
    expect(spoken, 0);
    await tester.pump(ms * 1);
    expect(_shown(tester), isTrue);
    expect(spoken, 1);
    await _end(tester);
  });

  testWidgets('any tap hides the hand within 300 ms and restarts the count',
      (tester) async {
    var spoken = 0;
    await tester.pumpWidget(_app(onSpeak: () => spoken++));
    await tester.pump(ms * 6000);
    expect(_shown(tester), isTrue);
    await tester.tapAt(const Offset(400, 400));
    await tester.pump(ms * 300);
    expect(_shown(tester), isFalse);
    await tester.pump(ms * 5699);
    expect(_shown(tester), isFalse);
    await tester.pump(ms * 1);
    expect(_shown(tester), isTrue);
    await _end(tester);
  });

  testWidgets('an input at 4 s moves the hand to 10 s', (tester) async {
    await tester.pumpWidget(_app(onSpeak: () {}));
    await tester.pump(ms * 4000);
    await tester.tapAt(const Offset(400, 400));
    await tester.pump(ms * 5999);
    expect(_shown(tester), isFalse);
    await tester.pump(ms * 1);
    expect(_shown(tester), isTrue);
    await _end(tester);
  });

  testWidgets('a drag and a key press also restart the count', (tester) async {
    await tester.pumpWidget(_app(onSpeak: () {}));
    await tester.pump(ms * 5000);
    await tester.dragFrom(const Offset(300, 300), const Offset(40, 0));
    await tester.pump(ms * 5999);
    expect(_shown(tester), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(ms * 5999);
    expect(_shown(tester), isFalse);
    await tester.pump(ms * 1);
    expect(_shown(tester), isTrue);
    await _end(tester);
  });

  testWidgets('the spoken repeat comes once per idle period', (tester) async {
    var spoken = 0;
    await tester.pumpWidget(_app(onSpeak: () => spoken++));
    await tester.pump(const Duration(seconds: 30));
    expect(spoken, 1);
    await tester.tapAt(const Offset(400, 400));
    await tester.pump(const Duration(seconds: 6));
    expect(spoken, 2);
    await tester.pump(const Duration(seconds: 30));
    expect(spoken, 2);
    await _end(tester);
  });

  testWidgets('with the helper bubble open the hand shows but nothing is said',
      (tester) async {
    var spoken = 0;
    await tester.pumpWidget(_app(bubble: true, onSpeak: () => spoken++));
    await tester.pump(ms * 6000);
    expect(_shown(tester), isTrue);
    expect(spoken, 0);
    await tester.pumpWidget(_app(bubble: false, onSpeak: () => spoken++));
    await tester.pump(ms * 10);
    expect(spoken, 1);
    await _end(tester);
  });

  testWidgets('with no target there is no hand, the repeat is still said, '
      'and the count restarts after the bubble closes', (tester) async {
    var spoken = 0;
    await tester.pumpWidget(_app(target: null, onSpeak: () => spoken++));
    await tester.pump(ms * 6000);
    expect(_hand, findsNothing);
    expect(spoken, 1);
    // The repeat opens a bubble, then it closes.
    await tester.pumpWidget(
        _app(target: null, bubble: true, onSpeak: () => spoken++));
    await tester.pumpWidget(
        _app(target: null, bubble: false, onSpeak: () => spoken++));
    await tester.pump(ms * 5999);
    expect(spoken, 1);
    await tester.pump(ms * 1);
    expect(spoken, 2);
    await _end(tester);
  });

  testWidgets('the hand follows a target that changes while idle',
      (tester) async {
    await tester.pumpWidget(_app(onSpeak: () {}));
    await tester.pump(ms * 6000);
    await tester.pumpWidget(
        _app(target: const Rect.fromLTWH(300, 300, 40, 40), onSpeak: () {}));
    await tester.pump(const Duration(milliseconds: 600));
    expect(_shown(tester), isTrue);
    final tl = tester.getTopLeft(find.byType(AnimatedPositioned));
    expect(tl.dy, closeTo(320, 1));
    await _end(tester);
  });

  testWidgets('an inactive layer shows and says nothing', (tester) async {
    var spoken = 0;
    await tester.pumpWidget(_app(active: false, onSpeak: () => spoken++));
    await tester.pump(const Duration(seconds: 20));
    expect(_shown(tester), isFalse);
    expect(spoken, 0);
    await tester.pumpWidget(_app(active: true, onSpeak: () => spoken++));
    await tester.pump(ms * 5999);
    expect(_shown(tester), isFalse);
    await tester.pump(ms * 1);
    expect(_shown(tester), isTrue);
    await _end(tester);
  });

  testWidgets('taps still reach the screen under the layer', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: IdleHintLayer(
        targetRect: _target,
        onSpeak: () {},
        child: Center(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      ),
    ));
    await tester.tap(find.byType(GestureDetector));
    expect(taps, 1);
    await _end(tester);
  });
}
