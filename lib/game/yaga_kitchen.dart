/// Where the kitchen writes what happens. `JournalState` is the real one.
abstract class KitchenLedger {
  /// Writes one event once: [points] > 0 earns, < 0 takes away (the real
  /// journal lets the score go below 0). A second call with the same [id]
  /// does nothing.
  bool record(String id, {required String text, required int points});
}

/// What a tap on an item did (the hut bundles and the laboratory table).
enum GatherResult { right, wrong, wrongAgain, ignored }
