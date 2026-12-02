// The safety net of Continue (2 Dec): the satchel is made to agree with the
// last finished finale step, so the crossroads never waits for nothing.
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/finale/save_repair.dart';

const _ids = [
  'herbal_base',
  'magician_part',
  'elixir',
  'flaxseed_oil_spoon',
];

ArtifactsState _satchel() => ArtifactsState.fromItems([
      for (final id in _ids)
        ArtifactItem(
            id: id, label: id, image: id, collected: false, gather: false),
    ]);

bool _carried(ArtifactsState s, String id) => s.carried.any((i) => i.id == id);

void main() {
  test('elixir made, an old run had used it up: elixir and spoon come back',
      () {
    final s = _satchel();
    for (final id in _ids) {
      s.collect(id);
      s.consume('satchel', id);
    }
    // Containers built from items: consume by id directly.
    for (final i in s.items) {
      i.consumed = true;
    }
    final fixed = repairFinaleSatchel(
        phase: FinalePhase.mixed, oilGiven: false, satchel: s);
    expect(fixed, ['elixir', 'flaxseed_oil_spoon']);
    expect(_carried(s, 'elixir'), isTrue);
    expect(_carried(s, 'flaxseed_oil_spoon'), isTrue);
    expect(_carried(s, 'herbal_base'), isFalse);
  });

  test('the oil was given: only the elixir comes back', () {
    final s = _satchel();
    final fixed = repairFinaleSatchel(
        phase: FinalePhase.mixed, oilGiven: true, satchel: s);
    expect(fixed, ['elixir']);
    expect(_carried(s, 'flaxseed_oil_spoon'), isFalse);
  });

  test('the brew has started: both halves are carried again', () {
    for (final phase in [FinalePhase.brewStarted, FinalePhase.warm]) {
      final s = _satchel();
      final fixed =
          repairFinaleSatchel(phase: phase, oilGiven: false, satchel: s);
      expect(fixed, ['herbal_base', 'magician_part']);
    }
  });

  test('a satchel that already agrees is left alone', () {
    final s = _satchel()
      ..collect('elixir')
      ..collect('flaxseed_oil_spoon');
    expect(
        repairFinaleSatchel(
            phase: FinalePhase.mixed, oilGiven: false, satchel: s),
        isEmpty);
  });

  test('before the brew and after the give nothing is put back', () {
    for (final phase in [
      FinalePhase.none,
      FinalePhase.labDone,
      FinalePhase.given,
      FinalePhase.finale,
    ]) {
      final s = _satchel();
      expect(repairFinaleSatchel(phase: phase, oilGiven: false, satchel: s),
          isEmpty);
      expect(s.carried, isEmpty);
    }
  });
}
