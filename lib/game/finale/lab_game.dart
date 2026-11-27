import 'package:flutter/foundation.dart';

import '../../data/finale_config.dart';
import '../recipe_store.dart';
import '../yaga_kitchen.dart' show GatherResult, KitchenLedger;

/// Where the laboratory is: gathering the three items, then the telescope.
enum LabStage { gathering, telescope, done }

/// Rules of the laboratory gathering, without any UI. Same rules and the same
/// ledger as Baba Yaga's kitchen: a right item pays once, a wrong item is
/// paid once, the found set only grows.
class LabGame extends ChangeNotifier {
  LabGame(this.cfg, this.ledger, this.recipes);

  /// The recipe whose ingredients the laboratory ticks.
  static const String recipeId = 'vodyanoy_elixir';

  final LabConfig cfg;
  final KitchenLedger ledger;
  final RecipeStore recipes;

  final Set<String> _found = <String>{};
  final Set<String> _penalised = <String>{};
  int _wrongTakes = 0;
  bool _vialFilled = false;
  bool _sooty = false;

  Set<String> get found => Set<String>.unmodifiable(_found);
  Set<String> get penalised => Set<String>.unmodifiable(_penalised);
  bool get vialFilled => _vialFilled;

  /// The twin jar exploded: the Wizard stays sooty for the rest of the run.
  bool get sooty => _sooty;

  bool get allFound =>
      cfg.required.isNotEmpty && cfg.required.every(_found.contains);

  LabStage get stage {
    if (_vialFilled) return LabStage.done;
    return allFound ? LabStage.telescope : LabStage.gathering;
  }

  /// The player took item [itemId] (the second tap on it).
  GatherResult take(String itemId) {
    final item = cfg.item(itemId);
    if (item == null || stage != LabStage.gathering) {
      return GatherResult.ignored;
    }
    if (item.correct) {
      if (!_found.add(item.id)) return GatherResult.ignored;
      ledger.record('lab_got_${item.id}',
          text: '${cfg.foundPrefix}${item.name}', points: cfg.pointsRight);
      recipes.setTicked(recipeId, item.id, true);
      // A right find wipes the soot off: he praises clean (24 Nov).
      _sooty = false;
      notifyListeners();
      return GatherResult.right;
    }
    // Every wrong take costs what a right one pays (27 Nov: one action,
    // one number), not only the first time.
    final first = _penalised.add(item.id);
    ledger.record('lab_wrong_${item.id}_${++_wrongTakes}',
        text: '${cfg.wrongPrefix}${item.name}',
        points: -(item.penalty ?? cfg.pointsWrong));
    if (item.trap) _sooty = true;
    notifyListeners();
    return first ? GatherResult.wrong : GatherResult.wrongAgain;
  }

  /// The telescope was solved: the vial is full. Only the first call counts.
  bool fillVial() {
    if (_vialFilled || stage == LabStage.gathering) return false;
    _vialFilled = true;
    notifyListeners();
    return true;
  }

  Map<String, dynamic> toJson() => {
        'found': _found.toList()..sort(),
        'penalised': _penalised.toList()..sort(),
        'vial': _vialFilled,
        'sooty': _sooty,
      };

  /// Restores what [toJson] wrote. Unknown ids are dropped. Never throws.
  void restore(Object? raw) {
    if (raw is! Map) return;
    try {
      for (final g in (raw['found'] as List)) {
        final id = g.toString();
        if (cfg.required.contains(id)) {
          _found.add(id);
          recipes.setTicked(recipeId, id, true);
        }
      }
      for (final p in (raw['penalised'] as List)) {
        final id = p.toString();
        final item = cfg.item(id);
        if (item != null && !item.correct) _penalised.add(id);
      }
      _vialFilled = raw['vial'] == true && allFound;
      _sooty = raw['sooty'] == true;
    } catch (e) {
      debugPrint('[LabGame] could not restore: $e');
    }
  }
}
