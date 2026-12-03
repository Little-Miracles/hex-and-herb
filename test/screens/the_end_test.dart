// The last scene: the quill clip, the parchment and the manuscript, the
// collapse into a point, "To be continued…" and the two buttons. Every wait
// is a pump with a duration (never pumpAndSettle).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/demo_done.dart';
import 'package:hex_and_herb/data/session_flag.dart';
import 'package:hex_and_herb/data/the_end_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hex_and_herb/game/academy_cards.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/treasure_vault.dart';
import 'package:hex_and_herb/screens/the_end_screen.dart';

import '../helpers/quiet_fonts.dart';

class _Rig {
  _Rig(this.cfg);
  final TheEndConfig cfg;
  int resets = 0;
}

Future<void> _advance(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<_Rig> _pump(WidgetTester tester,
    {Size size = const Size(1280, 800), bool? playAgain}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final loaded = (await tester.runAsync(() => TheEndConfig.load()))!;
  final cfg = playAgain == null ? loaded : loaded.withPlayAgain(playAgain);
  final rig = _Rig(cfg);
  await tester.pumpWidget(LanguageScope(
    notifier: LanguageState(),
    child: MaterialApp(
      initialRoute: '/the-end',
      routes: {
        '/the-end': (_) => TheEndScreen(
              config: cfg,
              preload: false,
              resetter: () async => rig.resets++,
            ),
        '/': (_) => const Scaffold(key: ValueKey('title_probe')),
      },
    ),
  ));
  await tester.pump(const Duration(milliseconds: 100));
  return rig;
}

bool _onScreen(Rect r, Size s) =>
    r.left >= -1 &&
    r.top >= -1 &&
    r.right <= s.width + 1 &&
    r.bottom <= s.height + 1;

/// True when the line is fully written (no mask or opacity on it).
bool _written(int i) =>
    find.byKey(TheEndScreen.lineDoneKey(i)).evaluate().isNotEmpty;

/// Skips to the end of the story with taps, then waits for the buttons.
Future<void> _toButtons(WidgetTester tester, _Rig rig) async {
  await _advance(tester, 2200);
  await tester.tapAt(const Offset(5, 5)); // skips the clip
  await _advance(tester, 1000);
  await tester.tapAt(const Offset(5, 5)); // skips the reading
  await _advance(tester, 1700 + 1000 + 900 + 1300 + 3000 + 800);
  expect(find.byKey(TheEndScreen.backKey), findsOneWidget);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('the last scene takes the open mark off', (tester) async {
    await quietFonts(() async {
      SharedPreferences.setMockInitialValues({SessionFlag.prefsKey: true});
      await _pump(tester);
      await tester.runAsync(() => Future<void>.delayed(
          const Duration(milliseconds: 100)));
      expect(await tester.runAsync(SessionFlag.isOpen), isFalse);
    });
  });

  testWidgets('the phases follow the timings of the data file', (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester);
      final cfg = rig.cfg;
      expect(cfg.clipFrames, 54);
      expect(cfg.lines.length, 4);
      var now = 100; // ms since the screen started (the pump above)
      // Waits (in 50 ms steps) until [done]; the time it took must lie
      // between [at] and [at] + 450 ms: every controller of the chain
      // notices its end on the next frame, so the delays add up a little.
      Future<void> at(String what, int expectedMs, bool Function() done) async {
        while (!done() && now < expectedMs + 2000) {
          await tester.pump(const Duration(milliseconds: 50));
          now += 50;
        }
        expect(done(), isTrue, reason: what);
        expect(now, greaterThanOrEqualTo(expectedMs - 50), reason: what);
        expect(now, lessThanOrEqualTo(expectedMs + 450), reason: what);
      }

      bool has(Key k) => find.byKey(k).evaluate().isNotEmpty;
      double dot(int i) =>
          tester.widget<Opacity>(find.byKey(TheEndScreen.dotKey(i))).opacity;
      // 1. The quill clip: 54 frames at 12 fps = 4.5 s (cut before the letters).
      expect(has(TheEndScreen.clipKey), isTrue);
      expect(has(TheEndScreen.parchmentKey), isFalse);
      // 2. The parchment cross-fades in over the last frame (0.8 s).
      await at('parchment', 4600, () => has(TheEndScreen.parchmentKey));
      expect(has(TheEndScreen.clipKey), isTrue);
      await at('clip gone', 5400, () => !has(TheEndScreen.clipKey));
      // 3. The lines are typed word by word, one line after another.
      const typingStarts = 5400;
      final line0 = typingStarts + cfg.lineEndMs(cfg.lines, 0);
      final line3 = typingStarts + cfg.lineEndMs(cfg.lines, 3);
      expect(_written(0), isFalse);
      await at('line 0', line0, () => _written(0));
      expect(_written(3), isFalse);
      await at('line 3', line3, () => _written(3));
      for (var i = 0; i < 4; i++) {
        expect(_written(i), isTrue, reason: 'line $i');
      }
      expect(find.text(cfg.lines[0]), findsOneWidget);
      // 4. The reading is held for 3 s, then the collapse (1.6 s).
      final collapse = line3 + cfg.hold.inMilliseconds;
      await at('collapse', collapse, () => has(TheEndScreen.collapseKey));
      expect(has(TheEndScreen.pointKey), isFalse);
      // 5. The point blinks on the black (1 s).
      await at('point', collapse + 1600, () => has(TheEndScreen.pointKey));
      expect(has(TheEndScreen.collapseKey), isFalse);
      expect(has(TheEndScreen.toBeKey), isFalse);
      // 6. "To be continued" fades in, then the dots one by one.
      await at(
          'to be continued', collapse + 2600, () => has(TheEndScreen.toBeKey));
      expect(has(TheEndScreen.pointKey), isFalse);
      expect(find.text('To be continued'), findsOneWidget);
      expect([dot(0), dot(1), dot(2)], [0, 0, 0]);
      await at('dot 1', collapse + 3900, () => dot(0) == 1);
      expect([dot(1), dot(2)], [0, 0]);
      await at('dot 2', collapse + 4300, () => dot(1) == 1);
      await at('dot 3', collapse + 4700, () => dot(2) == 1);
      // 7. Three seconds after the last dot the button. The game is a
      // demo (1 Dec): only "Back to title", no "Play again".
      expect(has(TheEndScreen.backKey), isFalse);
      await at('buttons', collapse + 7700, () => has(TheEndScreen.backKey));
      expect(has(TheEndScreen.playAgainKey), isFalse);
      expect(find.text('Play again'), findsNothing);
      expect(find.text('Back to title'), findsOneWidget);
    });
  });

  testWidgets('a tap skips the clip only after the first 2 seconds',
      (tester) async {
    await quietFonts(() async {
      await _pump(tester);
      await _advance(tester, 1500);
      await tester.tapAt(const Offset(5, 5));
      await _advance(tester, 200);
      expect(find.byKey(TheEndScreen.parchmentKey), findsNothing);
      await _advance(tester, 700); // 2.4 s
      await tester.tapAt(const Offset(5, 5));
      await _advance(tester, 200);
      expect(find.byKey(TheEndScreen.parchmentKey), findsOneWidget);
    });
  });

  testWidgets('a tap during the reading starts the collapse', (tester) async {
    await quietFonts(() async {
      await _pump(tester);
      await _advance(tester, 2300);
      await tester.tapAt(const Offset(5, 5));
      await _advance(tester, 1000);
      expect(find.byKey(TheEndScreen.collapseKey), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await _advance(tester, 300);
      expect(find.byKey(TheEndScreen.collapseKey), findsOneWidget);
      // It shrinks to the centre point while it spins.
      // (The corner of the picture moves towards the centre.)
      const centre = Offset(640, 400);
      double corner() =>
          (tester.getTopLeft(find.byKey(TheEndScreen.parchmentKey)) - centre)
              .distance;
      final a = corner();
      await _advance(tester, 900);
      expect(corner(), lessThan(a * 0.8));
    });
  });

  testWidgets('opening the last scene marks the demo as done', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await quietFonts(() async {
      await _pump(tester);
      await _advance(tester, 300);
      expect(await tester.runAsync(DemoDone.isDone), isTrue);
    });
  });

  testWidgets('the first last scene fills the vault; a replay never changes it',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = AcademyCardsStore.instance;
    await tester.runAsync(store.reset);
    await tester.runAsync(() => store.add('dragon'));
    await tester.runAsync(() => store.add('yaga'));
    addTearDown(() => store.reset());
    await quietFonts(() async {
      await _pump(tester);
      await _advance(tester, 300);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      expect(await tester.runAsync(TreasureVault.load), {'dragon', 'yaga'});
      await tester.pumpWidget(const SizedBox());
      // The replay: other cards (none) are taken, the last scene opens again.
      await tester.runAsync(store.reset);
      await tester.runAsync(() => store.add('mage'));
      await _pump(tester);
      await _advance(tester, 300);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      expect(await tester.runAsync(TreasureVault.load), {'dragon', 'yaga'});
    });
  });
  testWidgets('by default there is no Play again', (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester);
      await _toButtons(tester, rig);
      expect(find.byKey(TheEndScreen.playAgainKey), findsNothing);
    });
  });

  testWidgets(
      'Play again (when switched on) is left of Back to title, '
      'resets and goes to the title', (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, playAgain: true);
      await _toButtons(tester, rig);
      expect(tester.getCenter(find.byKey(TheEndScreen.playAgainKey)).dx,
          lessThan(tester.getCenter(find.byKey(TheEndScreen.backKey)).dx));
      expect(find.text('Play again'), findsOneWidget);
      await tester.tap(find.byKey(TheEndScreen.playAgainKey));
      await _advance(tester, 500);
      expect(rig.resets, 1);
      expect(find.byKey(const ValueKey('title_probe')), findsOneWidget);
    });
  });

  testWidgets('Back to title keeps the progress', (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester);
      await _toButtons(tester, rig);
      await tester.tap(find.byKey(TheEndScreen.backKey));
      await _advance(tester, 500);
      expect(rig.resets, 0);
      expect(find.byKey(const ValueKey('title_probe')), findsOneWidget);
    });
  });

  testWidgets('the manuscript box is glued to the picture on a laptop',
      (tester) async {
    await quietFonts(() async {
      await _pump(tester);
      await _advance(tester, 2300);
      await tester.tapAt(const Offset(5, 5));
      await _advance(tester, 1000);
      // 1280 x 800: the square picture is 1280 wide, 240 px cut at the top.
      final r = tester.getRect(find.byKey(TheEndScreen.textBoxKey));
      const pad = 800 * 0.02;
      expect(r.left, closeTo(0.27 * 1280 + pad, 0.5));
      expect(r.right, closeTo(0.73 * 1280 - pad, 0.5));
      // The top of the open part: -240 + 0.20 * 1280 = 16, plus the padding.
      expect(r.top, closeTo(16 + pad, 0.5));
      // The bottom of the open part: -240 + 0.72 * 1280, less the padding.
      expect(r.bottom, closeTo(-240 + 0.72 * 1280 - pad, 0.5));
    });
  });

  for (final size in const [Size(390, 844), Size(844, 390), Size(1280, 800)]) {
    testWidgets(
        'rubber ${size.width.toInt()}x${size.height.toInt()}: text and buttons fit',
        (tester) async {
      await quietFonts(() async {
        final rig = await _pump(tester, size: size);
        await _advance(tester, 2300);
        await tester.tapAt(const Offset(5, 5));
        await _advance(tester, 6000); // fade and all four lines
        final box = tester.getRect(find.byKey(TheEndScreen.textBoxKey));
        expect(_onScreen(box, size), isTrue, reason: 'box $box');
        for (var i = 0; i < 4; i++) {
          final r = tester.getRect(find.byKey(TheEndScreen.lineKey(i)));
          expect(_onScreen(r, size), isTrue, reason: 'line $i $r');
          expect(box.inflate(1).contains(r.topLeft), isTrue, reason: 'line $i');
          expect(box.inflate(1).contains(r.bottomRight), isTrue,
              reason: 'line $i');
        }
        await tester.tapAt(const Offset(5, 5));
        await _advance(tester, 1700 + 1000 + 900 + 1300 + 3000 + 800);
        for (final k in [TheEndScreen.backKey]) {
          final r = tester.getRect(find.byKey(k));
          expect(_onScreen(r, size), isTrue, reason: '$k $r');
          expect(r.height, greaterThanOrEqualTo(43.5));
        }
        final toBe = tester.getRect(find.byKey(TheEndScreen.toBeKey));
        expect(_onScreen(toBe, size), isTrue);
        expect(rig.resets, 0);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
