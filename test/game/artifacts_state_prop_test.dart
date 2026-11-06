// Property tests for the satchel and the Academy's Continue rule (pure Dart).
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/artifacts_state.dart';

import '../helpers/prop_test.dart';

ArtifactsState _fresh() => ArtifactsState.fromItems([
      ArtifactItem(id: 'book', label: 'b', image: 'b', collected: true, gather: false),
      ArtifactItem(id: 'spell', label: 's', image: 's', collected: false, gather: true),
      ArtifactItem(id: 'candle', label: 'c', image: 'c', collected: false, gather: true),
      ArtifactItem(id: 'later', label: 'l', image: 'l', collected: false, gather: false),
    ]);

const _ids = ['book', 'spell', 'candle', 'later', 'unknown'];

void main() {
  propTest('Continue never appears before both things are collected', (random) {
    final gen = Gen(random);
    final satchel = _fresh();
    final collected = <String>{};
    for (var i = 0; i < gen.intInRange(0, 15); i++) {
      final id = gen.pick(_ids);
      satchel.collect(id);
      if (id == 'spell' || id == 'candle') collected.add(id);
      expect(satchel.canContinue, collected.length == 2,
          reason: 'collected $collected');
    }
  });

  propTest('collecting an item twice never duplicates it', (random) {
    final gen = Gen(random);
    final satchel = _fresh();
    final seen = <String>{'book'};
    for (var i = 0; i < gen.intInRange(0, 20); i++) {
      final id = gen.pick(_ids);
      final added = satchel.collect(id);
      final isNew = id != 'unknown' && seen.add(id);
      expect(added, isNew);
      final ids = satchel.carried.map((e) => e.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      expect(ids.toSet(), seen);
      expect(satchel.items, hasLength(4));
    }
  });

  propTest('containers never lose items unless they are consumed', (random) {
    final gen = Gen(random);
    ArtifactItem item(String id) =>
        ArtifactItem(id: id, label: id, image: id, collected: false, gather: false);
    final state = ArtifactsState.fromData([
      ArtifactContainer(id: 'satchel', label: 's', image: 's', items: [item('a'), item('b')]),
      ArtifactContainer(id: 'basket', label: 'b', image: 'b', items: [item('x'), item('y'), item('z')]),
    ]);
    const all = ['a', 'b', 'x', 'y', 'z', 'unknown'];
    const boxes = ['satchel', 'basket', 'nothing'];
    final inside = <String>{}; // what must be inside right now
    final gone = <String>{}; // consumed for good
    for (var i = 0; i < gen.intInRange(0, 30); i++) {
      final id = gen.pick(all);
      switch (gen.intInRange(0, 2)) {
        case 0:
          state.collect(id);
          if (all.contains(id) && id != 'unknown' && !gone.contains(id)) {
            inside.add(id);
          }
        case 1:
          final box = gen.pick(boxes);
          final consumed = state.consume(box, id);
          final owner = {'a': 'satchel', 'b': 'satchel', 'x': 'basket', 'y': 'basket', 'z': 'basket'}[id];
          if (owner == box && inside.remove(id)) {
            expect(consumed, isTrue);
            gone.add(id);
          } else {
            expect(consumed, isFalse);
          }
        default:
          final box = gen.pick(boxes);
          state.consumeAll(box);
          final owned = box == 'satchel'
              ? const {'a', 'b'}
              : (box == 'basket' ? const {'x', 'y', 'z'} : const <String>{});
          for (final id in owned.intersection(inside)) {
            gone.add(id);
          }
          inside.removeAll(owned);
      }
      final carried = state.carried.map((e) => e.id).toSet();
      expect(carried, inside);
      // Only consumed items are ever missing from what was collected.
      expect(carried.intersection(gone), isEmpty);
    }
  });

  test('a returning visit has everything collected', () {
    final satchel = _fresh()..collectAllGathered();
    expect(satchel.canContinue, isTrue);
    expect(satchel.isCollected('later'), isFalse);
  });
}
