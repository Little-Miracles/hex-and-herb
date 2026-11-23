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
        'Lemon, flaxseed oil and honey wait on my table. Bring them, then we catch some starlight.');
    expect(lab.text('goal_table'),
        "Take lemon, flaxseed oil and honey from the Wizard's table.");
    expect(lab.text('goal_telescope'),
        'Catch the starlight: turn the telescope rings.');
    expect(lab.text('starlight'),
        'Starlight caught. Go — the Water Spirit is waiting.');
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
