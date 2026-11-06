/// Small in-memory record of the spell game, read by the book later.
class SpellProgress {
  SpellProgress._();
  static final SpellProgress instance = SpellProgress._();

  /// 1 = first try, 2 = second try, ... (the attempt that is running now, or
  /// the one that was won).
  int attempts = 0;
}
