// The four spell cards at the Wizard's tower. A wrong card only wobbles; this
// class has no points ledger, so a card can never change the score.
import 'dart:math';

enum TowerCard { right, wrongHide, wrongRain, wrongClay }

enum TowerTap { right, wrongWobble, ignored }

class TowerSpellChoice {
  TowerSpellChoice({Random? random})
      : order = ([...TowerCard.values]..shuffle(random ?? Random()));

  /// The cards from top to bottom, shuffled once per tower visit.
  final List<TowerCard> order;

  TowerCard? _wobbling;
  bool _done = false;
  int _rightTaps = 0;

  /// The card that is wobbling now.
  TowerCard? get wobbling => _wobbling;

  /// True once the right card was tapped.
  bool get done => _done;

  /// 0 or 1, ever.
  int get rightTaps => _rightTaps;

  TowerTap tap(TowerCard c) {
    if (_done || _wobbling != null) return TowerTap.ignored;
    if (c == TowerCard.right) {
      _done = true;
      _rightTaps = 1;
      return TowerTap.right;
    }
    _wobbling = c;
    return TowerTap.wrongWobble;
  }

  /// The wobble timer calls this when the card has stopped.
  void wobbleEnded() => _wobbling = null;
}
