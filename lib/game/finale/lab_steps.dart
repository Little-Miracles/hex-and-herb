import 'package:flutter/foundation.dart';

import '../yaga_kitchen.dart' show GatherResult;
import 'lab_exit.dart';
import 'lab_game.dart';

/// The three steps of the Wizard's laboratory, in order.
enum LabStepId { table, telescope, done }

/// Steps of the laboratory quest on top of [LabGame], which stays the one
/// place that pays, penalises and ticks the recipe. The step is read from the
/// game, so it only moves forward, one at a time: table until the three
/// needed items are found, telescope until the starlight is caught, then done.
class LabSteps extends ChangeNotifier {
  LabSteps(this.game) {
    game.addListener(notifyListeners);
  }

  final LabGame game;

  LabStepId get step {
    switch (game.stage) {
      case LabStage.gathering:
        return LabStepId.table;
      case LabStage.telescope:
        return LabStepId.telescope;
      case LabStage.done:
        return LabStepId.done;
    }
  }

  /// An item of the table was tapped. Only the table step takes items.
  GatherResult tapItem(String itemId) => game.take(itemId);

  /// The starlight was caught. Accepted in the telescope step, once.
  bool starlightCaught() => step == LabStepId.telescope && game.fillVial();

  /// What the laboratory hands back when the player leaves now.
  LabExit get exitResult =>
      step == LabStepId.done ? LabExit.leftWithEssence : LabExit.left;

  /// The game's json plus the step name (the step is derived on restore).
  Map<String, dynamic> toJson() => {...game.toJson(), 'step': step.name};

  /// Restores what [toJson] wrote. Never throws; a wrong `step` is ignored.
  void restore(Object? raw) {
    game.restore(raw);
    notifyListeners();
  }

  @override
  void dispose() {
    game.removeListener(notifyListeners);
    super.dispose();
  }
}
