// The price rule of the Academy cards, the random leaf place and the drop
// verdict (pure Dart).
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/academy_return_config.dart';
import 'package:hex_and_herb/game/academy_cards.dart';
import 'package:hex_and_herb/game/journal_state.dart';

const _recipe =
    AcademyCardDef(id: 'recipe', image: 'r', price: 100, isRecipe: true);
const _hero = AcademyCardDef(id: 'hero', image: 'h', price: 100);
const _hero2 = AcademyCardDef(id: 'hero2', image: 'h2', price: 100);
const _all = [_recipe, _hero, _hero2];

void main() {
  group('price rule', () {
    test('the recipe is always given, even with 0 stars', () {
      expect(canTakeCard(_recipe, _all, {}, 0), isTrue);
      expect(canTakeCard(_recipe, _all, {}, 30), isTrue);
    });

    test('the recipe costs what is there when the stars do not reach it', () {
      expect(chargeFor(_recipe, 250), 100);
      expect(chargeFor(_recipe, 30), 30);
      expect(chargeFor(_recipe, 0), 0);
      expect(chargeFor(_recipe, -4), 0);
    });

    test('a hero needs its price on top of what the recipe still needs', () {
      expect(canTakeCard(_hero, _all, {}, 199), isFalse);
      expect(canTakeCard(_hero, _all, {}, 200), isTrue);
      expect(canTakeCard(_hero, _all, {'recipe'}, 99), isFalse);
      expect(canTakeCard(_hero, _all, {'recipe'}, 100), isTrue);
    });

    test('a taken card cannot be taken again', () {
      expect(canTakeCard(_recipe, _all, {'recipe'}, 500), isFalse);
      expect(canTakeCard(_hero, _all, {'recipe', 'hero'}, 500), isFalse);
    });

    test('stars never go below 0 over any order of taking', () {
      final random = Random(7);
      for (var run = 0; run < 300; run++) {
        var stars = random.nextInt(450);
        final taken = <String>{};
        for (var step = 0; step < 6; step++) {
          final card = _all[random.nextInt(_all.length)];
          if (!canTakeCard(card, _all, taken, stars)) continue;
          stars -= chargeFor(card, stars);
          taken.add(card.id);
          expect(stars, greaterThanOrEqualTo(0));
        }
      }
    });

    test('journal.spend pays at most the score and is no mistake', () {
      final j = JournalState.fromDefs(const []);
      j.award(30);
      expect(j.spend(100), 30);
      expect(j.score, 0);
      expect(j.spend(10), 0);
      expect(j.score, 0);
      j.award(250);
      expect(j.spend(100), 100);
      expect(j.score, 150);
    });
  });

  group('the shelf', () {
    test('exactly one leaf, at a random place, every sign valid', () {
      final seen = <int>{};
      for (var seed = 0; seed < 200; seed++) {
        final signs = assignSigns(Random(seed));
        expect(signs.length, 4);
        expect(signs.where((s) => s == ShelfSign.leaf).length, 1);
        seen.add(signs.indexOf(ShelfSign.leaf));
      }
      expect(seen, {0, 1, 2, 3});
    });

    test('false places carry different signs', () {
      final signs = assignSigns(Random(3));
      expect(signs.toSet().length, 4);
    });

    test('drop verdicts', () {
      const signs = [
        ShelfSign.moon,
        ShelfSign.leaf,
        ShelfSign.skull,
        ShelfSign.mushroom
      ];
      expect(dropResult(1, signs), ShelfDrop.right);
      expect(dropResult(0, signs), ShelfDrop.wrong);
      expect(dropResult(3, signs), ShelfDrop.wrong);
      expect(dropResult(-1, signs), ShelfDrop.none);
    });

    test('placeUnder finds the rect under a point', () {
      final rects = [
        const Rect.fromLTWH(0, 0, 10, 10),
        const Rect.fromLTWH(20, 0, 10, 10)
      ];
      expect(placeUnder(const Offset(25, 5), rects), 1);
      expect(placeUnder(const Offset(15, 5), rects), -1);
    });
  });

  group('the data file', () {
    final cfg = AcademyReturnConfig.parse(
        File(AcademyReturnConfig.assetPath).readAsStringSync());

    test('4 places, 7 cards (the recipe first), prices in data', () {
      expect(cfg.places.length, 4);
      expect(cfg.cards.length, 7);
      expect(cfg.cards.first.isRecipe, isTrue);
      expect(cfg.cards.where((c) => c.isRecipe).length, 1);
      expect(cfg.cards.every((c) => c.price > 0), isTrue);
      expect(cfg.debugStars, 300);
    });

    test('every picture of the cards exists', () {
      for (final c in cfg.cards) {
        expect(File(c.image).existsSync(), isTrue, reason: c.image);
      }
    });

    test('texts: the author lines, the number filled in', () {
      expect(cfg.text('count', n: 42),
          'You earned 42 stars tonight. The Academy pays in cards — choose.');
      expect(cfg.text('take', n: 100), 'Take it — 100 ★');
      expect(cfg.text('nope'), 'TODO: text from author');
    });
  });
}
