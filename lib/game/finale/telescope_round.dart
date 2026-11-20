import 'package:flutter/foundation.dart';

import '../../data/finale_config.dart' show TelescopeRules;
import '../yaga_kitchen.dart' show KitchenLedger;
import 'telescope_game.dart';

/// The timed round around [TelescopeGame]: a countdown, the fast bonus, the
/// time-up penalty, the Wizard's lines for wrong turns and the short arrow
/// hint. No UI. Time only moves through [advance], so tests are exact and a
/// paused game simply does not advance.
class TelescopeRound extends ChangeNotifier {
  TelescopeRound({
    required this.game,
    required this.ledger,
    required this.rules,
    this.wrongLines = const [],
    this.fastText = 'Quick eye!',
    this.lateText = 'The stars moved on. Again!',
  }) {
    game.addListener(_onGame);
  }

  final TelescopeGame game;
  final KitchenLedger ledger;
  final TelescopeRules rules;
  final List<String> wrongLines;
  final String fastText, lateText;

  bool _running = false;
  bool _paused = false;
  int _elapsedMs = 0; // of the current 45 s
  int _clockMs = 0; // play time, for the gap between lines
  int _timeUps = 0;
  int _arrowLeftMs = 0;
  int? _lastLineAt;
  int _lineIndex = 0;
  final List<double> _low = [0, 0];

  bool get running => _running;
  bool get paused => _paused;
  int get timeUps => _timeUps;
  int get elapsedMs => _elapsedMs;
  int get remainingMs => (rules.timeMs - _elapsedMs).clamp(0, rules.timeMs);

  /// Share of the time left, 1 at the start and 0 when it is up.
  double get fraction =>
      rules.timeMs <= 0 ? 0 : remainingMs / rules.timeMs;

  /// The ring that shows the arrow now, or null.
  int? get arrowRing {
    if (!_running || _arrowLeftMs <= 0 || game.solved) return null;
    return game.inner.abs() >= game.outer.abs() ? 0 : 1;
  }

  double _err(int ring) => (ring == 0 ? game.inner : game.outer).abs();

  void _resetLow() {
    _low[0] = _err(0);
    _low[1] = _err(1);
  }

  /// The view opened: a new full countdown.
  void start() {
    _running = true;
    _elapsedMs = 0;
    _arrowLeftMs = 0;
    _resetLow();
    notifyListeners();
  }

  /// The view closed early: nothing runs, nothing is paid.
  void stop() {
    if (!_running) return;
    _running = false;
    notifyListeners();
  }

  void pause() => _paused = true;
  void resume() => _paused = false;

  /// Moves time on by [dtMs] while running and not paused.
  void advance(int dtMs) {
    if (!_running || _paused || dtMs <= 0 || game.solved) return;
    _clockMs += dtMs;
    _elapsedMs += dtMs;
    if (_arrowLeftMs > 0) _arrowLeftMs = (_arrowLeftMs - dtMs).clamp(0, 1 << 30);
    if (_elapsedMs >= rules.timeMs) _timeUp();
    notifyListeners();
  }

  void _timeUp() {
    _timeUps++;
    ledger.record('lab_telescope_late_$_timeUps',
        text: lateText, points: -rules.latePenalty);
    final r = rules.restarts[(_timeUps - 1) % rules.restarts.length];
    game.setRing(0, r[0]);
    game.setRing(1, r[1]);
    _elapsedMs = 0;
    _resetLow();
    _arrowLeftMs = _timeUps >= rules.arrowFromTimeUp ? rules.arrowMs : 0;
  }

  void _onGame() {
    // The lowest error of each ring since the last line, whatever moved it.
    for (final ring in const [0, 1]) {
      final e = _err(ring);
      if (e < _low[ring]) _low[ring] = e;
    }
    if (!_running || !game.solved) return;
    _running = false;
    if (_elapsedMs < rules.fastMs) {
      ledger.record('lab_telescope_fast',
          text: fastText, points: rules.fastBonus);
    }
  }

  /// Turns ring [ring] by [deltaDeg] and returns the Wizard's line when the
  /// turn earned one: a ring's error (distance from its notch) grew by
  /// [TelescopeRules.wrongDeg] since its lowest point since the last line, and
  /// the gap since the last line is long enough. The lines go round in order,
  /// so the same line never comes twice in a row (with two or more lines).
  String? drag(int ring, double deltaDeg) {
    game.dragRing(ring, deltaDeg);
    if (!_running || game.solved || ring < 0 || ring > 1) return null;
    if (wrongLines.isEmpty) return null;
    final grew = _err(0) - _low[0] >= rules.wrongDeg ||
        _err(1) - _low[1] >= rules.wrongDeg;
    final gapOk =
        _lastLineAt == null || _clockMs - _lastLineAt! >= rules.wrongGapMs;
    if (!grew || !gapOk) return null;
    _lastLineAt = _clockMs;
    _resetLow();
    final line = wrongLines[_lineIndex % wrongLines.length];
    _lineIndex++;
    return line;
  }

  @override
  void dispose() {
    game.removeListener(_onGame);
    super.dispose();
  }
}
