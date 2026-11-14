// The hut data file still loads, and a bad file is rejected naming the field.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/yaga_kitchen_config.dart';

Map<String, dynamic> _json() =>
    jsonDecode(File('assets/data/yaga_kitchen.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('the data file loads with the seven swaying bundles', () {
    final cfg = YagaKitchenConfig.fromJson(_json());
    expect(cfg.herbs.map((h) => h.id).toSet(),
        cfg.hunt.swayHerbIds.values.toSet());
    // Every bundle is a painted one on the hut picture.
    expect(cfg.herbs.where((h) => h.drawn != null), isEmpty);
  });

  test('a rectangle outside the picture is rejected, naming the field', () {
    final json = _json();
    (json['herbs'] as List)[0]['rect'] = [640, 95, 2000, 195];
    expect(
        () => YagaKitchenConfig.fromJson(json),
        throwsA(isA<KitchenConfigError>()
            .having((e) => e.field, 'field', 'herbs[0].rect[2]')));
  });

  test('a missing section is rejected', () {
    final json = _json()..remove('timings');
    expect(() => YagaKitchenConfig.fromJson(json),
        throwsA(isA<KitchenConfigError>()));
  });
}
