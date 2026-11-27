// The Wizard's road, new order: veil -> footprints -> star space -> castle and
// spell cards -> blinking door -> lab. The castle is hidden under the veil
// until the right gate; the door is tappable only after the right words.
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/game/round_logic.dart';
import 'package:hex_and_herb/game/tower_spell_choice.dart';
import 'package:hex_and_herb/game/wizard_road_order.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/screens/wizard_road_screen.dart'
    show wizardRevisitGreetingKey;
import 'package:hex_and_herb/widgets/balcony_bats.dart';
import 'package:hex_and_herb/widgets/castle_veil.dart';
import 'package:hex_and_herb/widgets/cover_frames.dart';
import 'package:hex_and_herb/widgets/gate_stage.dart';
import 'package:hex_and_herb/widgets/glow_mist.dart';
import 'package:hex_and_herb/widgets/tower_cards.dart';

import '../helpers/paint_probe.dart';
import '../helpers/wizard_rig.dart';

const String _greeting =
    "Who's there at my door? Read the spell, and I'll know if you're a friend!";
const Map<TowerCard, String> _cardTexts = {
  TowerCard.right: 'Moon and stars, light the way — a friend has come to stay!',
  TowerCard.wrongHide: 'Moon and stars, hide the way — someone new came to play!',
  TowerCard.wrongRain: 'Sun and clouds, rain all day — a friend has gone away!',
  TowerCard.wrongClay: 'Moon and stars, fall and sway — turn the tower into clay!',
};
const String _voiceWizard = 'assets/audio/voice_wizard.mp3';

const Size _laptop = Size(1280, 800);

Finder _card(TowerCard c) => find.byKey(TowerCards.keyOf(c));

/// The text printed inside one card.
String _cardText(WidgetTester tester, TowerCard c) => tester
    .widgetList<RichText>(
        find.descendant(of: _card(c), matching: find.byType(RichText)))
    .map((w) => w.text.toPlainText())
    .join(' ');

/// Taps through the Wizard's bubble until the cards are on screen.
Future<void> _toCards(WidgetTester tester) async {
  await tapThroughUntil(
      tester, () => _card(TowerCard.right).evaluate().isNotEmpty);
}

/// The real config, read without touching the voice queue.
Future<WizardRoadConfig> _loadConfig(WidgetTester tester) async {
  final result = await tester
      .runAsync(() => WizardRoadConfig.load(reload: true, source: null));
  return result!.config!;
}

Finder get _veil => find.byKey(const Key('wizard_veil'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the order of the stages is pinned', () {
    expect(kWizardStageOrder, [
      WizardStage.veil,
      WizardStage.footprints,
      WizardStage.starSpace,
      WizardStage.castle,
      WizardStage.door,
      WizardStage.lab,
    ]);
    expect(nextWizardStage(WizardStage.veil), WizardStage.footprints);
    expect(nextWizardStage(WizardStage.starSpace), WizardStage.castle);
    expect(nextWizardStage(WizardStage.door), WizardStage.lab);
    expect(nextWizardStage(WizardStage.lab), isNull);
    // The side branches are not part of the normal visit.
    expect(kWizardStageOrder, isNot(contains(WizardStage.wrongRun)));
    expect(kWizardStageOrder, isNot(contains(WizardStage.yagaOutcome)));
  });

  test('the castle is visible only from the castle stage on', () {
    for (final st in [
      WizardStage.veil,
      WizardStage.footprints,
      WizardStage.starSpace,
    ]) {
      expect(castleVisibleIn(st), isFalse, reason: st.name);
    }
    for (final st in [WizardStage.castle, WizardStage.door, WizardStage.lab]) {
      expect(castleVisibleIn(st), isTrue, reason: st.name);
    }
  });

  test('the door is tappable only in the door stage after the right words', () {
    for (final st in WizardStage.values) {
      expect(doorTappable(st, wordsRight: false), isFalse, reason: st.name);
      expect(doorTappable(st, wordsRight: true), st == WizardStage.door,
          reason: st.name);
    }
  });

  testWidgets('the veil covers the whole castle on every screen shape',
      (tester) async {
    final veil = (await _loadConfig(tester)).tower.veil;
    // Points of the castle in the picture: spires, balcony, wings, door.
    const castle = [
      Offset(0.65, 0.04), Offset(0.62, 0.27), Offset(0.60, 0.47),
      Offset(0.41, 0.55), Offset(0.88, 0.50), Offset(0.50, 0.20),
      Offset(0.80, 0.15), Offset(0.45, 0.40), Offset(0.86, 0.40),
    ];
    for (final size in const [Size(1280, 800), Size(390, 844), Size(844, 390)]) {
      final map = CoverMapper(size);
      final c = map.toScreen(veil.anchor.x, veil.anchor.y);
      final box = Size(veil.width * map.side, veil.height * map.side);
      final topLeft = c - Offset(box.width / 2, box.height / 2);
      for (final phase in [0.0, 0.3, 0.6, 0.9]) {
        final px = await paintToPixels(
            tester,
            CastleVeilPainter(
              spin: AlwaysStoppedAnimation<double>(phase),
              pull: kAlwaysDismissedAnimation,
              blow: kAlwaysDismissedAnimation,
              sparkles: veil.sparkles,
            ),
            box);
        for (final p in castle) {
          final at = map.toScreen(p.dx, p.dy) - topLeft;
          final x = at.dx.round().clamp(0, px.width - 1);
          final y = at.dy.round().clamp(0, px.height - 1);
          expect(at.dx >= 0 && at.dy >= 0 && at.dx < box.width && at.dy < box.height,
              isTrue,
              reason: '$p outside the veil at $size');
          expect(px.rgba[(y * px.width + x) * 4 + 3], 255,
              reason: '$p shows through at $size, phase $phase');
        }
      }
    }
  });

  testWidgets('the veil blows away: it gets thinner as blow grows',
      (tester) async {
    final veil = (await _loadConfig(tester)).tower.veil;
    const box = Size(400, 300);
    var last = 256;
    for (final blow in [0.0, 0.3, 0.6, 0.9]) {
      final px = await paintToPixels(
          tester,
          CastleVeilPainter(
            spin: const AlwaysStoppedAnimation<double>(0.2),
            pull: kAlwaysDismissedAnimation,
            blow: AlwaysStoppedAnimation<double>(blow),
            sparkles: veil.sparkles,
          ),
          box);
      final a = px.rgba[(150 * px.width + 200) * 4 + 3];
      expect(a, lessThanOrEqualTo(last));
      last = a;
    }
    expect(last, lessThan(60));
  });

  testWidgets('road start: veil, no castle life, no bubble, footprints follow',
      (tester) async {
    final rig = await pumpWizard(tester, _laptop);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 500));
    expect(_veil, findsOneWidget);
    expect(find.byType(BalconyBats), findsNothing);
    expect(bubbleEntries(tester), isEmpty);
    expect(_card(TowerCard.right), findsNothing);
    expect(castleDoor(), findsNothing);

    // Footprints come one by one; taps change nothing.
    await pumpUntil(
        tester,
        () => find.byKey(const Key('wizard_footprints')).evaluate().isNotEmpty,
        4000,
        step: 50);
    expect(rig.soundCount('footsteps'), 1);
    await tester.tapAt(const Offset(640, 300));
    await pumpFor(tester, rig.cfg.tower.footprints.intervalMs * 2);
    expect(rig.soundCount('footsteps'), 1);
    expect(_veil, findsOneWidget);
    expect(bubbleEntries(tester), isEmpty, reason: 'nobody speaks on the road');
    expect(find.byType(BalconyBats), findsNothing);
    await leaveWizard(tester);
  });

  testWidgets('the veil pulls the player into the star space with three gates',
      (tester) async {
    final rig = await pumpWizard(tester, _laptop, points: 4);
    await pumpUntil(tester, () => gateWindows().evaluate().isNotEmpty, 12000,
        step: 50);
    await pumpFor(tester, 1500);
    expect(gateWindows(), findsNWidgets(3));
    expect(rig.soundCount('academy_chimes'), 1);
    expect(rig.ledger.score, 4);
    expect(_card(TowerCard.right), findsNothing, reason: 'cards wait for the gate');
    expect(bubbleEntries(tester), isEmpty);
    await leaveWizard(tester);
  });

  testWidgets(
      'right gate: castle opens, Wizard asks, cards, right words, door, lab',
      (tester) async {
    final rig = await pumpWizard(tester, _laptop);
    await pumpUntil(tester, () => gateWindows().evaluate().isNotEmpty, 12000,
        step: 50);
    await pumpFor(tester, 1500);
    expect(_veil, findsNothing, reason: 'the castle is hidden: the star space');

    final g = await tester.startGesture(
        tester.getCenter(find.byKey(GateStage.hitKey(Gate.star.index))));
    await pumpFor(tester, 2400, step: 50);
    await g.up();

    // The coloured light fades, the castle appears, the veil blows away.
    await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 8000,
        step: 50);
    expect(_veil, findsNothing);
    expect(find.byType(BalconyBats), findsOneWidget);
    final entries = bubbleEntries(tester);
    expect(entries.single.speaker, 'wizard');
    expect(entries.single.text, _greeting);
    expect(entries.single.anchor.faceW, greaterThan(0));
    expect(entries.single.anchor.faceH, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 200));
    expect(rig.voice.plays.where((p) => p == _voiceWizard), hasLength(1));
    expect(castleDoor(), findsNothing, reason: 'no door before the words');

    await _toCards(tester);
    await tester.pump(const Duration(milliseconds: 100));
    // A wrong card does not open the door.
    await tester.tap(_card(TowerCard.wrongHide));
    await pumpFor(tester, 800, step: 50);
    expect(castleDoor(), findsNothing);
    // 10 at the start, +1 for the right gate, -1 for the wrong spell.
    expect(rig.ledger.score, 10, reason: 'a wrong spell costs one point');

    // The right words: pop, the Wizard hides, the door blinks.
    await tester.tap(_card(TowerCard.right), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(WindowFlash), findsOneWidget);
    expect(castleDoor(), findsNothing, reason: 'not yet: the pop goes first');
    // He says "come up", then hides; the door blinks after his line.
    await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 3000,
        step: 50);
    expect(bubbleEntries(tester).single.speaker, 'wizard');
    expect(castleDoor(), findsNothing, reason: 'not before his line');
    await tapThroughUntil(
        tester, () => castleDoor().evaluate().isNotEmpty);
    expect(castleDoor(), findsOneWidget);
    expect(find.byKey(const Key('wizard_puff')), findsOneWidget);
    // Under the puff the tower with an empty balcony fades in: the Wizard
    // is really gone, not just covered.
    expect(find.byKey(const Key('wizard_tower_background_empty')),
        findsOneWidget);
    expect(_card(TowerCard.right), findsNothing);
    final size = tester.getSize(castleDoor());
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));

    // Tap the door: the lab.
    await tester.tap(castleDoor());
    await pumpUntil(
        tester, () => find.byType(WizardLabScreen).evaluate().isNotEmpty, 8000,
        step: 100);
    expect(rig.routes.names, contains(kLabRoute));
    expect(find.byType(WizardLabScreen), findsOneWidget);
    await leaveWizard(tester);
  });

  testWidgets('debug jump: castle opened, the Wizard asks, spell cards',
      (tester) async {
    await pumpWizard(tester, _laptop, startAtCastle: true);
    await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 3000,
        step: 50);
    expect(_veil, findsNothing);
    expect(gateWindows(), findsNothing);
    expect(bubbleEntries(tester).single.text, _greeting);
    await _toCards(tester);
    expect(_card(TowerCard.right), findsOneWidget);
    await leaveWizard(tester);
  });

  testWidgets('four cards in a shuffled order with the four exact texts',
      (tester) async {
    await pumpWizard(tester, _laptop, startAtCastle: true);
    await _toCards(tester);
    await tester.pump(const Duration(milliseconds: 100));

    final choice = tester.widget<TowerCards>(find.byType(TowerCards)).choice;
    expect(choice.order.toSet(), TowerCard.values.toSet());
    for (final c in TowerCard.values) {
      expect(_card(c), findsOneWidget);
      expect(_cardText(tester, c), _cardTexts[c]);
      final r = tester.getRect(_card(c));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(_laptop.width));
      expect(r.bottom, lessThanOrEqualTo(_laptop.height));
    }
    // The cards stand in the order of `choice.order`, top to bottom.
    final tops = [for (final c in choice.order) tester.getTopLeft(_card(c)).dy];
    expect(tops, [...tops]..sort());
    await leaveWizard(tester);
  });

  test('the card order is shuffled: seeds give different orders', () {
    final orders = {
      for (var s = 0; s < 20; s++)
        TowerSpellChoice(random: Random(s)).order.join(',')
    };
    expect(orders.length, greaterThan(1));
  });

  testWidgets('a wrong card wobbles 600 ms and costs one point once per card',
      (tester) async {
    final rig = await pumpWizard(tester, _laptop, points: 7, startAtCastle: true);
    await _toCards(tester);
    await tester.pump(const Duration(milliseconds: 100));
    final before = {
      for (final c in TowerCard.values) c: tester.getCenter(_card(c))
    };

    await tester.tap(_card(TowerCard.wrongHide));
    await tester.pump(const Duration(milliseconds: 16)); // the wobble starts
    await tester.pump(const Duration(milliseconds: 50));
    expect(rig.soundCount('spell_wrong'), 1);
    expect(tester.getCenter(_card(TowerCard.wrongHide)).dx,
        isNot(before[TowerCard.wrongHide]!.dx),
        reason: 'the tapped card swings sideways');
    for (final c in TowerCard.values) {
      expect(_card(c), findsOneWidget);
    }

    // Taps while it wobbles do nothing and play no second sound.
    await tester.tap(_card(TowerCard.wrongRain), warnIfMissed: false);
    await tester.tap(_card(TowerCard.right), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 100));
    expect(rig.soundCount('spell_wrong'), 1);
    expect(rig.soundCount('veil_shimmer'), 0, reason: 'the right card was ignored');
    final choice = tester.widget<TowerCards>(find.byType(TowerCards)).choice;
    expect(choice.wobbling, TowerCard.wrongHide);

    // After 600 ms in total the card rests where it was.
    await tester.pump(Duration(milliseconds: rig.cfg.tower.wobbleMs));
    await tester.pump(const Duration(milliseconds: 50));
    expect(choice.wobbling, isNull);
    for (final c in TowerCard.values) {
      expect(tester.getCenter(_card(c)), before[c], reason: c.name);
    }
    // A wrong spell costs one point (author, 20 Nov).
    expect(rig.ledger.score, 6);
    expect(rig.ledger.taken.length, 1);

    // The player may pick again.
    await tester.tap(_card(TowerCard.wrongClay));
    await tester.pump(const Duration(milliseconds: 50));
    expect(rig.soundCount('spell_wrong'), 2);
    await tester.pump(const Duration(seconds: 1));
    expect(rig.ledger.score, 5, reason: 'another wrong card, another point');
    // The same wrong card again is free.
    await tester.tap(_card(TowerCard.wrongClay));
    await tester.pump(const Duration(seconds: 1));
    expect(rig.ledger.score, 5);
    await leaveWizard(tester);
  });

  test('a return trip greets with a "you again?" line, in order', () {
    expect(wizardRevisitGreetingKey(1), 'wizard_revisit_1');
    expect(wizardRevisitGreetingKey(2), 'wizard_revisit_2');
    expect(wizardRevisitGreetingKey(3), 'wizard_revisit_3');
    expect(wizardRevisitGreetingKey(4), 'wizard_revisit_1');
    expect(wizardRevisitGreetingKey(0), 'wizard_revisit_1');
    final text =
        File('assets/data/scenes/wizard_road.json').readAsStringSync();
    for (final k in ['wizard_revisit_1', 'wizard_revisit_2',
        'wizard_revisit_3', 'wizard_come_up']) {
      expect(text, contains('"$k"'), reason: k);
    }
  });

  test('the wobble lasts 600 ms in the config', () {
    // The test above follows `wobbleMs`; this pins the author's value.
    final text =
        File('assets/data/scenes/wizard_road.json').readAsStringSync();
    final m = RegExp(r'"wobbleMs"\s*:\s*(\d+)').firstMatch(text)!;
    expect(int.parse(m.group(1)!), 600);
  });

  test('the road config pins the veil, the door and the face', () {
    final text =
        File('assets/data/scenes/wizard_road.json').readAsStringSync();
    expect(text, contains('"veil"'));
    expect(text, isNot(contains('"mist": { "anchor": [0.62')));
  });
}
