import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show timeDilation;

import 'audio_service.dart';

/// Remaining time of a countdown that can be paused. Pure logic: the clock is
/// passed in, so it is testable. While paused the remaining time never
/// changes.
class PauseCountdown {
  PauseCountdown(this.totalMs, this._now, {bool paused = false})
      : _since = _now(),
        _paused = paused;

  final int totalMs;
  final int Function() _now;
  int _since;
  int _usedMs = 0;
  bool _paused;

  bool get paused => _paused;

  int get remainingMs {
    final used = _usedMs + (_paused ? 0 : _now() - _since);
    final left = totalMs - used;
    return left < 0 ? 0 : left;
  }

  void pause() {
    if (_paused) return;
    _usedMs += _now() - _since;
    _paused = true;
  }

  void resume() {
    if (!_paused) return;
    _since = _now();
    _paused = false;
  }
}

/// A drop-in [Timer] that stops with the game: while [PauseController] is
/// paused it does not fire, and on resume it keeps the time it had left.
/// Also used as a repeating timer ([PausableTimer.periodic]).
class PausableTimer implements Timer {
  PausableTimer(Duration duration, void Function() callback)
      : this._(duration, (_) => callback(), false);

  PausableTimer.periodic(Duration period, void Function(Timer) callback)
      : this._(period, callback, true);

  PausableTimer._(this._period, this._callback, this._repeat) {
    _all.add(this);
    _arm(_period, paused: PauseController.instance.paused);
  }

  static final Set<PausableTimer> _all = <PausableTimer>{};
  static final Stopwatch _clock = Stopwatch()..start();
  static int _nowMs() => _clock.elapsedMilliseconds;

  final Duration _period;
  final void Function(Timer) _callback;
  final bool _repeat;

  Timer? _timer;
  PauseCountdown? _left;
  bool _active = true;
  int _ticks = 0;

  void _arm(Duration d, {required bool paused}) {
    _left = PauseCountdown(d.inMilliseconds, _nowMs, paused: paused);
    if (!paused) _timer = Timer(d, _fire);
  }

  void _fire() {
    if (!_active) return;
    _ticks++;
    if (_repeat) {
      _arm(_period, paused: false);
    } else {
      _active = false;
      _all.remove(this);
    }
    _callback(this);
  }

  void _pause() {
    if (!_active) return;
    _timer?.cancel();
    _timer = null;
    _left?.pause();
  }

  void _resume() {
    if (!_active) return;
    final left = _left;
    if (left == null || !left.paused) return;
    left.resume();
    _timer = Timer(Duration(milliseconds: left.remainingMs), _fire);
  }

  /// Time left until the next fire (for tests).
  @visibleForTesting
  int get remainingMs => _left?.remainingMs ?? 0;

  @override
  void cancel() {
    _active = false;
    _timer?.cancel();
    _timer = null;
    _all.remove(this);
  }

  @override
  bool get isActive => _active;

  @override
  int get tick => _ticks;
}

/// The game's pause switch (singleton). [pause] freezes the animations (the
/// tickers are muted by the host, and the scheduler clock is stopped so they
/// do not jump ahead on resume), the sounds and every [PausableTimer].
class PauseController extends ChangeNotifier {
  PauseController();
  static final PauseController instance = PauseController();

  /// The scheduler clock runs this much slower while paused. A muted ticker
  /// keeps its own time and would jump on resume; a stopped clock does not.
  static const double frozenDilation = 1e9;

  bool _paused = false;
  double _savedDilation = 1.0;

  bool get paused => _paused;

  bool _exitAsked = false;

  /// True while the exit door's question is on screen (the game is paused
  /// under it; the host shows the question instead of the resume button).
  bool get exitAsked => _exitAsked;

  /// The exit door: pause the game and ask about the progress.
  void askExit() {
    _exitAsked = true;
    if (_paused) {
      notifyListeners();
    } else {
      pause();
    }
  }

  void pause() {
    if (_paused) return;
    _paused = true;
    _savedDilation = timeDilation;
    timeDilation = frozenDilation;
    for (final t in List<PausableTimer>.of(PausableTimer._all)) {
      t._pause();
    }
    AudioService.instance.pauseAll();
    notifyListeners();
  }

  void resume() {
    final wasAsked = _exitAsked;
    _exitAsked = false;
    if (!_paused) {
      if (wasAsked) notifyListeners();
      return;
    }
    _paused = false;
    timeDilation = _savedDilation;
    for (final t in List<PausableTimer>.of(PausableTimer._all)) {
      t._resume();
    }
    AudioService.instance.resumeAll();
    notifyListeners();
  }
}
