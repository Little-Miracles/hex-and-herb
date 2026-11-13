// The goal line and the play hud: text, place under the top bar, no overlap
// with the strip, visible above a bubble, wrapping, ticks, kept text.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/play_clear_config.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/widgets/play/goal_line_bar.dart';
import 'package:hex_and_herb/widgets/play/play_hud.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';

import '../../helpers/quiet_fonts.dart';

const Key _stripKey = Key('strip');
const Key _bubbleKey = Key('bubble');

Widget _app({
  required String? text,
  List<bool> ticks = const [],
  bool strip = false,
  bool bubble = false,
}) {
  return LanguageScope(
    notifier: LanguageState(),
    child: MaterialApp(
      home: Scaffold(
        body: Stack(
          children: [
            if (bubble)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 300,
                child: Container(key: _bubbleKey, color: Colors.purple),
              ),
            PlayHud(
              stepText: text,
              ticks: ticks,
              strip: strip
                  ? const SizedBox(key: _stripKey, width: 120, height: 48)
                  : null,
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _size(WidgetTester t, Size s) async {
  await t.binding.setSurfaceSize(s);
  addTearDown(() => t.binding.setSurfaceSize(null));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  const text = 'Put the herbs into the pot.';

  for (final size in const [Size(1280, 800), Size(390, 844)]) {
    testWidgets('shows its text fully inside the screen at $size',
        (tester) async {
      await quietFonts(() async {
        await _size(tester, size);
        await tester.pumpWidget(_app(text: text));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text(text), findsOneWidget);
        final r = tester.getRect(find.byType(GoalLineBar));
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(size.width));
        // 0 to 8 px under the top bar.
        final gap = r.top - TopBar.barHeight;
        expect(gap, inInclusiveRange(0, 8));
      });
    });
  }

  testWidgets('strip sits below the line with a gap of at least 4 px',
      (tester) async {
    await quietFonts(() async {
      await _size(tester, const Size(390, 844));
      await tester.pumpWidget(_app(text: text, strip: true));
      await tester.pump(const Duration(milliseconds: 400));
      final line = tester.getRect(find.byType(GoalLineBar));
      final strip = tester.getRect(find.byKey(_stripKey));
      expect(strip.top - line.bottom, greaterThanOrEqualTo(4));
    });
  });

  testWidgets('the line stays visible above an open bubble', (tester) async {
    await quietFonts(() async {
      await _size(tester, const Size(390, 844));
      await tester.pumpWidget(_app(text: text, bubble: true));
      await tester.pump(const Duration(milliseconds: 400));
      final line = find.byType(GoalLineBar);
      // The hud is the later child of the stack, so it is painted last: the
      // topmost hit at the line centre is not hidden by the bubble.
      final centre = tester.getCenter(line);
      expect(tester.getRect(find.byKey(_bubbleKey)).contains(centre), isTrue);
      final stack = tester.widget<Stack>(find.byType(Stack).first);
      final order = stack.children.map((c) => c.runtimeType).toList();
      expect(order.indexOf(PlayHud), greaterThan(order.indexOf(Positioned)));
    });
  });

  testWidgets('wraps to at most 2 lines on a narrow phone', (tester) async {
    await quietFonts(() async {
      await _size(tester, const Size(390, 844));
      await tester.pumpWidget(_app(text: 'Stir.'));
      await tester.pump(const Duration(milliseconds: 400));
      final oneLine =
          tester.renderObject<RenderParagraph>(find.text('Stir.')).size.height;
      const long = 'Add the starlight to the pot.';
      await tester.pumpWidget(_app(text: long));
      await tester.pump(const Duration(milliseconds: 400));
      final box = tester.renderObject<RenderParagraph>(find.text(long));
      expect(box.size.height, lessThanOrEqualTo(oneLine * 2 + 1));
      expect(box.size.height, greaterThan(oneLine * 1.5));
    });
  });

  testWidgets('a missing step text keeps the previous line', (tester) async {
    await quietFonts(() async {
      await _size(tester, const Size(1280, 800));
      await tester.pumpWidget(_app(text: text));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpWidget(_app(text: null));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(text), findsOneWidget);
    });
  });

  testWidgets('no earlier text shows the author marker unchanged',
      (tester) async {
    await quietFonts(() async {
      await _size(tester, const Size(1280, 800));
      await tester.pumpWidget(_app(text: null));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('TODO: text from author'), findsOneWidget);
    });
  });

  testWidgets('the text changes within 300 ms', (tester) async {
    await quietFonts(() async {
      await _size(tester, const Size(1280, 800));
      await tester.pumpWidget(_app(text: text));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpWidget(_app(text: 'Stir the pot.'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Stir the pot.'), findsOneWidget);
      expect(find.text(text), findsNothing);
    });
  });

  testWidgets('the tick glyph becomes a painted box and the sentence stays whole',
      (tester) async {
    await quietFonts(() async {
      await _size(tester, const Size(1280, 800));
      const goal = "Bring \u2610 herbs and \u2610 starlight.";
      await tester.pumpWidget(_app(text: goal, ticks: const [true, false]));
      await tester.pump(const Duration(milliseconds: 400));
      final boxes = find.byWidgetPredicate(
          (w) => w is CustomPaint && w.key is ValueKey<bool>);
      expect(boxes, findsNWidgets(2));
      expect((tester.widget<CustomPaint>(boxes.at(0)).key as ValueKey<bool>).value,
          isTrue);
      expect((tester.widget<CustomPaint>(boxes.at(1)).key as ValueKey<bool>).value,
          isFalse);
      expect(find.textContaining('herbs and', findRichText: true),
          findsOneWidget);
    });
  });

  test('config defaults match the data file shape', () {
    const c = PlayClearConfig();
    expect(c.goalGapPx, 4);
    expect(c.goalTopGapPx, inInclusiveRange(0, 8));
  });
}
