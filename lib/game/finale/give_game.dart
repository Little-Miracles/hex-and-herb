import 'package:flutter/foundation.dart';

import '../artifacts_state.dart';
import '../journal_state.dart';

enum GiveResult { oilGiven, oilFirstHint, elixirGiven, ignored }

/// The give step, without any UI: the spoon of oil first, then the elixir.
/// The elixir before the oil gives only a hint (no points, nothing lost).
class GiveGame extends ChangeNotifier {
  GiveGame(this.journal, this.satchel, {this.taskId = 'guest_vodyanoy'});

  static const String oilId = 'flaxseed_oil_spoon';
  static const String elixirId = 'elixir';
  static const String container = 'satchel';

  final JournalState journal;
  final ArtifactsState satchel;
  final String taskId;

  bool _oil = false;
  bool _elixir = false;

  bool get oilGiven => _oil;
  bool get elixirGiven => _elixir;

  /// A saved state (after a reload).
  void restore({required bool oilGiven}) {
    if (_elixir) return;
    _oil = oilGiven;
    notifyListeners();
  }

  GiveResult tapOil() {
    if (_oil || _elixir) return GiveResult.ignored;
    _oil = true;
    satchel.consume(container, oilId);
    notifyListeners();
    return GiveResult.oilGiven;
  }

  GiveResult tapElixir() {
    if (_elixir) return GiveResult.ignored;
    if (!_oil) return GiveResult.oilFirstHint;
    _elixir = true;
    journal.complete(taskId);
    satchel.consume(container, elixirId);
    notifyListeners();
    return GiveResult.elixirGiven;
  }
}
