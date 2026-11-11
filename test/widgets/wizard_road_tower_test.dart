// Task 7.1 (R15.1): the Wizard's tower. Fade-in, the Wizard's bubble, the four
// spell cards, the wobble of a wrong card, and the way from the right card
// through flash, mist, footprints and camera slide to the three gates.
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/tower_spell_choice.dart';
import 'package:hex_and_herb/widgets/glow_mist.dart';
import 'package:hex_and_herb/widgets/tower_cards.dart';

import '../helpers/wizard_rig.dart';

const String _greeting =
    "Who's there at my door? Say the magic words, and I'll know if you're a friend!";
const Map<TowerCard, String> _cardTexts = {
  TowerCard.right: 'Moon and stars, light the way — a friend has come to stay!',
  TowerCard.wrongHide: 'Moon and stars, hide the way — a stranger came to play!',
  TowerCard.wrongRain: 'Sun and clouds, rain all day — a friend has gone away!',
  TowerCard.wrongClay: 'Moon and stars, fall and sway — turn the tower into clay!',
};
const String _vanished = 'He vanished! And the path… turns left!';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('fade-in shows only the picture, then the Wizard speaks',
      (tester) async {
    final rig = await pumpWizard(tester, _laptop);
    await tester.pump(const Duration(milliseconds: 16)); // the fade starts
    await tester.pump(const Duration(milliseconds: 500));
    final fade = tester.widget<FadeTransition>(
        find.descendant(
            of: find.byKey(const Key('wizard_tower')),
            matching: find.byType(FadeTransition)).first);
    expect(fade.opacity.value, inExclusiveRange(0.0, 1.0));
    expect(bubbleEntries(tester), isEmpty);
    expect(_card(TowerCard.right), findsNothing);
    expect(find.byType(CustomPaint).evaluate().where((e) {
      final w = e.widget as CustomPaint;
      return w.painter.runtimeType.toString() == 'BalconyLifePainter';
    }), isEmpty, reason: 'nothing but the picture until the fade has ended');

    await pumpFor(tester, rig.cfg.tower.fadeInMs, step: 50);
    await tester.pump(const Duration(milliseconds: 200));
    final entries = bubbleEntries(tester);
    expect(entries, hasLength(1));
    expect(entries.single.speaker, 'wizard');
    expect(entries.single.text, _greeting);
    expect(rig.voice.plays.where((p) => p == _voiceWizard), hasLength(1));
    expect(_card(TowerCard.right), findsNothing, reason: 'cards wait for the bubble');
    await leaveWizard(tester);
  });

  testWidgets('four cards in a shuffled order with the four exact texts',
      (tester) async {
    await pumpWizard(tester, _laptop);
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

  testWidgets('a wrong card wobbles 600 ms; the score and the cards stay',
      (tester) async {
    final rig = await pumpWizard(tester, _laptop, points: 7);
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
    expect(rig.ledger.score, 7);
    expect(rig.ledger.taken, isEmpty);

    // The player may pick again.
    await tester.tap(_card(TowerCard.wrongClay));
    await tester.pump(const Duration(milliseconds: 50));
    expect(rig.soundCount('spell_wrong'), 2);
    await tester.pump(const Duration(seconds: 1));
    expect(rig.ledger.score, 7);
    await leaveWizard(tester);
  });

  test('the wobble lasts 600 ms in the config', () {
    // The test above follows `wobbleMs`; this pins the author's value.
    final text =
        File('assets/data/scenes/wizard_road.json').readAsStringSync();
    final m = RegExp(r'"wobbleMs"\s*:\s*(\d+)').firstMatch(text)!;
    expect(int.parse(m.group(1)!), 600);
  });

  testWidgets(
      'the right card: flash, mist, apprentice, footprints, slide, three gates',
      (tester) async {
    final rig = await pumpWizard(tester, _laptop, points: 4);
    await _toCards(tester);
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(_card(TowerCard.right), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(rig.soundCount('veil_shimmer'), 1);
    expect(find.byType(WindowFlash), findsOneWidget);

    // Other cards take no more taps.
    await tester.tap(_card(TowerCard.wrongHide), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 50));
    expect(rig.soundCount('spell_wrong'), 0);

    // The flash ends; the mist comes and stays; the cards are gone.
    await tester.pump(Duration(milliseconds: rig.cfg.tower.window.flashMs + 100));
    expect(find.byType(WindowFlash), findsNothing);
    expect(find.byType(GlowMist), findsOneWidget);
    expect(_card(TowerCard.right), findsNothing);

    // The apprentice says his line (voice `apprentice_oh` is a line sound).
    await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 3000);
    final line = bubbleEntries(tester).single;
    expect(line.speaker, 'player');
    expect(line.lineKey, 'wizard_road_vanished');
    expect(line.text, _vanished);
    await tester.pump(const Duration(milliseconds: 100)); // voice starts after the frame
    expect(rig.voice.plays, contains('assets/audio/apprentice_oh.mp3'));

    // Footprints appear one by one; taps do not skip them.
    await tapThroughUntil(
        tester, () => find.byKey(const Key('wizard_footprints')).evaluate().isNotEmpty);
    expect(rig.soundCount('footsteps'), 1);
    await tester.tapAt(const Offset(600, 400));
    await pumpFor(tester, rig.cfg.tower.footprints.intervalMs * 2);
    expect(rig.soundCount('footsteps'), 1);
    expect(find.byType(GlowMist), findsOneWidget);

    // The camera slides and the star space opens with exactly three gates.
    await pumpUntil(tester, () => gateWindows().evaluate().isNotEmpty, 8000);
    await pumpFor(tester, 1500);
    expect(gateWindows(), findsNWidgets(3));
    expect(rig.soundCount('academy_chimes'), 1);
    expect(rig.ledger.score, 4);
    await leaveWizard(tester);
  });
}
