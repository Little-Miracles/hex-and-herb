import 'dart:math';

import '../data/yaga_kitchen_config.dart';
import 'yaga_kitchen.dart';

/// Which jar stands where on one visit to the hut. The right jars (ginger and
/// turmeric) are put on different random places out of all places (the
/// cupboard counts as one); every other place gets decoys. Nothing is
/// unreachable: every place can be tapped.
class JarPlacement {
  JarPlacement(this.spotItems, this.cupboard);

  /// The cupboard's id among the places.
  static const String cupboardId = 'cupboard';

  /// Item on each jar spot (spot id -> item id).
  final Map<String, String> spotItems;

  /// The eight jars in the cupboard, in the order they are shown.
  final List<JarDef> cupboard;

  /// The place (a spot id or [cupboardId]) where [item] stands, or null.
  String? placeOf(String item) {
    for (final e in spotItems.entries) {
      if (e.value == item) return e.key;
    }
    return cupboard.any((j) => j.item == item) ? cupboardId : null;
  }

  /// Draws a placement. Right jars already in the satchel are not placed.
  factory JarPlacement.draw(
      YagaKitchenConfig cfg, KitchenGame game, Random random) {
    final places = [cupboardId, for (final s in cfg.jarSpots) s.id]
      ..shuffle(random);
    final rights = [for (final j in cfg.rightJars) if (!game.has(j.item)) j];
    final rightAt = <String, JarDef>{
      for (var i = 0; i < rights.length; i++) places[i]: rights[i],
    };
    final decoys = cfg.decoyJars..shuffle(random);
    var next = 0;
    final spotItems = <String, String>{};
    for (final s in cfg.jarSpots) {
      final right = rightAt[s.id];
      spotItems[s.id] = right != null ? right.item : decoys[next++].item;
    }
    final cupboard = <JarDef>[
      if (rightAt[cupboardId] != null) rightAt[cupboardId]!,
    ];
    while (cupboard.length < 8) {
      cupboard.add(decoys[next++]);
    }
    cupboard.shuffle(random);
    return JarPlacement(spotItems, cupboard);
  }
}
