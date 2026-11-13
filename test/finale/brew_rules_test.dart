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

Map<String, dynamic> _json(String path) => Map<String, dynamic>.from(
    jsonDecode(File(path).readAsStringSync()) as Map);

BrewConfig _brew() =>
    BrewConfig.fromJson(Map<String, dynamic>.from(
        _json('assets/data/finale_brew.json')['vodyanoy'] as Map));

QuestDef _quest() => QuestDef.fromJson(
    'vodyanoy',
    Map<String, dynamic>.from(
        (_json('assets/data/finale_quest.json')['quests'] as Map)['vodyanoy']
            as Map));

ArtifactsState _satchel({List<String> carried = const []}) {
  ArtifactItem item(String id, bool on) => ArtifactItem(
      id: id, label: id, image: '', collected: on, gather: false);
  return ArtifactsState.fromItems([
    item('herbal_base', carried.contains('herbal_base')),
    item('magician_part', carried.contains('magician_part')),
    item('elixir', carried.contains('elixir')),
    item('flaxseed_oil_spoon', carried.contains('flaxseed_oil_spoon')),
  ]);
}

bool _carried(ArtifactsState s, String id) =>
    s.carried.any((i) => i.id == id);

void main() {
  final cfg = _brew();
  final g = cfg.gauge;

  propTest('warmth: done only after 3.0 s of continuous green; red never pays',
      (random) {
    final gen = Gen(random);
    final ledger = MemoryKitchenLedger();
    final game = WarmthGame(cfg, ledger);
    var green = 0.0; // the model: continuous green seconds
    var everDone = false;
    for (var i = 0; i < gen.intInRange(0, 400); i++) {
      final dt = gen.doubleInRange(0, 0.12);
      final held = gen.boolean();
      final wasDone = game.done;
      final redBefore = game.redEntries;
      game.tick(dt, held: held);
      if (wasDone) {
        expect(green >= g.holdSec, isTrue);
        continue;
      }
      final step = dt.clamp(0.0, WarmthGame.maxStep);
      if (game.redEntries > redBefore) {
        // Red: the needle goes back to 50, green time to 0, no points.
        expect(game.needle, g.resetTo);
        expect(ledger.events, isEmpty);
        green = 0;
      } else if (game.inGreen) {
        green += step;
      } else {
        green = 0;
      }
      expect(game.needle, inInclusiveRange(0, g.max));
      expect(game.done, green >= g.holdSec,
          reason: 'done iff 3.0 s continuous green (model $green)');
      if (game.done) everDone = true;
    }
    expect(ledger.events.length, everDone ? 1 : 0);
    if (everDone) {
      expect(ledger.events.single.points, 10);
      expect(ledger.events.single.text, 'The water is warm');
    }
  });

  test('warmth: a long press hits the red zone, resets and pays nothing', () {
    final ledger = MemoryKitchenLedger();
    final game = WarmthGame(cfg, ledger);
    var hot = 0;
    game.onTooHot = () => hot++;
    for (var i = 0; i < 50; i++) {
      game.tick(0.1, held: true);
    }
    expect(game.redEntries, greaterThan(0));
    expect(hot, game.redEntries);
    expect(game.burstActive, isTrue);
    game.endBurst();
    expect(game.burstActive, isFalse);
    expect(ledger.events, isEmpty);
    expect(game.done, isFalse);
  });

  test('warmth: pulses keep the needle green for 3 s and pay once', () {
    final ledger = MemoryKitchenLedger();
    final game = WarmthGame(cfg, ledger);
    // Rise into the green zone, then hold it by short pulses.
    while (!game.inGreen) {
      game.tick(0.05, held: true);
    }
    var t = 0;
    while (!game.done && t < 2000) {
      game.tick(0.05, held: game.needle < 50);
      t++;
    }
    expect(game.done, isTrue);
    expect(ledger.events, hasLength(1));
    game.tick(0.1, held: true);
    expect(ledger.events, hasLength(1));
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

  propTest('stir tracker: circles of 330 degrees or more count, less counts nothing',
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
