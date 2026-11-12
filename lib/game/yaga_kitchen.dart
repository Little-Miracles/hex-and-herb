import 'package:flutter/foundation.dart';

import '../data/yaga_kitchen_config.dart';

/// Where the kitchen writes what happens. `JournalState` is the real one.
abstract class KitchenLedger {
  /// Writes one event once: [points] > 0 earns, < 0 takes away (the score
  /// never goes below 0). A second call with the same [id] does nothing.
  bool record(String id, {required String text, required int points});
}

enum KitchenStage { gathering, chopping, vessels, done }

enum GatherResult { right, wrong, wrongAgain, ignored }

enum VesselResult { base, borscht, borschtAgain, ignored }

/// Rules of Baba Yaga's kitchen without any UI: what is gathered, what a
/// wrong choice costs, chopping and the vessels. Every wrong item is paid
/// once; the gathered set only grows.
class KitchenGame extends ChangeNotifier {
  KitchenGame(this.cfg, this.ledger);

  final YagaKitchenConfig cfg;
  final KitchenLedger ledger;

  final Set<String> _gathered = <String>{};
  final Set<String> _penalised = <String>{};
  int _strokes = 0;
  bool _baseMade = false;

  Set<String> get gathered => Set<String>.unmodifiable(_gathered);
  Set<String> get penalised => Set<String>.unmodifiable(_penalised);
  int get strokes => _strokes;
  bool get baseMade => _baseMade;

  bool has(String item) => _gathered.contains(item);

  bool get allGathered => cfg.required.every(_gathered.contains);

  KitchenStage get stage {
    if (_baseMade) return KitchenStage.done;
    if (!allGathered) return KitchenStage.gathering;
    return _strokes >= cfg.strokes
        ? KitchenStage.vessels
        : KitchenStage.chopping;
  }

  /// Hanging bundle with hit id [id] (`h1` ...) was tapped.
  GatherResult tapBundle(String id) {
    final h = cfg.herb(id);
    if (h == null) return GatherResult.ignored;
    return _pick('bundle:${h.id}', h.item, h.name, h.correct);
  }

  /// Jar with hit id [id] (`jar_ginger` ...) was tapped.
  GatherResult tapJar(String id) {
    final j = cfg.jar(id);
    if (j == null) return GatherResult.ignored;
    return _pick('jar:${j.item}', j.item, j.name, j.correct);
  }

  /// The aloe leaf on the table was tapped.
  GatherResult tapAloe() =>
      _pick('aloe', cfg.aloe.item, cfg.aloe.name, true);

  GatherResult _pick(String key, String item, String name, bool correct) {
    if (stage != KitchenStage.gathering) return GatherResult.ignored;
    if (correct) {
      if (!_gathered.add(item)) return GatherResult.ignored;
      ledger.record('yaga_got_$item', text: name, points: cfg.pointsRight);
      notifyListeners();
      return GatherResult.right;
    }
    if (!_penalised.add(key)) return GatherResult.wrongAgain;
    ledger.record('yaga_wrong_${key.replaceAll(':', '_')}',
        text: name, points: -cfg.pointsWrong);
    notifyListeners();
    return GatherResult.wrong;
  }

  /// One stroke of the knife. Returns the strokes made so far.
  int chop() {
    if (stage != KitchenStage.chopping) return _strokes;
    _strokes++;
    notifyListeners();
    return _strokes;
  }

  /// The chopped herbs go into vessel [id].
  VesselResult chooseVessel(String id) {
    final v = cfg.vessel(id);
    if (v == null || stage != KitchenStage.vessels) return VesselResult.ignored;
    if (v.correct) {
      _baseMade = true;
      ledger.record('yaga_base', text: v.name, points: cfg.pointsBase);
      notifyListeners();
      return VesselResult.base;
    }
    if (!_penalised.add('vessel:${v.id}')) return VesselResult.borschtAgain;
    ledger.record('yaga_borscht_${v.id}',
        text: cfg.borschtName, points: -cfg.pointsWrong);
    notifyListeners();
    return VesselResult.borscht;
  }

  Map<String, dynamic> toJson() => {
        'gathered': _gathered.toList()..sort(),
        'penalised': _penalised.toList()..sort(),
        'strokes': _strokes,
        'base': _baseMade,
      };

  /// Restores what [toJson] wrote. Unknown ids are dropped. Never throws.
  void restore(Object? raw) {
    if (raw is! Map) return;
    try {
      for (final g in (raw['gathered'] as List)) {
        if (cfg.required.contains(g.toString())) _gathered.add(g.toString());
      }
      for (final p in (raw['penalised'] as List)) {
        _penalised.add(p.toString());
      }
      final s = raw['strokes'];
      if (s is int && allGathered) _strokes = s.clamp(0, cfg.strokes);
      _baseMade = raw['base'] == true && allGathered;
      if (_baseMade) _strokes = cfg.strokes;
    } catch (e) {
      debugPrint('[KitchenGame] could not restore: $e');
    }
  }
}
