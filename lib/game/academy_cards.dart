import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── The card prices ──────────────────────────────────────────────────────────

/// One card the Academy pays with. Prices come from
/// `assets/data/academy_return.json`. The recipe is not a card: it is the
/// free gift of the quest.
@immutable
class AcademyCardDef {
  const AcademyCardDef({
    required this.id,
    required this.image,
    required this.price,
  });

  final String id;
  final String image;
  final int price;
}

/// True when [card] can be taken with [stars] stars: not taken yet and
/// paid in full. The stars never go below 0. In a replay of the demo the
/// shop is closed ([shopClosed]): no card can be taken, whatever the stars.
bool canTakeCard(AcademyCardDef card, Set<String> taken, int stars,
        {bool shopClosed = false}) =>
    !shopClosed && !taken.contains(card.id) && stars >= card.price;

// ── The taken cards ──────────────────────────────────────────────────────────

/// The cards the player took, saved locally (so a reload keeps them).
class AcademyCardsStore extends ChangeNotifier {
  AcademyCardsStore({bool persist = true}) : _persist = persist;

  /// For tests: nothing is saved.
  AcademyCardsStore.forTesting() : _persist = false;

  static final AcademyCardsStore instance = AcademyCardsStore();

  static const String prefsKey = 'academy_cards_taken';

  final bool _persist;
  final Set<String> _taken = {};

  Set<String> get taken => Set.unmodifiable(_taken);
  bool has(String id) => _taken.contains(id);

  Future<void> load() async {
    if (!_persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null) return;
      _taken
        ..clear()
        ..addAll((jsonDecode(raw) as List).map((e) => e.toString()));
      notifyListeners();
    } catch (_) {/* best effort */}
  }

  Future<void> add(String id) async {
    if (!_taken.add(id)) return;
    notifyListeners();
    await _save();
  }

  /// Play again: forgets the cards and removes the saved copy.
  Future<void> reset() async {
    _taken.clear();
    if (_persist) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(prefsKey);
      } catch (_) {/* best effort */}
    }
    notifyListeners();
  }

  Future<void> _save() async {
    if (!_persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, jsonEncode(_taken.toList()));
    } catch (_) {/* best effort */}
  }
}

// ── The shelf game ───────────────────────────────────────────────────────────

/// The signs on the brass plates. The leaf is the one on the book's spine.
enum ShelfSign { leaf, moon, skull }

/// One sign for each place: the leaf at a random place, the false signs
/// shuffled over the others. [count] is at most 3 (one of each sign).
List<ShelfSign> assignSigns(math.Random random, {int count = 3}) {
  final fakes = [ShelfSign.moon, ShelfSign.skull]..shuffle(random);
  final leafAt = random.nextInt(count);
  final out = <ShelfSign>[];
  var f = 0;
  for (var i = 0; i < count; i++) {
    out.add(i == leafAt ? ShelfSign.leaf : fakes[f++ % fakes.length]);
  }
  return out;
}

/// What happened to a dropped book.
enum ShelfDrop { right, wrong, none }

/// The place under [point] (the first whose rect contains it), or -1.
int placeUnder(Offset point, List<Rect> places) {
  for (var i = 0; i < places.length; i++) {
    if (places[i].contains(point)) return i;
  }
  return -1;
}

/// Right place, false place, or no place at all.
ShelfDrop dropResult(int place, List<ShelfSign> signs) {
  if (place < 0 || place >= signs.length) return ShelfDrop.none;
  return signs[place] == ShelfSign.leaf ? ShelfDrop.right : ShelfDrop.wrong;
}
