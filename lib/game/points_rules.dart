/// Point amounts that live in code rather than in a data file (27 Nov: one
/// action, one number — a mistake costs what the right action pays). Kept in
/// one place so a test can check that each pair has the same size.
class PointsRules {
  PointsRules._();

  /// The intro satchel: the right item (candle, spell) and a wrong one.
  static const int introRightItem = 5;
  static const int introWrongItem = 5;

  /// Lighting the candle in the intro (no wrong counterpart).
  static const int candleLit = 1;

  /// The Wizard's crystals: caught from a pumpkin, or the pumpkin got away.
  static const int crystalCaught = 5;
  static const int crystalMissed = 5;

  /// Small right choices on the roads (rope, gate, spell cards) and the
  /// wrong ones next to them.
  static const int rightChoice = 1;
  static const int wrongChoice = 1;
}
