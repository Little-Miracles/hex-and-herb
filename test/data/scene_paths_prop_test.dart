import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/game/path_choice.dart';
import 'package:hex_and_herb/widgets/path_clip_player.dart';

import '../helpers/prop_test.dart';

void main() {
  // Feature: recipe-and-path-choice, Property 9
  // **Validates: Requirements 6.1, 6.3, 6.4**
  propTest('Property 9: frame patterns expand to the numbered files',
      (random) {
    final g = Gen(random);
    final dir = '${g.word()}/${g.word()}';
    final name = g.word();
    final ext = g.pick(['webp', 'png', 'jpg']);
    final a = g.intInRange(1, 99);
    final b = g.intInRange(a, 99);
    // The first bound sets the width: "01" pads to 2, "1" does not pad.
    final padded = g.boolean() && a < 10;
    final first = padded ? '0$a' : '$a';
    final width = first.length;
    final pattern = '$dir/${name}_{$first..$b}.$ext';

    final paths = expandFramePattern(pattern);

    expect(paths.length, b - a + 1);
    for (var i = 0; i < paths.length; i++) {
      final n = (a + i).toString().padLeft(width, '0');
      expect(paths[i], '$dir/${name}_$n.$ext');
      expect(paths[i].contains('{'), isFalse);
      expect(paths[i].contains('}'), isFalse);
    }
  });

  group('real crossroads.json', () {
    late Map<String, dynamic> paths;

    setUpAll(() {
      final json = jsonDecode(
              File('assets/data/scenes/crossroads.json').readAsStringSync())
          as Map<String, dynamic>;
      paths = json['paths'] as Map<String, dynamic>;
    });

    test('the two signs use 30-frame patterns at 6 fps with their routes', () {
      final expected = {
        'path_yaga': ('assets/images/crossroads/path_yaga_{01..30}.webp',
            '/yaga'),
        'path_wizard': ('assets/images/crossroads/path_wizard_{01..30}.webp',
            '/wizard'),
      };
      for (final e in expected.entries) {
        final m = paths[e.key] as Map<String, dynamic>;
        expect(m['frames'], e.value.$1);
        expect((m['fps'] as num).toDouble(), 6.0);
        expect(m['then'], e.value.$2);
        final frames = expandFramePattern(m['frames'] as String);
        expect(frames.length, 30);
        expect(frames.first, endsWith('_01.webp'));
        expect(frames.last, endsWith('_30.webp'));
      }
    });

    test('light points are fractions inside 0..1', () {
      for (final id in ['path_yaga', 'path_wizard']) {
        final light = (paths[id] as Map<String, dynamic>)['light'] as List;
        expect(light, isNotEmpty);
        for (final p in light) {
          final x = (p[0] as num).toDouble();
          final y = (p[1] as num).toDouble();
          expect(x, inInclusiveRange(0.0, 1.0));
          expect(y, inInclusiveRange(0.0, 1.0));
        }
      }
    });

    test('all 60 frame files exist', () {
      var count = 0;
      for (final id in ['path_yaga', 'path_wizard']) {
        final m = paths[id] as Map<String, dynamic>;
        for (final f in expandFramePattern(m['frames'] as String)) {
          expect(File(f).existsSync(), isTrue, reason: 'missing $f');
          count++;
        }
      }
      expect(count, 60);
    });
  });

  // Feature: recipe-and-path-choice, Property 10
  // **Validates: Requirements 5.13, 5.15**
  testWidgets('Property 10: a missing frame never stops the clip',
      (tester) async {
    late BuildContext context;
    await tester.pumpWidget(Builder(builder: (c) {
      context = c;
      return const SizedBox.shrink();
    }));

    for (var i = 0; i < 100; i++) {
      final random = Random(42 + i);
      final g = Gen(random);
      final count = g.intInRange(0, 40);
      final frames = [for (var k = 1; k <= count; k++) 'clip/frame_$k.webp'];
      // Any subset fails: none, some or all.
      final mode = g.intInRange(0, 2);
      final failing = <String>{
        for (final f in frames)
          if (mode == 1 ? false : (mode == 2 ? true : g.boolean())) f,
      };

      final probed = <String>[];
      final result = await decodableFrames(
        context,
        frames,
        probe: (p) async {
          probed.add(p);
          return !failing.contains(p);
        },
      );

      final reason = 'iteration $i (seed ${42 + i})';
      expect(result, [for (final f in frames) if (!failing.contains(f)) f],
          reason: reason);
      expect(probed, frames, reason: reason);

      // The run reaches exactly one route, also for an empty list.
      final choice = PathChoice()..unlock();
      choice.tap(g.boolean() ? PathChoice.yaga : PathChoice.wizard);
      if (result.isEmpty) {
        choice.clipSkipped();
      } else {
        choice.lightReachedForest();
        choice.clipFinished();
      }
      // Repeated completions are no-ops.
      choice.clipFinished();
      choice.clipSkipped();
      expect(choice.routesStarted, 1, reason: reason);
      expect(choice.phase, PathPhase.leaving, reason: reason);
      choice.routeOpened();
      expect(choice.phase, PathPhase.done, reason: reason);
    }
  });
}
