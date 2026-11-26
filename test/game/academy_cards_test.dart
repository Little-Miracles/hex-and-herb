// The price rule of the Academy cards, the random leaf place and the drop
// verdict (pure Dart).
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/academy_return_config.dart';
import 'package:hex_and_herb/game/academy_cards.dart';
import 'package:hex_and_herb/game/journal_state.dart';

const _hero = AcademyCardDef(id: 'hero', image: 'h', price: 150);
const _cross = AcademyCardDef(id: 'cross', image: 'c', price: 50);
const _all = [_cross, _hero];

void main() {
  group('price rule', () {
    test('a card needs its full price in stars', () {
      expect(canTakeCard(_hero, {}, 149), isFalse);
      expect(canTakeCard(_hero, {}, 150), isTrue);
      expect(canTakeCard(_cross, {}, 49), isFalse);
      expect(canTakeCard(_cross, {}, 50), isTrue);
      expect(canTakeCard(_hero, {}, 0), isFalse);
      expect(canTakeCard(_hero, {}, -3), isFalse);
    });

    test('there is no recipe price and no reserve', () {
      // Nothing is kept back for anything else.
      expect(canTakeCard(_cross, {}, 50), isTrue);
      expect(canTakeCard(_hero, {'cross'}, 150), isTrue);
    });

    test('a taken card cannot be taken again', () {
      expect(canTakeCard(_hero, {'hero'}, 500), isFalse);
      expect(canTakeCard(_cross, {'cross'}, 500), isFalse);
    });

    test('stars never go below 0 over any order of taking', () {
      final random = Random(7);
      for (var run = 0; run < 300; run++) {
        var stars = random.nextInt(450);
        final taken = <String>{};
        for (var step = 0; step < 6; step++) {
          final card = _all[random.nextInt(_all.length)];
          if (!canTakeCard(card, taken, stars)) continue;
          stars -= card.price;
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
        expect(signs.length, 3);
        expect(signs.where((s) => s == ShelfSign.leaf).length, 1);
        seen.add(signs.indexOf(ShelfSign.leaf));
      }
      expect(seen, {0, 1, 2});
    });

    test('false places carry different signs', () {
      final signs = assignSigns(Random(3));
      expect(signs.toSet().length, 3);
    });

    test('drop verdicts', () {
      const signs = [ShelfSign.moon, ShelfSign.leaf, ShelfSign.skull];
      expect(dropResult(1, signs), ShelfDrop.right);
      expect(dropResult(0, signs), ShelfDrop.wrong);
      expect(dropResult(2, signs), ShelfDrop.wrong);
      expect(dropResult(3, signs), ShelfDrop.none);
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

    test('3 places measured on the picture, still shelves', () {
      final p = cfg.places;
      expect(p.length, 3);
      expect([p[0].x, p[0].y], [0.278, 0.474]);
      expect([p[1].x, p[1].y], [0.278, 0.578]);
      expect([p[2].x, p[2].y], [0.180, 0.378]);
      expect(cfg.bobAmp, 0);
    });

    test('6 cards, no recipe card; heroes 150, the Crossroads card 50', () {
      expect(cfg.cards.map((c) => c.id).toList(),
          ['crossroads', 'vodyanoy', 'leshy', 'dragon', 'mage', 'yaga']);
      for (final c in cfg.cards) {
        expect(c.price, c.id == 'crossroads' ? 50 : 150, reason: c.id);
      }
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
      expect(cfg.text('price_tag', n: 150), '150 ★');
      expect(cfg.text('recipe_gift'),
          'You walked the whole road, apprentice. The recipe is our gift to you — keep it, print it, cook it.');
      expect(cfg.text('print_unavailable'),
          'Printing is not available here — open the game in a browser to print.');
      expect(cfg.text('nope'), 'TODO: text from author');
    });
  });
}
