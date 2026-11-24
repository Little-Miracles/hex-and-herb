import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/data/yaga_kitchen_config.dart' show kMissingText;

void main() {
  final lab = LabConfig.fromJson(
      jsonDecode(File('assets/data/finale_lab.json').readAsStringSync())
          as Map<String, dynamic>);

  test('the table row has the six items in the required order', () {
    expect(lab.table.order,
        ['lemon', 'honey', 'olive_oil', 'lime', 'flaxseed_oil', 'maple_syrup']);
    for (final id in lab.table.order) {
      expect(lab.item(id), isNotNull, reason: id);
    }
    expect(lab.table.minItemPx, 44);
    expect(lab.table.glideMs, inInclusiveRange(1000, 2000));
    expect(lab.table.toTelescopeMs, lessThanOrEqualTo(1500));
  });

  test('table texts are the author words', () {
    expect(lab.text('table_ask'),
        'Thank you, apprentice! Tonight Jupiter meets the Moon — once in a hundred years — but my telescope lens is covered in star dust. Wipe it clean, then turn the rings and catch the starlight for your vial.');
    expect(lab.text('table_ask_2'),
        'The light of the stars cannot be bought — only earned. Help me tonight, and a spark of it will go into your elixir.');
    expect(lab.text('two_halves'),
        'Every elixir has two halves that balance each other: the earthly one — herbs — and the heavenly one — light. Whichever half comes first, ours is right here. Let us begin!');
    expect(lab.text('goal_table'),
        'Find the real lemon, flaxseed oil and honey. Each one hides among look-alikes!');
    expect(lab.text('goal_telescope'),
        'Tap the telescope: first wipe the dusty lens, then turn the rings to catch the starlight.');
    expect(lab.text('starlight'), 'Starlight caught — well done, apprentice!');
  });
  test('repeat lines (19 Nov) and decoy lines are supplied', () {
    for (final k in ['idle_table', 'idle_telescope', 'idle_done']) {
      expect(lab.text(k), isNot(kMissingText), reason: k);
    }
    for (final k in ['wrong_olive_oil', 'wrong_lime', 'wrong_maple_syrup']) {
      expect(lab.text(k), isNot(kMissingText), reason: k);
    }
  });
}
