// The spell at the hut is a small choice game: four cards, one right.
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:hex_and_herb/data/languages.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/spell_choice.dart';
import 'package:hex_and_herb/services/translation_service.dart';
import 'package:hex_and_herb/widgets/spell_cards.dart';

import '../helpers/memory_ledger.dart';
import '../helpers/road_rig.dart';

const _size = Size(1032, 1574);

final Finder _turn = find.byKey(const ValueKey('hut_turn'));
final Finder _glade = find.byKey(const Key('road_glade'));

Future<RoadRig> _toCards(WidgetTester tester, {int seed = 3, int points = 10}) async {
  final rig = await pumpRoad(tester, _size, seed: seed, points: points);
  await pumpFor(tester, 3500);
  await pullRightCreature(tester, rig);
  await pumpUntil(tester,
      () => find.byKey(const Key('road_spell_cards')).evaluate().isNotEmpty,
      40000);
  expect(find.byKey(const Key('road_spell_cards')), findsOneWidget);
  return rig;
}

double _opacityOf(WidgetTester tester, SpellCardId id) => tester
    .widget<AnimatedOpacity>(find.ancestor(
        of: cardFinder(id), matching: find.byType(AnimatedOpacity)))
    .opacity;

SpellCardId get _someWrong => SpellCardId.wrongMoon;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('four cards with the author words, one right, order shuffled',
      (tester) async {
    final rig = await _toCards(tester);
    final texts = rig.cfg.texts;
    expect(texts['spell'],
        'Little hut, little hut, turn your face to me and your back to the forest!');
    expect(texts['spell_wrong_front'],
        'Little hut, little hut, turn your face to the forest and your back to me!');
    expect(texts['spell_wrong_moon'],
        'Little hut, little hut, turn your face to the sea and your back to the moon!');
    expect(texts['spell_wrong_hop'],
        'Little hut, little hut, hop on one leg and dance for me!');
    for (final id in SpellCardId.values) {
      expect(cardFinder(id), findsOneWidget);
    }
    expect(find.text(texts['spell']!), findsOneWidget);
    expect(find.text(texts['spell_wrong_hop']!), findsOneWidget);
    await leaveRoad(tester);

    // The order changes with the seed (shuffled every time).
    final orders = <String>{};
    for (var seed = 0; seed < 12; seed++) {
      orders.add(SpellChoice(
              ledger: MemoryLedger(3), random: Random(seed))
          .order
          .map((e) => e.name)
          .join(','));
    }
    expect(orders.length, greaterThan(3));
  });

  testWidgets('the right card glows, the other three fade, then the hut turns',
      (tester) async {
    final rig = await _toCards(tester);
    final base = rig.ledger.score; // the right rope already paid 1
    await tester.tap(cardFinder(SpellCardId.right));
    await tester.pump();
    expect(_turn, findsNothing, reason: 'the turn waits for the glow');
    await pumpFor(tester, 300);
    for (final id in SpellCardId.values) {
      expect(_opacityOf(tester, id), id == SpellCardId.right ? 1 : 0);
    }
    expect(find.byKey(const Key('road_spell_cards')), findsOneWidget);
    await pumpFor(tester, rig.cfg.glade.spellCards.glowMs + 500);
    expect(_turn, findsOneWidget);
    expect(rig.sounds, contains('assets/audio/hut_stomp.mp3'));
    expect(rig.sounds.where((p) => p.endsWith('hut_stomp.mp3')), hasLength(1));
    expect(rig.ledger.score, base + 1, reason: 'the right card pays 1');
    await leaveRoad(tester);
  });

  testWidgets('a wrong card costs exactly 1 point and keeps the glade',
      (tester) async {
    final rig = await _toCards(tester);
    final base = rig.ledger.score;
    await tester.tap(cardFinder(_someWrong));
    await pumpFor(tester, 100);
    expect(rig.ledger.score, base - 1);
    expect(_glade, findsOneWidget);
    expect(_turn, findsNothing);
    // The wrong card fades away, the other three stay.
    await pumpFor(tester, rig.cfg.glade.spellCards.fadeMs + 100);
    expect(_opacityOf(tester, _someWrong), 0);
    for (final id in SpellCardId.values.where((e) => e != _someWrong)) {
      expect(_opacityOf(tester, id), 1);
    }
    // Creak, then the witch cackles (one sound channel: in turn).
    expect(rig.sounds, contains('assets/audio/creak.mp3'));
    await pumpFor(tester, 2000);
    expect(rig.sounds, contains('assets/audio/laugh_witch_cackle.mp3'));
    expect(rig.sounds.indexOf('assets/audio/creak.mp3'),
        lessThan(rig.sounds.lastIndexOf('assets/audio/laugh_witch_cackle.mp3')));
    // One of the three apprentice lines is shown.
    final lines = [
      for (var i = 1; i <= 3; i++) rig.cfg.texts['apprentice_wrong_$i']!,
    ];
    final shown = lines.where((l) => find.text(l).evaluate().isNotEmpty);
    expect(shown, hasLength(1));
    await leaveRoad(tester);
  });

  testWidgets('the same wrong card cannot be tapped twice', (tester) async {
    final rig = await _toCards(tester);
    final base = rig.ledger.score;
    await tester.tap(cardFinder(_someWrong));
    await pumpFor(tester, 600);
    await tester.tap(cardFinder(_someWrong), warnIfMissed: false);
    await tester.tap(cardFinder(_someWrong), warnIfMissed: false);
    await pumpFor(tester, 600);
    expect(rig.ledger.score, base - 1, reason: 'a card costs a point once');
    expect(rig.ledger.taken, [1]);
    await leaveRoad(tester);
  });

  // The real journal lets the score go below 0; the test ledger stops at 0,
  // so this test starts high enough that no penalty is cut.
  testWidgets('each wrong card costs exactly 1; the right card still works',
      (tester) async {
    final rig = await _toCards(tester, points: 10);
    final base = rig.ledger.score;
    for (final id in [
      SpellCardId.wrongFront,
      SpellCardId.wrongMoon,
      SpellCardId.wrongHop
    ]) {
      await tester.tap(cardFinder(id));
      await pumpFor(tester, 500);
    }
    expect(rig.ledger.score, base - 3);
    expect(rig.ledger.taken, [1, 1, 1]);
    // The right card still works.
    await tester.tap(cardFinder(SpellCardId.right));
    await pumpFor(tester, rig.cfg.glade.spellCards.glowMs + 800);
    expect(_turn, findsOneWidget);
    await leaveRoad(tester);
  });

  testWidgets('a wrong card shakes the hut picture for the configured time',
      (tester) async {
    final rig = await _toCards(tester);
    final c = rig.cfg.glade.spellCards;
    double dx() {
      final t = find
          .descendant(of: _glade, matching: find.byType(Transform))
          .evaluate()
          .map((e) => (e.widget as Transform).transform.getTranslation().x)
          .fold<double>(0, (m, v) => v.abs() > m ? v.abs() : m);
      return t;
    }

    expect(dx(), 0);
    await tester.tap(cardFinder(_someWrong));
    var peak = 0.0;
    for (var t = 0; t < c.wobbleMs - 50; t += 30) {
      await tester.pump(const Duration(milliseconds: 30));
      if (dx() > peak) peak = dx();
    }
    expect(peak, greaterThan(0));
    expect(peak, lessThanOrEqualTo(c.wobblePx));
    await pumpFor(tester, 300);
    expect(dx(), 0, reason: 'the shake ends after wobbleMs');
    await leaveRoad(tester);
  });

  // Feature: yaga-road fixes, Property: the spell choice on the real screen.
  for (var seed = 1; seed <= 4; seed++) {
    testWidgets('random taps on the cards (seed $seed): one turn, exact loss',
        (tester) async {
      final random = Random(seed * 101);
      const start = 5;
      final rig = await _toCards(tester, seed: seed, points: start);
      final wrongBefore = <SpellCardId>{};
      var rightTapped = false;
      final taps = 2 + random.nextInt(8);
      for (var i = 0; i < taps && !rightTapped; i++) {
        final id = SpellCardId.values[random.nextInt(4)];
        await tester.tap(cardFinder(id), warnIfMissed: false);
        await pumpFor(tester, 100);
        if (id == SpellCardId.right) {
          rightTapped = true;
        } else {
          wrongBefore.add(id);
        }
        if (!rightTapped) expect(_turn, findsNothing);
      }
      if (!rightTapped) {
        await tester.tap(cardFinder(SpellCardId.right));
      }
      await pumpFor(tester, rig.cfg.glade.spellCards.glowMs + 800);
      expect(_turn, findsOneWidget);
      expect(rig.sounds.where((p) => p.endsWith('hut_stomp.mp3')), hasLength(1));
      // The right rope paid 1 before the cards, the right card pays 1.
      expect(rig.ledger.score, start + 1 - wrongBefore.length + 1);
      await leaveRoad(tester);
    });
  }

  testWidgets('the cards are sent to the translator as whole sentences',
      (tester) async {
    final asked = <String>[];
    final service = TranslationService.instance;
    service.resetForTesting();
    service.clientFactory = () => _RecordingClient(asked);
    addTearDown(() {
      service.resetForTesting();
      service.clientFactory = () => http.Client();
    });
    final cfg = await tester.runAsync(() => YagaRoadConfig.load(reload: true));
    final texts = {
      SpellCardId.right: cfg!.texts['spell']!,
      SpellCardId.wrongFront: cfg.texts['spell_wrong_front']!,
      SpellCardId.wrongMoon: cfg.texts['spell_wrong_moon']!,
      SpellCardId.wrongHop: cfg.texts['spell_wrong_hop']!,
    };
    final lang = LanguageState();
    await tester.runAsync(() => lang.setLanguage(
        kLanguages.firstWhere((l) => l.code == 'de')));
    await tester.pumpWidget(LanguageScope(
      notifier: lang,
      child: MaterialApp(
        home: Material(
          child: SpellCards(
            choice: SpellChoice(ledger: MemoryLedger(3)),
            texts: texts,
            cfg: cfg.glade.spellCards,
            onTap: (_) {},
          ),
        ),
      ),
    ));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    // Exactly four requests, each one complete sentence (no word by word).
    expect(asked.toSet(), texts.values.toSet());
    expect(asked, hasLength(4));
    // The translated sentences are shown on the cards.
    for (final t in texts.values) {
      expect(find.text('DE: $t'), findsOneWidget);
    }
  });
}

class _RecordingClient extends http.BaseClient {
  _RecordingClient(this.asked);
  final List<String> asked;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final q = request.url.queryParameters['q']!;
    asked.add(q);
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(jsonEncode(['DE: $q']))),
      200,
      request: request,
    );
  }
}

