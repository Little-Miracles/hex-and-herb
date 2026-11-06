// Property tests for the satchel and the Academy's Continue rule (pure Dart).
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/satchel_state.dart';

import '../helpers/prop_test.dart';

SatchelState _fresh() => SatchelState.fromItems([
      SatchelItem(id: 'book', label: 'b', image: 'b', collected: true, gather: false),
      SatchelItem(id: 'spell', label: 's', image: 's', collected: false, gather: true),
      SatchelItem(id: 'candle', label: 'c', image: 'c', collected: false, gather: true),
      SatchelItem(id: 'later', label: 'l', image: 'l', collected: false, gather: false),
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

  test('a returning visit has everything collected', () {
    final satchel = _fresh()..collectAllGathered();
    expect(satchel.canContinue, isTrue);
    expect(satchel.isCollected('later'), isFalse);
  });
}
