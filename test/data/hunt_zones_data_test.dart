import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/yaga_kitchen_config.dart';

void main() {
  final raw = jsonDecode(File('assets/data/yaga_kitchen.json').readAsStringSync())
      as Map<String, dynamic>;
  final cfg = YagaKitchenConfig.fromJson(raw);
  final hunt = cfg.hunt;

  test('exactly 7 zones: 3 right, 4 decoys', () {
    expect(hunt.zones.length, 7);
    expect(hunt.zones.where((z) => z.right).map((z) => z.id).toSet(),
        {'thyme', 'marjoram', 'rosemary'});
    expect(hunt.zones.where((z) => !z.right).map((z) => z.id).toSet(),
        {'dill', 'garlic', 'hops', 'wormwood'});
  });

  test('no two zones overlap by any area', () {
    for (var i = 0; i < hunt.zones.length; i++) {
      for (var j = i + 1; j < hunt.zones.length; j++) {
        final o = hunt.zones[i].rect.intersect(hunt.zones[j].rect);
        final area = (o.width > 0 && o.height > 0) ? o.width * o.height : 0;
        expect(area, 0, reason: '${hunt.zones[i].id} / ${hunt.zones[j].id}');
      }
    }
  });

  test('every zone has a swaying bundle and a ledger text', () {
    for (final z in hunt.zones) {
      expect(cfg.herb(hunt.swayHerbIds[z.id]!), isNotNull, reason: z.id);
      if (z.right) {
        expect(hunt.text('herb_found_${z.id}'), isNotEmpty);
      } else {
        expect(hunt.text('decoy_${z.id}'), isNotEmpty);
      }
    }
    expect(hunt.text('base_ready'), 'Herbal base ready');
  });

  test('texts equal the author words', () {
    const expected = {
      'hut_intro':
          'Three herbs hang under my ceiling: thyme, marjoram and rosemary. Look in your book — it shows you what they look like. My cat knows them too.',
      'goal_herbHunt':
          'Find the three herbs from your book under the ceiling. Watch the cat.',
      'goal_mortar': 'Grind the herbs: draw circles in the mortar.',
      'herb_found_thyme': 'Herb found: Thyme',
      'herb_found_marjoram': 'Herb found: Marjoram',
      'herb_found_rosemary': 'Herb found: Rosemary',
      'decoy_dill': 'Dill? That is for pickles, not for a Water Spirit!',
      'decoy_garlic':
          'Garlic? Are you hunting vampires or curing a Water Spirit?!',
      'decoy_hops': "Hops are for the Leshy's beer. Put them back.",
      'decoy_wormwood':
          'Wormwood! Bitter as my mother-in-law. Not that one.',
      'mortar_start': 'Round and round, child. Like stirring porridge.',
      'done_bubble':
          'Not bad, apprentice! You did not even break my mortar. Here — ginger, turmeric and aloe from my own shelf. Take it all to the crossroads.',
      'base_ready': 'Herbal base ready',
      'herbs_counter': 'Herbs {n}/3',
      'find_them': 'Find them',
      'herbarium_tab_label': 'Herbarium',
      'herbarium_name_thyme': 'Thyme',
      'herbarium_hint_thyme': 'Tiny round leaves on thin woody stems',
      'herbarium_name_marjoram': 'Marjoram',
      'herbarium_hint_marjoram': 'Soft, fluffy grey-green sprigs',
      'herbarium_name_rosemary': 'Rosemary',
      'herbarium_hint_rosemary': 'Silver-green needles, like a little pine',
      'herbarium_bottom': "Find these three bundles under Baba Yaga's ceiling.",
    };
    expected.forEach((k, v) => expect(cfg.texts[k], v, reason: k));
    for (final k in [
      'idle_herbHunt',
      'idle_mortar',
      'idle_done',
      'slot_label_thyme',
      'slot_label_marjoram',
      'slot_label_rosemary',
    ]) {
      expect(cfg.texts[k], kMissingText, reason: k);
    }
  });

  test('a missing hunt block is a config error', () {
    final bad = Map<String, dynamic>.from(raw)..remove('hunt');
    expect(() => YagaKitchenConfig.fromJson(bad),
        throwsA(isA<KitchenConfigError>()));
  });
}
