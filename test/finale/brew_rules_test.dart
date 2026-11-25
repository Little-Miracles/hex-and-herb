// Brew rules without UI: warmth, the mix, the stir tracker, the give step and
// the quest plan.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/brew_game.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/finale/give_game.dart';
import 'package:hex_and_herb/game/finale/quest_plan.dart';
import 'package:hex_and_herb/game/finale/warmth_game.dart';
import 'package:hex_and_herb/game/journal_state.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/prop_test.dart';

Map<String, dynamic> _json(String path) =>
    Map<String, dynamic>.from(jsonDecode(File(path).readAsStringSync()) as Map);

BrewConfig _brew() => BrewConfig.fromJson(Map<String, dynamic>.from(
    _json('assets/data/finale_brew.json')['vodyanoy'] as Map));

QuestDef _quest() => QuestDef.fromJson(
    'vodyanoy',
    Map<String, dynamic>.from((_json('assets/data/finale_quest.json')['quests']
        as Map)['vodyanoy'] as Map));

ArtifactsState _satchel({List<String> carried = const []}) {
  ArtifactItem item(String id, bool on) =>
      ArtifactItem(id: id, label: id, image: '', collected: on, gather: false);
  return ArtifactsState.fromItems([
    item('herbal_base', carried.contains('herbal_base')),
    item('magician_part', carried.contains('magician_part')),
    item('elixir', carried.contains('elixir')),
    item('flaxseed_oil_spoon', carried.contains('flaxseed_oil_spoon')),
  ]);
}

bool _carried(ArtifactsState s, String id) => s.carried.any((i) => i.id == id);

void main() {
  final cfg = _brew();

  group('the Dragon\'s rhythm', () {
    final long = cfg.rhythm.longMs;

    /// A press that is a dot or a dash by the data.
    int ms(Beat b) => b == Beat.dot ? long ~/ 3 : long + 200;

    /// Plays one whole round correctly.
    PressResult playRound(WarmthGame game) {
      game.demoDone();
      PressResult last = PressResult.ignored;
      for (final b in game.current) {
        last = game.press(ms(b));
      }
      return last;
    }

    test('the data has three rounds; the last one is S.O.S.', () {
      final game = WarmthGame(cfg, MemoryKitchenLedger());
      expect(game.rounds, 3);
      expect(cfg.rhythm.patterns.last, '...---...');
      expect(game.pattern(2), [
        Beat.dot, Beat.dot, Beat.dot, //
        Beat.dash, Beat.dash, Beat.dash,
        Beat.dot, Beat.dot, Beat.dot,
      ]);
      expect(game.phase, RhythmPhase.demo);
      expect(game.warmth, 0);
    });

    test('presses are ignored until the demo is over', () {
      final ledger = MemoryKitchenLedger();
      final game = WarmthGame(cfg, ledger);
      expect(game.press(10), PressResult.ignored);
      expect(game.mistakes, 0);
      game.demoDone();
      expect(game.phase, RhythmPhase.input);
      expect(ledger.events, isEmpty);
    });

    test('a short tap is a dot, a press of longMs or more is a dash', () {
      final game = WarmthGame(cfg, MemoryKitchenLedger());
      game.demoDone();
      expect(game.press(long - 1), PressResult.ok); // dot
      // The second beat of "..." is a dot too: a dash is wrong.
      expect(game.press(long), PressResult.wrong);
      expect(game.mistakes, 1);
    });

    test('a wrong beat shows the same round again and pays nothing', () {
      final ledger = MemoryKitchenLedger();
      final game = WarmthGame(cfg, ledger);
      var mistakes = 0;
      game.onMistake = () => mistakes++;
      game.demoDone();
      expect(game.press(ms(Beat.dot)), PressResult.ok);
      expect(game.pos, 1);
      expect(game.press(ms(Beat.dash)), PressResult.wrong);
      expect(mistakes, 1);
      expect(game.phase, RhythmPhase.demo);
      expect(game.pos, 0);
      expect(game.round, 0, reason: 'the round is not lost, only repeated');
      expect(ledger.events, isEmpty);
    });

    test('rounds warm the water; the last round pays once', () {
      final ledger = MemoryKitchenLedger();
      final game = WarmthGame(cfg, ledger);
      expect(playRound(game), PressResult.roundDone);
      expect(game.round, 1);
      expect(game.warmth, closeTo(1 / 3, 1e-9));
      expect(game.phase, RhythmPhase.demo, reason: 'the next demo');
      expect(playRound(game), PressResult.roundDone);
      expect(ledger.events, isEmpty);
      expect(playRound(game), PressResult.allDone);
      expect(game.done, isTrue);
      expect(game.warmth, 1);
      expect(game.current, isEmpty);
      expect(ledger.events, hasLength(1));
      expect(ledger.events.single.text, 'The water is warm');
      expect(ledger.events.single.points, 10);
      // Nothing more happens after the end.
      expect(game.press(10), PressResult.ignored);
      game.demoDone();
      expect(ledger.events, hasLength(1));
    });

    test('markDone (a reload after the warmth) pays nothing', () {
      final ledger = MemoryKitchenLedger();
      final game = WarmthGame(cfg, ledger);
      game.markDone();
      expect(game.done, isTrue);
      expect(ledger.events, isEmpty);
    });

    propTest('random presses: the game follows a plain model', (random) {
      final gen = Gen(random);
      final ledger = MemoryKitchenLedger();
      final game = WarmthGame(cfg, ledger);
      var round = 0, pos = 0, mistakes = 0;
      var input = false, done = false;
      for (var i = 0; i < gen.intInRange(0, 120); i++) {
        if (gen.intInRange(0, 5) == 0) {
          game.demoDone();
          if (!input && !done) {
            input = true;
            pos = 0;
          }
          continue;
        }
        final press = gen.intInRange(0, long * 2);
        final r = game.press(press);
        if (!input || done) {
          expect(r, PressResult.ignored);
          continue;
        }
        final want = cfg.rhythm.patterns[round][pos];
        final got = press >= long ? '-' : '.';
        if (got != want) {
          expect(r, PressResult.wrong);
          mistakes++;
          pos = 0;
          input = false;
        } else if (pos + 1 < cfg.rhythm.patterns[round].length) {
          expect(r, PressResult.ok);
          pos++;
        } else {
          round++;
          pos = 0;
          if (round >= cfg.rhythm.patterns.length) {
            expect(r, PressResult.allDone);
            done = true;
          } else {
            expect(r, PressResult.roundDone);
            input = false;
          }
        }
        expect(game.round, round);
        expect(game.pos, pos);
        expect(game.mistakes, mistakes);
        expect(game.done, done);
      }
      expect(ledger.events.length, done ? 1 : 0);
    });
  });

  propTest('brew order: the part is accepted iff the base is in and 3+ stirs',
      (random) {
    final gen = Gen(random);
    final ledger = MemoryKitchenLedger();
    final satchel = _satchel(carried: ['herbal_base', 'magician_part']);
    final game = BrewGame(cfg, ledger, satchel);
    var base = false;
    var stirs = 0;
    var finished = false;
    for (var i = 0; i < gen.intInRange(0, 40); i++) {
      final before = (game.stage, game.stirs, game.baseAdded);
      switch (gen.intInRange(0, 3)) {
        case 0:
          final over = gen.boolean();
          final r = game.dropBase(over);
          if (over && !base && !finished) {
            expect(r, DropResult.accepted);
            base = true;
          } else {
            expect(r, DropResult.rejected);
            expect((game.stage, game.stirs, game.baseAdded), before);
          }
        case 1:
          game.addStir();
          if (base && stirs < cfg.stirsNeeded && !finished) stirs++;
        default:
          final r = game.dropPart(overSwirlCentre: true);
          final ok = base && stirs >= cfg.stirsNeeded && !finished;
          expect(r == DropResult.accepted, ok);
          if (ok) {
            finished = true;
          } else {
            expect(r, DropResult.rejected);
            expect((game.stage, game.stirs, game.baseAdded), before);
          }
      }
      expect(game.baseAdded, base);
      expect(game.stirs, stirs);
    }
    expect(ledger.events.length, finished ? 1 : 0);
    expect(_carried(satchel, 'elixir'), finished);
    expect(_carried(satchel, 'flaxseed_oil_spoon'), finished);
    expect(_carried(satchel, 'herbal_base'), !finished);
    expect(_carried(satchel, 'magician_part'), !finished);
  });

  test('brew: a drop outside the middle of the swirl changes nothing', () {
    final ledger = MemoryKitchenLedger();
    final satchel = _satchel(carried: ['herbal_base', 'magician_part']);
    final game = BrewGame(cfg, ledger, satchel);
    game.dropBase(true);
    for (var i = 0; i < 3; i++) {
      game.addStir();
    }
    expect(game.stage, BrewStage.needPart);
    expect(game.dropPart(overSwirlCentre: false), DropResult.outsideSwirl);
    expect(game.stage, BrewStage.needPart);
    expect(ledger.events, isEmpty);
    expect(game.dropPart(overSwirlCentre: true), DropResult.accepted);
    expect(ledger.events.single.text, 'The elixir is ready');
    expect(ledger.events.single.points, 10);
    expect(game.isCentre(100, 100, 200), isTrue);
    expect(game.isCentre(160, 100, 200), isFalse);
  });

  propTest(
      'stir tracker: circles of 330 degrees or more count, less counts nothing',
      (random) {
    final gen = Gen(random);
    final tracker = StirTracker(minDegrees: cfg.minStirDegrees);
    const centre = Offset(200, 200);
    final dir = gen.boolean() ? 1.0 : -1.0;
    final total = gen.intInRange(0, 1500).toDouble();
    final startDeg = gen.intInRange(0, 359).toDouble();
    Offset at(double deg) {
      final a = (startDeg + dir * deg) * math.pi / 180;
      return centre + Offset(math.cos(a), math.sin(a)) * 60;
    }

    tracker.start(centre, at(0));
    var count = 0;
    var deg = 0.0;
    while (deg < total) {
      deg = math.min(total, deg + 10);
      count += tracker.move(centre, at(deg));
    }
    final expected = total >= 330 ? 1 + ((total - 330) / 360).floor() : 0;
    expect(count, expected);
    tracker.end();
    expect(tracker.turned, 0);
  });

  test('stir tracker: lifting the pointer forgets a part circle', () {
    final tracker = StirTracker(minDegrees: 330);
    const c = Offset(0, 0);
    Offset at(double d) =>
        Offset(math.cos(d * math.pi / 180), math.sin(d * math.pi / 180)) * 50;
    tracker.start(c, at(0));
    var n = 0;
    for (var d = 10.0; d <= 300; d += 10) {
      n += tracker.move(c, at(d));
    }
    tracker.end();
    tracker.start(c, at(300));
    for (var d = 310.0; d <= 600; d += 10) {
      n += tracker.move(c, at(d));
    }
    expect(n, 0);
  });

  group('give step', () {
    JournalState journal() => JournalState.fromDefs([
          const JournalEntryDef(
              id: 'guest_vodyanoy', text: 'Vodyanoy', points: [30]),
        ]);

    test('elixir before the oil: hint only, nothing lost, task open', () {
      final j = journal();
      final s = _satchel(carried: ['elixir', 'flaxseed_oil_spoon']);
      final game = GiveGame(j, s);
      expect(game.tapElixir(), GiveResult.oilFirstHint);
      expect(game.tapElixir(), GiveResult.oilFirstHint);
      expect(j.score, 0);
      expect(j.entry('guest_vodyanoy')?.done ?? false, isFalse);
      expect(_carried(s, 'elixir'), isTrue);
      expect(_carried(s, 'flaxseed_oil_spoon'), isTrue);
    });

    test('oil then elixir completes the task once with 30 points', () {
      final j = journal();
      final s = _satchel(carried: ['elixir', 'flaxseed_oil_spoon']);
      final game = GiveGame(j, s);
      expect(game.tapOil(), GiveResult.oilGiven);
      expect(game.tapOil(), GiveResult.ignored);
      expect(game.tapElixir(), GiveResult.elixirGiven);
      expect(game.tapElixir(), GiveResult.ignored);
      expect(j.score, 30);
      expect(j.entry('guest_vodyanoy')!.done, isTrue);
      expect(_carried(s, 'elixir'), isFalse);
      expect(_carried(s, 'flaxseed_oil_spoon'), isFalse);
    });
  });

  group('quest plan', () {
    final def = _quest();
    CrossroadsAction plan(List<String> carried, FinalePhase phase) {
      final p = FinaleProgress.forTesting()..advance(phase);
      return QuestPlan(def, p, _satchel(carried: carried)).next();
    }

    test('answers for herbs only, part only, both, elixir, finished', () {
      expect(plan([], FinalePhase.none), CrossroadsAction.hintNeedBoth);
      expect(plan([], FinalePhase.warm), CrossroadsAction.none);
      expect(plan(['herbal_base'], FinalePhase.none),
          CrossroadsAction.hintNeedMagician);
      expect(plan(['magician_part'], FinalePhase.labDone),
          CrossroadsAction.hintNeedHerbs);
      expect(plan(['herbal_base', 'magician_part'], FinalePhase.labDone),
          CrossroadsAction.startBrew);
      expect(plan(['herbal_base', 'magician_part'], FinalePhase.warm),
          CrossroadsAction.resumeBrew);
      expect(plan(['elixir', 'flaxseed_oil_spoon'], FinalePhase.mixed),
          CrossroadsAction.startGive);
      expect(plan([], FinalePhase.given), CrossroadsAction.finale);
      expect(plan([], FinalePhase.finale), CrossroadsAction.none);
    });
  });
}
