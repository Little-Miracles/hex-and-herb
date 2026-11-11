// Speech bubbles: one continuous outline with a tail, and text that is never
// cut, whatever the length of the translation.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/bubble_text.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/widgets/bubble_shape.dart';
import 'package:hex_and_herb/widgets/story_bubble.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';
import 'package:hex_and_herb/widgets/typewriter_text.dart';

const _dragon = SpeakerAnchor(
    onImage: true,
    x: 0.41,
    y: 0.43,
    side: 'left',
    color: Color(0xFFA97BEA),
    faceW: 0.16,
    faceH: 0.20);
const _keeper = SpeakerAnchor(
    onImage: true,
    x: 0.68,
    y: 0.42,
    side: 'right',
    color: Color(0xFF7DBE5A),
    faceW: 0.16,
    faceH: 0.20);
const _player = SpeakerAnchor(
    onImage: false,
    x: 0.5,
    y: 1.0,
    side: 'player',
    color: Color(0xFFFFC94D));

/// Makes [text] longer by [factor] the way a translation is: every word gets
/// extra letters (before its punctuation), the sentences stay the same.
String _stretch(String text, double factor, String filler) {
  final words = text.split(RegExp(r'\s+'));
  return words.map((w) {
    final m = RegExp(r'^(.*?)([.,!?…—:;]*)$').firstMatch(w)!;
    final core = m.group(1)!;
    final extra = (core.length * (factor - 1)).round();
    final more = List.generate(extra, (i) => filler[i % filler.length]).join();
    return '$core$more${m.group(2)}';
  }).join(' ');
}

List<String> _storyLines() {
  final json = jsonDecode(
          File('assets/data/crossroads_story.json').readAsStringSync())
      as Map<String, dynamic>;
  return [
    for (final v in (json['dialogue'] as Map<String, dynamic>).values)
      v.toString(),
  ];
}

Widget _harness(Key key, SpeakerAnchor anchor, String text, VoidCallback onDone) =>
    LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(
          home: Scaffold(
            body: BubbleStage(
              key: key,
              entries: [
                BubbleEntry(id: 1, text: text, anchor: anchor, onDone: onDone),
              ],
            ),
          ),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('bubble outline', () {
    const body = Rect.fromLTWH(100, 100, 300, 120);

    test('is one closed contour, with and without a tail', () {
      for (final tip in <Offset?>[
        null,
        const Offset(50, 160), // left
        const Offset(450, 150), // right
        const Offset(250, 300), // below
        const Offset(250, 20), // above
        const Offset(120, 400), // below, near the corner
      ]) {
        final metrics = bubblePath(body, tip).computeMetrics().toList();
        expect(metrics.length, 1, reason: 'tip $tip');
        expect(metrics.single.isClosed, isTrue, reason: 'tip $tip');
      }
    });

    test('the tail reaches the tip and grows out of the nearest edge', () {
      final cases = <Offset, BubbleTailSide>{
        const Offset(50, 160): BubbleTailSide.left,
        const Offset(450, 150): BubbleTailSide.right,
        const Offset(250, 300): BubbleTailSide.bottom,
        const Offset(250, 20): BubbleTailSide.top,
      };
      for (final e in cases.entries) {
        expect(bubbleTailSide(body, e.key), e.value);
        final bounds = bubblePath(body, e.key).getBounds();
        expect(bounds.inflate(0.5).contains(e.key), isTrue);
        // The outline touches the tip (it is the farthest point of the tail).
        final PathMetric m = bubblePath(body, e.key).computeMetrics().single;
        var nearest = double.infinity;
        for (var d = 0.0; d <= m.length; d += 0.5) {
          final p = m.getTangentForOffset(d)!.position;
          nearest = nearest < (p - e.key).distance ? nearest : (p - e.key).distance;
        }
        expect(nearest, lessThan(1.0), reason: 'tip ${e.key}');
        // The base lies on the edge, kept clear of the corners.
        final base = bubbleTailBase(body, e.key, e.value);
        expect(body.inflate(0.5).contains(base), isTrue);
      }
    });

    test('the tail base follows the speaker along the edge', () {
      final a = bubbleTailBase(body, const Offset(150, 300), BubbleTailSide.bottom);
      final b = bubbleTailBase(body, const Offset(350, 300), BubbleTailSide.bottom);
      expect(a.dx, lessThan(b.dx));
      expect(a.dy, body.bottom);
    });

    test('a tip inside the body gives the body alone', () {
      expect(bubbleTailSide(body, const Offset(200, 150)), BubbleTailSide.none);
    });
  });

  group('bubble pages', () {
    const style = TextStyle(fontSize: 19, height: 1.25);

    test('sentences split at . ! ? but not at an ellipsis', () {
      expect(splitSentences('Phew… I made it. Now the spell — I must not forget!'),
          ['Phew… I made it.', 'Now the spell — I must not forget!']);
      expect(splitSentences('Wait... what? Yes!'), ['Wait... what?', 'Yes!']);
    });

    test('pages hold every word once, in order, with no blank edges', () {
      const text = 'One two three. Four five six seven eight nine ten eleven '
          'twelve thirteen. Fourteen fifteen! Sixteen seventeen eighteen.';
      final pages = paginateBubble(text, style, 120);
      expect(pages.join(' ').split(' '), text.split(' '));
      for (final p in pages) {
        expect(p, p.trim());
        expect(p.contains('\n'), isFalse);
        expect(p.contains('  '), isFalse);
      }
    });
  });

  for (final entry in {
    'landscape': const Size(1280, 800),
    'phone portrait': const Size(400, 870),
  }.entries) {
    testWidgets('no line of the story is clipped (${entry.key})', (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      final size = entry.value;
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const top = TopBar.barHeight + 8;

      final variants = <String, String Function(String)>{
        'English': (t) => t,
        'Ukrainian length': (t) => _stretch(t, 1.3, 'eniya'),
        'German length': (t) => _stretch(t, 1.4, 'ungen'),
      };
      var runs = 0;
      for (final anchor in [_dragon, _keeper, _player]) {
        for (final line in _storyLines()) {
          for (final v in variants.entries) {
            final text = v.value(line);
            final label = '${entry.key} / ${v.key} / ${anchor.side}: $text';
            var done = false;
            await tester.pumpWidget(_harness(
                ValueKey('run${runs++}'), anchor, text, () => done = true));
            await tester.pump(const Duration(milliseconds: 300));

            final seen = <String>[];
            for (var guard = 0; guard < 40 && !done; guard++) {
              final shown =
                  tester.widget<TypewriterText>(find.byType(TypewriterText)).text;
              // Reveal the whole page (a short one may be typed already: a
              // tap then would go on to the next page).
              final next = find.byIcon(Icons.play_arrow_rounded).hitTestable();
              if (next.evaluate().isEmpty) {
                await tester.tap(find.byKey(const ValueKey('bubble_body_1')));
                await tester.pump(const Duration(milliseconds: 50));
              }
              expect(next, findsOneWidget, reason: 'no next button: $label');

              final bubble = tester.getRect(find.byKey(const ValueKey('bubble_rect_1')));
              final bodyBox = find.byKey(const ValueKey('bubble_body_1'));
              final bodyRect = tester.getRect(bodyBox);
              final paragraph = tester.renderObject<RenderParagraph>(
                  find.descendant(of: bodyBox, matching: find.byType(RichText)).first);

              // The whole page is inside the text area, which is inside the
              // bubble, which is on the screen below the top bar.
              expect(paragraph.size.height, lessThanOrEqualTo(bodyRect.height + 0.5),
                  reason: 'text taller than its box: $label');
              expect(paragraph.size.width, lessThanOrEqualTo(bodyRect.width + 0.5),
                  reason: label);
              expect(bubble.inflate(0.5).contains(bodyRect.topLeft) &&
                      bubble.inflate(0.5).contains(bodyRect.bottomRight),
                  isTrue,
                  reason: 'text outside the bubble: $label');
              expect(bubble.left, greaterThanOrEqualTo(0), reason: label);
              expect(bubble.right, lessThanOrEqualTo(size.width), reason: label);
              expect(bubble.top, greaterThanOrEqualTo(top - 0.5), reason: label);
              expect(bubble.bottom, lessThanOrEqualTo(size.height), reason: label);
              // No blank lines, no blank edges.
              expect(shown, shown.trim(), reason: label);
              expect(shown.contains('\n') || shown.contains('  '), isFalse,
                  reason: label);
              seen.add(shown);

              await tester.pump(const Duration(milliseconds: 50));
              await tester.tap(next);
              await tester.pump(const Duration(milliseconds: 300));
            }
            expect(done, isTrue, reason: 'pages did not end: $label');
            // Nothing lost, nothing cut mid-word, order kept.
            expect(seen.join(' ').split(' '), text.split(' '), reason: label);
            for (final p in seen) {
              expect(p.split(' ').length, greaterThan(0));
            }
          }
        }
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }
}
