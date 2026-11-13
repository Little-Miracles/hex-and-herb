import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How far the story of the first guest has gone. The order is the story
/// order; the phase never goes back.
enum FinalePhase { none, labDone, brewStarted, warm, mixed, given, finale }

/// The finale's own saved progress: the phase, the laboratory state and the
/// small brew flags. Saved locally (best effort) so a reload continues at the
/// same step.
class FinaleProgress extends ChangeNotifier {
  FinaleProgress({bool persist = true}) : _persist = persist;

  /// For tests: keeps everything in memory.
  FinaleProgress.forTesting() : _persist = false;

  static final FinaleProgress instance = FinaleProgress();
  static const String prefsKey = 'finale_progress';

  final bool _persist;
  FinalePhase _phase = FinalePhase.none;
  Map<String, dynamic>? _lab;
  int stirs = 0;
  bool baseAdded = false;
  bool oilGiven = false;
  bool _loaded = false;

  FinalePhase get phase => _phase;
  bool get loaded => _loaded;

  /// True once the Magician's part was collected.
  bool get labDone => _phase.index >= FinalePhase.labDone.index;

  /// The saved laboratory state (what `LabGame.toJson` wrote), or null.
  Map<String, dynamic>? get lab => _lab == null ? null : Map.of(_lab!);

  /// Moves forward only; an earlier or equal phase changes nothing.
  void advance(FinalePhase p) {
    if (p.index <= _phase.index) return;
    _phase = p;
    _changed();
  }

  void saveLab(Map<String, dynamic> json) {
    _lab = Map<String, dynamic>.of(json);
    _changed();
  }

  /// Brew sub-state (stirs and flags) for resuming after a reload.
  void saveBrew({int? stirs, bool? baseAdded, bool? oilGiven}) {
    if (stirs != null) this.stirs = stirs;
    if (baseAdded != null) this.baseAdded = baseAdded;
    if (oilGiven != null) this.oilGiven = oilGiven;
    _changed();
  }

  /// Forgets everything (Play again) and removes the saved copy.
  Future<void> reset() async {
    _phase = FinalePhase.none;
    _lab = null;
    stirs = 0;
    baseAdded = false;
    oilGiven = false;
    if (_persist) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(prefsKey);
      } catch (_) {/* best effort */}
    }
    notifyListeners();
  }

  void _changed() {
    notifyListeners();
    _save();
  }

  Future<void> load() async {
    if (_loaded) return;
    if (_persist) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(prefsKey);
        if (raw != null) {
          final saved = jsonDecode(raw) as Map<String, dynamic>;
          final name = saved['phase'];
          final found =
              FinalePhase.values.where((p) => p.name == name).firstOrNull;
          if (found != null && found.index > _phase.index) _phase = found;
          final lab = saved['lab'];
          if (lab is Map) _lab = Map<String, dynamic>.from(lab);
          final s = saved['stirs'];
          if (s is int) stirs = s < 0 ? 0 : s;
          baseAdded = saved['base_added'] == true;
          oilGiven = saved['oil_given'] == true;
        }
      } catch (e) {
        debugPrint('[FinaleProgress] could not restore: $e');
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    if (!_persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        prefsKey,
        jsonEncode({
          'phase': _phase.name,
          'lab': _lab,
          'stirs': stirs,
          'base_added': baseAdded,
          'oil_given': oilGiven,
        }),
      );
    } catch (_) {/* best effort */}
  }
}
