// Shared setup for the kitchen tests: the real data file, a ledger in memory.
import 'dart:convert';
import 'dart:io';

import 'package:hex_and_herb/data/yaga_kitchen_config.dart';
import 'package:hex_and_herb/game/yaga_kitchen.dart';

/// The real `assets/data/yaga_kitchen.json`.
YagaKitchenConfig kitchenConfig() => YagaKitchenConfig.fromJson(
    Map<String, dynamic>.from(
        jsonDecode(File('assets/data/yaga_kitchen.json').readAsStringSync())
            as Map));

/// One journal event.
class KitchenEvent {
  KitchenEvent(this.id, this.text, this.points);
  final String id;
  final String text;
  final int points;
}

/// A journal in memory. Same rules as the real one: an id is written once,
/// the score never goes below 0.
class MemoryKitchenLedger implements KitchenLedger {
  MemoryKitchenLedger([this.score = 0]);

  int score;
  final List<KitchenEvent> events = [];

  @override
  bool record(String id, {required String text, required int points}) {
    if (events.any((e) => e.id == id)) return false;
    final real = points >= 0 ? points : -(-points < score ? -points : score);
    score += real;
    events.add(KitchenEvent(id, text, real));
    return true;
  }
}

/// Gathers all six ingredients with the right taps.
void gatherAll(KitchenGame g) {
  g.tapBundle('h1');
  g.tapBundle('h3');
  g.tapBundle('h5');
  g.tapJar('jar_ginger');
  g.tapJar('jar_turmeric');
  g.tapAloe();
}
