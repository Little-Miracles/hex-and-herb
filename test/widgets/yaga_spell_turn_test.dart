// "The hut does not turn": at real browser sizes the glade opens, the right
// spell card is tapped and the hut_turn frames must start.
//
// The cause found: the turn waited for ALL 50 turn frames to decode, with no
// limit. When one frame's decode never finished, the spell prompt was gone
// and nothing happened (only a tiny spinner) for as long as the page stayed
// open. The hut now turns with the frames that are ready after
// `glade.turnWaitMaxMs`. The stalled-frame tests below fail on the old code.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/spell_choice.dart';

import '../helpers/road_rig.dart';

const List<Size> _browserSizes = [Size(1032, 1574), Size(390, 844)];

final Finder _turn = find.byKey(const ValueKey('hut_turn'));

/// Opens the glade and waits for the four cards.
Future<RoadRig> _toCards(WidgetTester tester, Size size,
    {Future<bool> Function(String path)? probe}) async {
  final rig = await pumpRoad(tester, size, probe: probe);
  await pumpFor(tester, 3500); // the three creatures come down
  await pullRightCreature(tester, rig);
  await pumpUntil(tester, () => find.byKey(const Key('road_spell_cards')).evaluate().isNotEmpty, 40000);
  expect(find.byKey(const Key('road_spell_cards')), findsOneWidget,
      reason: 'the four spell cards should appear');
  return rig;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in _browserSizes) {
    final name = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('$name: the right card starts the hut_turn frames',
        (tester) async {
      final rig = await _toCards(tester, size);
      expect(_turn, findsNothing);
      // The card is on screen and fully inside it.
      final card = cardFinder(SpellCardId.right);
      expect(card, findsOneWidget);
      expect(tester.getRect(card).left, greaterThanOrEqualTo(0));
      expect(tester.getRect(card).right, lessThanOrEqualTo(size.width));
      await tester.tap(card);
      await pumpFor(tester, rig.cfg.glade.spellCards.glowMs + 800);
      expect(_turn, findsOneWidget, reason: 'hut_turn frames should play');
      expect(rig.sounds, contains('assets/audio/hut_stomp.mp3'));
      await leaveRoad(tester);
    });

    testWidgets(
        '$name: a turn frame whose decode never finishes does not freeze '
        'the hut', (tester) async {
      final rig = await _toCards(tester, size,
          probe: (p) => p.contains('hut_turn_11')
              ? Completer<bool>().future // never completes
              : Future<bool>.value(true));
      await tester.tap(cardFinder(SpellCardId.right));
      await pumpFor(
          tester,
          rig.cfg.glade.spellCards.glowMs +
              rig.cfg.glade.turnWaitMaxMs +
              1000);
      expect(_turn, findsOneWidget,
          reason: 'the hut turns with the frames that are ready');
      expect(rig.sounds, contains('assets/audio/hut_stomp.mp3'));
      await leaveRoad(tester);
    });
  }
}
