import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── The card prices ──────────────────────────────────────────────────────────

/// One card the Academy pays with. Prices come from
/// `assets/data/academy_return.json`.
@immutable
class AcademyCardDef {
  const AcademyCardDef({
    required this.id,
    required this.image,
    required this.price,
    this.isRecipe = false,
    this.title = '',
  });

  final String id;
  final String image;
  final int price;

  /// The recipe card: always given, even when the stars do not reach its price.
  final bool isRecipe;

  /// Label drawn on the recipe card's back (code, no picture).
  final String title;
}

/// What taking [card] costs now: a hero costs its price; the recipe costs its
/// price or whatever stars are left, so the score never goes below 0.
int chargeFor(AcademyCardDef card, int stars) {
  final have = stars < 0 ? 0 : stars;
  if (!card.isRecipe) return card.price;
  return card.price < have ? card.price : have;
}

/// The stars kept back for the recipe while it is not taken yet, so heroes
/// cannot eat its price (the recipe is the reward of the quest).
int reservedFor(List<AcademyCardDef> cards, Set<String> taken) {
  var sum = 0;
  for (final c in cards) {
    if (c.isRecipe && !taken.contains(c.id)) sum += c.price;
  }
  return sum;
}

/// True when [card] can be taken with [stars] stars.
bool canTakeCard(AcademyCardDef card, List<AcademyCardDef> all,
    Set<String> taken, int stars) {
  if (taken.contains(card.id)) return false;
  if (card.isRecipe) return true;
  final free = stars - reservedFor(all, taken);
  return free >= card.price;
}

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
enum ShelfSign { leaf, moon, skull, mushroom }

/// One sign for each place: the leaf at a random place, the false signs
/// shuffled over the others. [count] is at most 4 (one of each sign).
List<ShelfSign> assignSigns(math.Random random, {int count = 4}) {
  final fakes = [ShelfSign.moon, ShelfSign.skull, ShelfSign.mushroom]
    ..shuffle(random);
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
