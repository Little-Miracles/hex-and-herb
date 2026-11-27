import 'package:hex_and_herb/game/rope_round.dart';

/// A points ledger in memory, for tests. Never goes below 0.
class MemoryLedger implements PointsLedger {
  MemoryLedger([this._score = 0]);

  int _score;

  /// Every amount really taken, in order.
  final List<int> taken = <int>[];

  @override
  int get score => _score;

  @override
  int award(int amount, {String reason = ''}) {
    if (amount <= 0) return 0;
    _score += amount;
    return amount;
  }

  @override
  int deduct(int amount, {String reason = ''}) {
    final t = amount.clamp(0, _score);
    if (t == 0) return 0;
    _score -= t;
    taken.add(t);
    return t;
  }
}
