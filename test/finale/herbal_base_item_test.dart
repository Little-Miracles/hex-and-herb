// The made Yaga base becomes the satchel item `herbal_base`, also on restore.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/kitchen_store.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/kitchen_rig.dart';

ArtifactsState _satchel() => ArtifactsState.fromItems([
      ArtifactItem(
          id: 'herbal_base', label: 'b', image: 'b', collected: false, gather: false),
    ]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final cfg = kitchenConfig();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    KitchenStore.instance.forget();
  });
  tearDown(KitchenStore.instance.forget);

  test('making the base collects herbal_base once', () async {
    final satchel = _satchel();
    final game = await KitchenStore.instance.open(cfg,
        ledger: MemoryKitchenLedger(),
        recipes: RecipeStore.forTesting(),
        artifacts: satchel);
    gatherAll(game);
    expect(satchel.isCollected('herbal_base'), isFalse);
    for (var i = 0; i < cfg.strokes; i++) {
      game.chop();
    }
    game.chooseVessel('box');
    expect(satchel.isCollected('herbal_base'), isTrue);
    expect(satchel.carried.map((e) => e.id), ['herbal_base']);
  });

  test('a saved game with the base has the item after restore', () async {
    final saved = {
      'gathered': cfg.required.toList(),
      'penalised': <String>[],
      'strokes': cfg.strokes,
      'base': true,
    };
    SharedPreferences.setMockInitialValues(
        {KitchenStore.prefsKey: jsonEncode(saved)});
    final satchel = _satchel();
    final game = await KitchenStore.instance.open(cfg,
        ledger: MemoryKitchenLedger(),
        recipes: RecipeStore.forTesting(),
        artifacts: satchel);
    expect(game.baseMade, isTrue);
    expect(satchel.isCollected('herbal_base'), isTrue);
  });

  test('a used-up base is not given back', () async {
    final satchel = _satchel();
    satchel.collect('herbal_base');
    satchel.consume('satchel', 'herbal_base');
    SharedPreferences.setMockInitialValues({
      KitchenStore.prefsKey: jsonEncode({
        'gathered': cfg.required.toList(),
        'penalised': <String>[],
        'strokes': cfg.strokes,
        'base': true,
      })
    });
    await KitchenStore.instance.open(cfg,
        ledger: MemoryKitchenLedger(),
        recipes: RecipeStore.forTesting(),
        artifacts: satchel);
    expect(satchel.carried, isEmpty);
  });

  test('artifacts.json lists the four finale cards, not collected', () {
    final raw = jsonDecode(_read('assets/data/artifacts.json')) as Map;
    final items = <String, Map>{};
    for (final c in raw['containers'] as List) {
      for (final i in (c as Map)['items'] as List) {
        items[(i as Map)['id'] as String] = i;
      }
    }
    for (final id in [
      'herbal_base',
      'magician_part',
      'elixir',
      'flaxseed_oil_spoon'
    ]) {
      expect(items[id], isNotNull, reason: id);
      expect(items[id]!['collected'], isFalse, reason: id);
    }
  });
}

String _read(String path) => File(path).readAsStringSync();
