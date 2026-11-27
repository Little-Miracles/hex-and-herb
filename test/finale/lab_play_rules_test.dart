// wizard-lab-play: the twin-jar trap, the telescope timer and the Wizard's
// wrong-turn lines, as pure logic. Two property tests over random play.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/game/finale/lab_find_hint.dart';
import 'package:hex_and_herb/game/finale/lab_game.dart';
import 'package:hex_and_herb/game/finale/telescope_game.dart';
import 'package:hex_and_herb/game/finale/telescope_round.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/game/yaga_kitchen.dart' show GatherResult;

import '../helpers/kitchen_rig.dart';
import '../helpers/prop_test.dart';

LabConfig _cfg() => LabConfig.fromJson(Map<String, dynamic>.from(
    jsonDecode(File('assets/data/finale_lab.json').readAsStringSync()) as Map));

void main() {
  final cfg = _cfg();
  final rules = cfg.rules;

  TelescopeRound round(MemoryKitchenLedger l, {List<double>? start}) =>
      TelescopeRound(
        game: TelescopeGame(start: start ?? cfg.telescopeStart),
        ledger: l,
        rules: rules,
        wrongLines: cfg.telescopeWrong,
        fastText: cfg.text('telescope_fast'),
        lateText: cfg.text('telescope_late'),
      );

  group('data', () {
    test('the twin, its spot and the new texts are in the file', () {
      final twin = cfg.item('honey_twin')!;
      expect(twin.name, 'Honey?');
      expect(twin.trap, isTrue);
      expect(twin.penalty, 5);
      expect(twin.correct, isFalse);
      // Since 24 Nov the twin stands in the row of honey jars, next to the
      // real honey and a second skull trap.
      expect(twin.group, 'honey');
      expect(cfg.item('honey')!.group, 'honey');
      final skull = cfg.item('honey_skull')!;
      expect(skull.trap, isTrue);
      expect(skull.penalty, 5);
      expect(skull.group, 'honey');
      expect(cfg.explosion, [
        '*cough* ... Look closer next time, apprentice. Honey does not wear a skull.',
        'My beard! My beautiful beard! Read the labels!',
      ]);
      expect(cfg.telescopeWrong, [
        'The other way, apprentice — the stars are not dizzy, you are.',
        "Careful! You are pointing my telescope at the neighbour's cow.",
        "Hmm. That is the Moon's elbow. Turn back.",
        'Slower. Stars do not like to be chased.',
      ]);
      expect(cfg.text('telescope_fast'), 'Quick eye!');
      expect(cfg.text('telescope_late'), 'The stars moved on. Again!');
      expect(cfg.wizardSooty, 'assets/images/wizard_road/wizard_sooty.webp');
      expect(File(cfg.wizardSooty).existsSync(), isTrue);
      expect(rules.timeMs, 45000);
      expect(rules.fastMs, 45000, reason: 'as long as the round: always paid');
      expect(cfg.hintAfterMs, 30000);
    });

    // 24 Nov: look-alikes now stand together on purpose (a fruit bowl, a row
    // of honey jars, a row of bottles). Each right thing hides in its own
    // group among decoys, and the groups are far apart.
    test('each right thing hides in its own group among decoys', () {
      final groups = <String, List<LabItemDef>>{};
      for (final i in cfg.items) {
        expect(i.group, isNotEmpty, reason: i.id);
        groups.putIfAbsent(i.group, () => []).add(i);
      }
      expect(groups.keys.toSet(), {'fruit', 'honey', 'oil'});
      for (final g in groups.values) {
        expect(g.where((i) => i.correct).length, 1);
        expect(g.where((i) => !i.correct).length, greaterThanOrEqualTo(5));
      }
      for (final pair in const [
        ['lemon', 'lime'],
        ['honey', 'maple_syrup'],
        ['flaxseed_oil', 'olive_oil'],
        ['honey', 'honey_twin'],
      ]) {
        expect(cfg.item(pair[0])!.group, cfg.item(pair[1])!.group,
            reason: pair.join(' / '));
      }
      Offset centre(List<LabItemDef> g) =>
          g.map((i) => i.spot.center).reduce((a, b) => a + b) / g.length.toDouble();
      final keys = groups.keys.toList();
      for (var a = 0; a < keys.length; a++) {
        for (var b = a + 1; b < keys.length; b++) {
          expect(
              (centre(groups[keys[a]]!) - centre(groups[keys[b]]!)).distance,
              greaterThan(400),
              reason: '${keys[a]} / ${keys[b]}');
        }
      }
    });
  });

  group('twin-jar trap', () {
    test('every take costs 5, sooty, saved and restored', () {
      final l = MemoryKitchenLedger(10);
      final g = LabGame(cfg, l, RecipeStore.forTesting());
      expect(g.sooty, isFalse);
      expect(g.take('honey_twin'), GatherResult.wrong);
      expect(g.sooty, isTrue);
      expect(l.events.single.id, 'lab_wrong_honey_twin_1');
      expect(l.events.single.text, 'Not this one: Honey?');
      expect(l.events.single.points, -5);
      // 27 Nov: one action, one number. The second take costs 5 again.
      expect(g.take('honey_twin'), GatherResult.wrongAgain);
      expect(l.events.length, 2);
      expect(l.events.last.id, 'lab_wrong_honey_twin_2');
      expect(l.events.last.points, -5);
      expect(g.toJson()['sooty'], isTrue);
      final back = LabGame(cfg, MemoryKitchenLedger(), RecipeStore.forTesting())
        ..restore(g.toJson());
      expect(back.sooty, isTrue);
      expect(back.penalised, contains('honey_twin'));
    });

    test('the skull jar is a trap too; a right find wipes the soot', () {
      final l = MemoryKitchenLedger(10);
      final g = LabGame(cfg, l, RecipeStore.forTesting());
      expect(g.take('honey_skull'), GatherResult.wrong);
      expect(l.events.single.points, -5);
      expect(g.sooty, isTrue);
      expect(g.take('lemon'), GatherResult.right);
      expect(g.sooty, isFalse);
    });

    test('other decoys cost 5 too and leave the Wizard clean', () {
      final l = MemoryKitchenLedger(10);
      final g = LabGame(cfg, l, RecipeStore.forTesting());
      g.take('lime');
      expect(l.events.single.points, -5);
      expect(g.sooty, isFalse);
    });

    test('a fresh lab (Play again) is not sooty', () {
      final g = LabGame(cfg, MemoryKitchenLedger(), RecipeStore.forTesting())
        ..restore(null);
      expect(g.sooty, isFalse);
    });
  });

  group('telescope timer', () {
    test('solved quickly pays the bonus once', () {
      final l = MemoryKitchenLedger();
      final r = round(l)..start();
      r.advance(10000);
      r.drag(0, -cfg.telescopeStart[0]);
      r.drag(1, -cfg.telescopeStart[1]);
      expect(r.game.solved, isTrue);
      expect(r.running, isFalse);
      expect(l.events.single.id, 'lab_telescope_fast');
      expect(l.events.single.text, 'Quick eye!');
      expect(l.events.single.points, 5);
    });

    test('solved in time at any moment: the bonus is always paid (fast_ms '
        'equals the 45 s round)', () {
      final l = MemoryKitchenLedger();
      final r = round(l)..start();
      r.advance(25000);
      r.game.setRing(0, 0);
      r.game.setRing(1, 0);
      expect(l.events.where((e) => e.id == 'lab_telescope_fast').length, 1);
      expect(l.events.single.points, 5);
    });

    test('time up: -2, numbered, rings jump, new 45 s', () {
      final l = MemoryKitchenLedger(20);
      final r = round(l)..start();
      r.advance(44900);
      expect(l.events, isEmpty);
      r.advance(100);
      expect(r.timeUps, 1);
      expect(l.events.single.id, 'lab_telescope_late_1');
      expect(l.events.single.text, 'The stars moved on. Again!');
      expect(l.events.single.points, -2);
      expect([r.game.inner, r.game.outer], rules.restarts[0]);
      expect(r.game.solved, isFalse);
      expect(r.remainingMs, 45000);
      expect(r.arrowRing, isNull, reason: 'no arrow after the first time-up');
      r.advance(45000);
      expect(l.events.map((e) => e.id),
          ['lab_telescope_late_1', 'lab_telescope_late_2']);
      expect([r.game.inner, r.game.outer], rules.restarts[1]);
      // The second time-up: the ring farther from its notch gets the arrow.
      final far =
          rules.restarts[1][0].abs() >= rules.restarts[1][1].abs() ? 0 : 1;
      expect(r.arrowRing, far);
      r.advance(2900);
      expect(r.arrowRing, far);
      r.advance(100);
      expect(r.arrowRing, isNull, reason: 'the arrow lasts 3 s');
    });

    test('pause freezes the time; closing stops; reopening is a new 45 s', () {
      final l = MemoryKitchenLedger();
      final r = round(l)..start();
      r.advance(10000);
      r.pause();
      r.advance(60000);
      expect(r.remainingMs, 35000);
      expect(l.events, isEmpty);
      r.resume();
      r.advance(5000);
      expect(r.remainingMs, 30000);
      r.stop();
      r.advance(60000);
      expect(l.events, isEmpty, reason: 'a closed view never times out');
      r.start();
      expect(r.remainingMs, 45000);
    });
  });

  group('wrong-turn lines', () {
    test('in order, never the same twice in a row, at least 5 s apart', () {
      final r = round(MemoryKitchenLedger())..start();
      // Inner ring starts at 70: turning it further clockwise is "away".
      expect(r.drag(0, 59), isNull);
      expect(r.drag(0, 1), cfg.telescopeWrong[0]);
      // Away again at once: too soon.
      r.game.setRing(0, 10);
      r.advance(1000);
      expect(r.drag(0, 70), isNull);
      r.advance(4000);
      r.game.setRing(0, 10);
      expect(r.drag(0, 70), cfg.telescopeWrong[1]);
      final said = <String>[cfg.telescopeWrong[0], cfg.telescopeWrong[1]];
      for (var i = 0; i < 6; i++) {
        r.advance(5000);
        r.game.setRing(1, 5);
        final line = r.drag(1, 65);
        expect(line, isNotNull);
        expect(line, isNot(said.last));
        said.add(line!);
      }
      expect(said.sublist(0, 4), cfg.telescopeWrong);
    });

    test('turning towards the notch says nothing', () {
      final r = round(MemoryKitchenLedger())..start();
      for (var i = 0; i < 60; i++) {
        r.advance(1000);
        expect(r.drag(0, -1), isNull);
      }
    });
  });

  test('find hint: one item after 30 s of play, then the count restarts', () {
    final h = LabFindHint(afterMs: 30000);
    expect(h.advance(29000, ['lemon']), isNull);
    h.found();
    expect(h.advance(29000, ['lemon']), isNull);
    expect(h.advance(1000, ['lemon']), 'lemon');
    expect(h.advance(1000, ['lemon']), isNull);
    expect(h.advance(30000, const []), isNull);
  });

  // Feature: wizard-lab-play, Property 1: takes never pay twice
  // **Validates: Requirements A.4, B.3**
  propTest(
      'any take sequence pays a right item at most once and every wrong '
      'take costs its full penalty', (random) {
    const start = 1000;
    final l = MemoryKitchenLedger(start);
    final g = LabGame(cfg, l, RecipeStore.forTesting());
    final ids = [for (final i in cfg.items) i.id, 'nothing'];
    var expectedLoss = 0;
    final n = random.nextInt(60);
    for (var k = 0; k < n; k++) {
      final id = ids[random.nextInt(ids.length)];
      final item = cfg.item(id);
      final res = g.take(id);
      if (res == GatherResult.wrong || res == GatherResult.wrongAgain) {
        expectedLoss += item!.penalty ?? cfg.pointsWrong;
      }
      for (final id in cfg.required) {
        expect(l.events.where((e) => e.id == 'lab_got_$id').length,
            lessThanOrEqualTo(1));
      }
      final paid = l.events
          .where((e) => e.points > 0)
          .fold<int>(0, (s, e) => s + e.points);
      final lost = l.events
          .where((e) => e.points < 0)
          .fold<int>(0, (s, e) => s - e.points);
      expect(lost, expectedLoss);
      expect(paid, lessThanOrEqualTo(cfg.required.length * cfg.pointsRight));
      expect(l.score, start + paid - expectedLoss);
      // Sooty only after a trap; a right find wipes the soot (24 Nov).
      if (g.sooty) {
        expect(g.penalised.any((id) => cfg.item(id)!.trap), isTrue);
      }
    }
  }, iterations: 200);

  // Feature: wizard-lab-play, Property 2: wrong-turn lines
  // **Validates: Requirements C.3**
  propTest(
      'ring drags give a line only after 60 degrees of away-turn and '
      'never twice within 5 s', (random) {
    final r = round(MemoryKitchenLedger(100), start: [
      random.nextDouble() * 360 - 180,
      random.nextDouble() * 360 - 180
    ])
      ..start();
    var clock = 0;
    int? lastAt;
    String? lastLine;
    // Lowest error per ring since the last line, tracked independently.
    final low = [r.game.inner.abs(), r.game.outer.abs()];
    final n = 20 + random.nextInt(200);
    for (var k = 0; k < n && !r.game.solved; k++) {
      final dt = random.nextInt(1500);
      r.advance(dt);
      clock += dt;
      if (r.timeUps > 0 || r.game.solved) break; // the rings jumped
      final ring = random.nextInt(2);
      final delta = random.nextDouble() * 40 - 20;
      final before = [r.game.inner.abs(), r.game.outer.abs()];
      final line = r.drag(ring, delta);
      final err = [r.game.inner.abs(), r.game.outer.abs()];
      for (var i = 0; i < 2; i++) {
        if (before[i] < low[i]) low[i] = before[i];
        if (err[i] < low[i]) low[i] = err[i];
      }
      if (line != null) {
        final grew = err[0] - low[0] >= rules.wrongDeg ||
            err[1] - low[1] >= rules.wrongDeg;
        expect(grew, isTrue, reason: 'a line without 60 degrees away');
        if (lastAt != null) {
          expect(clock - lastAt, greaterThanOrEqualTo(rules.wrongGapMs));
        }
        expect(line, isNot(lastLine));
        lastAt = clock;
        lastLine = line;
        low[0] = err[0];
        low[1] = err[1];
      }
    }
  }, iterations: 200);
}
