// Task 7.2 (R15.2, R15.3): the three gates of the star space. Holding the
// Right_Window opens the laboratory; letting go early resets the hold and
// shows the hint; the counter climbs in steps of 10; a second finger, leaving
// the window, the timeout and the sizes are checked too.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/round_logic.dart';
import 'package:hex_and_herb/game/yaga_trip.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/widgets/candle_timer.dart';
import 'package:hex_and_herb/widgets/gate_stage.dart';
import 'package:hex_and_herb/widgets/gate_window.dart';
import 'package:hex_and_herb/widgets/hint_and_candle.dart';
import 'package:hex_and_herb/widgets/placeholder_asset.dart';

import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);
const Size _phone = Size(360, 640);
const String _holdHint = 'Hold until 100%!';
const String _labPicture = 'assets/images/wizard_road/wizard_lab_inside.webp';

RoundLogic _round(WidgetTester tester) =>
    tester.widget<GateStage>(find.byType(GateStage)).round;

Finder _hit(int i) => find.byKey(GateStage.hitKey(i));

GateWindow _window(WidgetTester tester, int i) =>
    tester.widget<GateWindow>(find.byKey(GateStage.gateKey(i)));

/// Opens the star space and waits until the Round is running.
Future<RoundLogic> _toGates(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 16));
  await pumpUntil(
      tester,
      () =>
          find.byType(GateStage).evaluate().isNotEmpty &&
          _round(tester).phase == GatePhase.running,
      5000,
      step: 50);
  expect(_round(tester).phase, GatePhase.running);
  return _round(tester);
}

/// The percent shown in the held window (null when no counter is shown).
int? _shownPercent(WidgetTester tester) {
  int? found;
  for (var i = 0; i < 3; i++) {
    final p = _window(tester, i).percent;
    if (p != null) found = p;
  }
  return found;
}

double _candle(WidgetTester tester) =>
    tester.widget<CandleTimer>(find.byKey(HintAndCandle.candleKey)).fraction;

/// Presses the middle of gate [i] and keeps the finger down.
Future<TestGesture> _press(WidgetTester tester, int i) =>
    tester.startGesture(tester.getCenter(_hit(i)));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('holding the Right_Window for 2.0 s opens the castle, and the door leads to the laboratory',
      (tester) async {
    final rig = await pumpWizard(tester, _laptop, startAtStarSpace: true);
    final round = await _toGates(tester);
    expect(round.rightGate, Gate.star);

    final g = await _press(tester, Gate.star.index);
    await pumpFor(tester, 1900, step: 50);
    expect(round.phase, GatePhase.running, reason: 'not yet at 2.0 s');
    await pumpFor(tester, 300, step: 50);
    expect(round.phase, GatePhase.opened);
    expect(rig.soundCount('veil_shimmer'), 1);
    expect(rig.ledger.taken, isEmpty);
    await g.up();

    // The castle opens, the Wizard asks, the right words, the door, then
    // the laboratory (it may wait for its picture).
    await castleToLab(tester);
    await pumpFor(tester, 1200);
    expect(rig.routes.names, contains(kLabRoute));
    expect(find.byType(WizardLabScreen), findsOneWidget);
    final pictures = find.byWidgetPredicate((w) =>
        w is Image &&
        w.image is AssetImage &&
        (w.image as AssetImage).assetName == _labPicture);
    expect(pictures, findsOneWidget);
    expect(find.byType(PlaceholderWidget), findsNothing);
    await leaveWizard(tester);
  });

  testWidgets('one line above the gates helps a thinking player', (tester) async {
    await pumpWizard(tester, _laptop, startAtStarSpace: true);
    await _toGates(tester);
    final clue = find.byKey(GateStage.clueKey);
    expect(clue, findsOneWidget);
    expect(find.text('The Wizard reads the stars…'), findsOneWidget);
    final clueRect = tester.getRect(clue);
    for (var i = 0; i < 3; i++) {
      expect(clueRect.bottom,
          lessThanOrEqualTo(tester.getRect(find.byKey(GateStage.gateKey(i))).top));
    }
    await leaveWizard(tester);
  });

  testWidgets('the gates always lead to their own place and the config says so',
      (tester) async {
    final rig = await pumpWizard(tester, _laptop, startAtStarSpace: true);
    final round = await _toGates(tester);
    expect(rig.cfg.gateMap, kDefaultGateMap);
    expect(round.gateMap, kDefaultGateMap);
    expect(round.rightGate, Gate.star);
    await leaveWizard(tester);
  });

  testWidgets('after two misses the Star gate is marked, and the count is kept '
      'for the whole trip', (tester) async {
    await pumpWizard(tester, _laptop, startAtStarSpace: true);
    final round = await _toGates(tester);
    expect(round.starHintOn, isFalse);
    expect(_window(tester, Gate.star.index).hinted, isFalse);
    await leaveWizard(tester);

    // Two misses happened on this trip, then the player came back.
    YagaTrip.instance
      ..addMiss()
      ..addMiss();
    final rig2 = await makeWizardRig(tester, _laptop);
    YagaTrip.instance
      ..addMiss()
      ..addMiss();
    await tester.pumpWidget(wizardApp(
        roadScreen(rig2, startAtStarSpace: true), rig2));
    final again = await _toGates(tester);
    expect(again.tripMisses, 2);
    expect(again.starHintOn, isTrue);
    for (final g in Gate.values) {
      expect(_window(tester, g.index).hinted, g == Gate.star);
    }
    await leaveWizard(tester);
  });

  testWidgets('letting go at 50% resets the hold, shows the hint, the Round goes on',
      (tester) async {
    final rig =
        await pumpWizard(tester, _laptop, startAtStarSpace: true, points: 6);
    final round = await _toGates(tester);
    final wrong = Gate.comet.index;

    final g = await _press(tester, wrong);
    await pumpFor(tester, 1050, step: 50);
    expect(round.percent, 50);
    expect(_shownPercent(tester), 50);
    final candleBefore = _candle(tester);
    await g.up();
    await tester.pump(const Duration(milliseconds: 100));

    expect(round.percent, 0);
    expect(round.held, isNull);
    expect(round.phase, GatePhase.running);
    expect(_shownPercent(tester), isNull);
    expect(bubbleEntries(tester).map((e) => e.text), contains(_holdHint));
    // No outcome screen, no point lost, the candle keeps burning.
    expect(rig.routes.names, isNot(contains(kLabRoute)));
    expect(rig.soundCount('spell_wrong'), 0);
    expect(rig.ledger.score, 6);
    expect(find.byKey(const Key('wizard_black_flash')), findsOneWidget);
    await pumpFor(tester, 500);
    expect(_candle(tester), lessThan(candleBefore));
    expect(gateWindows(), findsNWidgets(3));
    await leaveWizard(tester);
  });

  testWidgets('the counter climbs in steps of 10 and never drops', (tester) async {
    await pumpWizard(tester, _laptop, startAtStarSpace: true);
    await _toGates(tester);
    final right = _round(tester).rightGate!;
    final wrong = Gate.values.firstWhere((g) => g != right);

    final g = await _press(tester, wrong.index);
    final seen = <int>[];
    for (var t = 0; t < 1800; t += 20) {
      await tester.pump(const Duration(milliseconds: 20));
      final p = _shownPercent(tester);
      if (p != null) seen.add(p);
    }
    expect(seen, isNotEmpty);
    expect(seen.every((p) => p % 10 == 0 && p >= 0 && p <= 100), isTrue);
    for (var i = 1; i < seen.length; i++) {
      expect(seen[i], greaterThanOrEqualTo(seen[i - 1]));
    }
    expect(seen.toSet().length, greaterThan(5), reason: 'it passes many steps');
    await g.up();
    await leaveWizard(tester);
  });

  testWidgets('a second finger on another gate does nothing', (tester) async {
    await pumpWizard(tester, _laptop, startAtStarSpace: true);
    final round = await _toGates(tester);

    final first = await _press(tester, 0);
    await pumpFor(tester, 400, step: 50);
    final second = await _press(tester, 1);
    await pumpFor(tester, 400, step: 50);
    expect(round.held, Gate.moon);
    expect(_window(tester, 1).percent, isNull);
    expect(_window(tester, 0).percent, isNotNull);
    expect(round.percent, 40);
    await second.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(round.held, Gate.moon, reason: 'the held gate is untouched');
    await first.up();
    await leaveWizard(tester);
  });

  testWidgets('moving off the gate cancels the hold', (tester) async {
    await pumpWizard(tester, _laptop, startAtStarSpace: true);
    final round = await _toGates(tester);

    final g = await _press(tester, 0);
    await pumpFor(tester, 600, step: 50);
    expect(round.percent, greaterThan(0));
    await g.moveTo(const Offset(5, 400));
    await tester.pump(const Duration(milliseconds: 50));
    expect(round.percent, 0);
    expect(round.held, isNull);
    expect(round.phase, GatePhase.running);
    expect(bubbleEntries(tester).map((e) => e.text), contains(_holdHint));
    await g.up();

    // A new press is accepted at once and starts at 0%.
    final again = await _press(tester, 2);
    await tester.pump(const Duration(milliseconds: 50));
    expect(round.held, Gate.comet);
    expect(round.percent, 0);
    await again.up();
    await leaveWizard(tester);
  });

  testWidgets('the candle running out reshuffles the gates and costs nothing',
      (tester) async {
    final rig = await pumpWizard(tester, _laptop,
        startAtStarSpace: true, points: 5);
    final round = await _toGates(tester);
    final seconds = rig.cfg.starSpace.candleSeconds;
    expect(round.roundsStarted, 1);

    // Hold a gate when the time runs out: the hold is dropped (it would only
    // have reached 100% half a second after the candle).
    await pumpFor(tester, seconds * 1000 - 1500, step: 100);
    final g = await _press(tester, 0);
    await pumpFor(tester, 1700, step: 100);
    expect(round.timeouts, 1);
    expect(round.percent, 0);
    expect(round.held, isNull);
    expect(rig.soundCount('wind_howl'), 1);
    expect(rig.ledger.score, 5);
    expect(round.roundsCompleted, 0);
    expect(round.roundsStarted, 2, reason: 'a new Round, the same gates');
    await g.up();

    // The gates flicker out and three new ones come back; the candle is full.
    await pumpUntil(tester, () => _candle(tester) > 0.9, 4000, step: 50);
    expect(gateWindows(), findsNWidgets(3));
    expect(_candle(tester), greaterThan(0.9));
    expect(rig.routes.names, isNot(contains(kLabRoute)));
    await leaveWizard(tester);
  });

  for (final size in const [_laptop, _phone]) {
    testWidgets(
        'hold areas are at least 44x44 and nothing overlaps or is cut off at '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await pumpWizard(tester, size, startAtStarSpace: true);
      await _toGates(tester);
      await tester.pump(const Duration(milliseconds: 300));

      final screen = Offset.zero & size;
      final named = <String, Rect>{};
      for (var i = 0; i < 3; i++) {
        final hit = tester.getRect(_hit(i));
        expect(hit.width, greaterThanOrEqualTo(44), reason: 'hit $i');
        expect(hit.height, greaterThanOrEqualTo(44), reason: 'hit $i');
        named['gate $i'] = tester.getRect(find.byKey(GateStage.gateKey(i)));
      }
      final words = find.byType(GateWord);
      expect(words, findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        named['word $i'] = tester.getRect(words.at(i));
      }
      named['hint'] = tester.getRect(find.byKey(HintAndCandle.hintKey));
      named['candle'] = tester.getRect(find.byKey(HintAndCandle.candleKey));

      for (final e in named.entries) {
        expect(e.value.left, greaterThanOrEqualTo(screen.left), reason: e.key);
        expect(e.value.top, greaterThanOrEqualTo(screen.top), reason: e.key);
        expect(e.value.right, lessThanOrEqualTo(screen.right), reason: e.key);
        expect(e.value.bottom, lessThanOrEqualTo(screen.bottom),
            reason: e.key);
      }
      final keys = named.keys.toList();
      for (var a = 0; a < keys.length; a++) {
        for (var b = a + 1; b < keys.length; b++) {
          final ra = named[keys[a]]!;
          final rb = named[keys[b]]!;
          expect(ra.overlaps(rb), isFalse,
              reason: '${keys[a]} $ra overlaps ${keys[b]} $rb');
        }
      }
      await leaveWizard(tester);
    });
  }
}
