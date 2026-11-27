import 'dart:math';

import 'rope_round.dart' show PointsLedger;
import 'points_rules.dart';

/// The four spell cards at the hut. Exactly one is right.
enum SpellCardId { right, wrongFront, wrongMoon, wrongHop }

/// What one tap on a card did.
enum SpellTap {
  /// The right words: the hut will turn (reported once).
  right,

  /// A wrong card, tapped for the first time: one point is taken.
  wrong,

  /// Nothing happens: the card is already gone, or the choice is over.
  ignored,
}

/// Rules of the spell choice without any UI. The order of the cards is
/// shuffled for every new choice. A wrong card costs one point, once per
/// card, and fades away; the right card ends the choice.
class SpellChoice {
  SpellChoice({required this.ledger, Random? random})
      : order = (List<SpellCardId>.of(SpellCardId.values)
          ..shuffle(random ?? Random()));

  final PointsLedger ledger;

  /// Cards from top to bottom.
  final List<SpellCardId> order;

  final Set<SpellCardId> _faded = {};
  bool _done = false;
  int _lost = 0;
  int _rightTaps = 0;

  /// Wrong cards that have faded away.
  Set<SpellCardId> get faded => Set.unmodifiable(_faded);

  /// True once the right card was tapped.
  bool get done => _done;

  /// Points really taken so far.
  int get pointsLost => _lost;

  /// How many times the right card started the turn (0 or 1, ever).
  int get turnStarts => _rightTaps;

  SpellTap tap(SpellCardId card) {
    if (_done || _faded.contains(card)) return SpellTap.ignored;
    if (card == SpellCardId.right) {
      _done = true;
      _rightTaps++;
      ledger.award(PointsRules.rightChoice, reason: 'Right spell card');
      return SpellTap.right;
    }
    _faded.add(card);
    _lost += ledger.deduct(PointsRules.wrongChoice, reason: 'Wrong spell card');
    return SpellTap.wrong;
  }
}
