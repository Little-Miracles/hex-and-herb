// The crossroads refuses a road that is already done.
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/crossroads_ticks.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/path_choice.dart';
import 'package:hex_and_herb/game/revisit_decision.dart';

import '../helpers/prop_test.dart';

ArtifactsState _satchel({bool herbs = false, bool star = false}) =>
    ArtifactsState.fromItems([
      for (final id in ['herbal_base', 'magician_part', 'elixir'])
        ArtifactItem(
          id: id,
          label: id,
          image: id,
          collected:
              (id == 'herbal_base' && herbs) || (id == 'magician_part' && star),
          gather: false,
        ),
    ]);

JournalState _journal() => JournalState.fromDefs(const [
      JournalEntryDef(id: 'guest_vodyanoy', text: 'Vodyanoy', points: [30]),
    ])
      ..open('guest_vodyanoy');

const _roads = [PathChoice.wizard, PathChoice.yaga];

void main() {
  test('the decision table', () {
    RevisitOutcome d(bool w, bool y, String road) =>
        decideRevisit(wizardDone: w, yagaDone: y, road: road);
    // Nothing done: both roads open.
    expect(d(false, false, PathChoice.wizard), RevisitOutcome.open);
    expect(d(false, false, PathChoice.yaga), RevisitOutcome.open);
    // Only the Wizard done.
    expect(d(true, false, PathChoice.wizard), RevisitOutcome.refuseOne);
    expect(d(true, false, PathChoice.yaga), RevisitOutcome.open);
    // Only Baba Yaga done.
    expect(d(false, true, PathChoice.yaga), RevisitOutcome.refuseOne);
    expect(d(false, true, PathChoice.wizard), RevisitOutcome.open);
    // Both done: either road is refused with the "all" line.
    expect(d(true, true, PathChoice.wizard), RevisitOutcome.refuseAll);
    expect(d(true, true, PathChoice.yaga), RevisitOutcome.refuseAll);
  });

  test('the centre pumpkin always opens', () {
    for (final w in [false, true]) {
      for (final y in [false, true]) {
        expect(
            decideRevisit(wizardDone: w, yagaDone: y, road: PathChoice.centre),
            RevisitOutcome.open);
      }
    }
  });

  // Feature: crossroads-revisit, Property 1: only a done road is refused
  // **Validates: Requirements 1.1, 2.1, 3.1**
  propTest('an undone road is never refused, a done road is never opened',
      (random) {
    final gen = Gen(random);
    final w = gen.boolean();
    final y = gen.boolean();
    final road = gen.pick(_roads);
    final done = road == PathChoice.wizard ? w : y;
    final out = decideRevisit(wizardDone: w, yagaDone: y, road: road);
    if (!done) expect(out, RevisitOutcome.open);
    if (done) expect(out, isNot(RevisitOutcome.open));
    // One line for one done road, the "all" line only when both are done.
    expect(out == RevisitOutcome.refuseAll, done && w && y);
    expect(out == RevisitOutcome.refuseOne, done && !(w && y));
  }, iterations: 100);

  // Feature: crossroads-revisit, Property 2: a refusal changes nothing
  // **Validates: Requirements 3.5, 7.2**
  propTest('points and satchel never change on a refusal', (random) {
    final gen = Gen(random);
    final satchel = _satchel(herbs: gen.boolean(), star: gen.boolean());
    final journal = _journal();
    for (var i = 0; i < gen.intInRange(1, 12); i++) {
      final ticks = crossroadsTicks(satchel);
      final scoreBefore = journal.score;
      final carriedBefore = satchel.carried.map((e) => e.id).toList();
      final collectedBefore = [
        for (final id in ['herbal_base', 'magician_part', 'elixir'])
          satchel.isCollected(id),
      ];
      decideRevisit(
          wizardDone: ticks.star,
          yagaDone: ticks.herbs,
          road: gen.pick([..._roads, PathChoice.centre]));
      expect(journal.score, scoreBefore);
      expect(satchel.carried.map((e) => e.id).toList(), carriedBefore);
      expect([
        for (final id in ['herbal_base', 'magician_part', 'elixir'])
          satchel.isCollected(id),
      ], collectedBefore);
    }
  }, iterations: 100);

  test('the decision follows the satchel ticks', () {
    final both = _satchel(herbs: true, star: true);
    final t = crossroadsTicks(both);
    expect(
        decideRevisit(
            wizardDone: t.star, yagaDone: t.herbs, road: PathChoice.yaga),
        RevisitOutcome.refuseAll);
  });
}
