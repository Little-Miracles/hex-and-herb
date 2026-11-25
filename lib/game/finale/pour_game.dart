import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// What the pour step is waiting for.
enum PourStage { pouring, pepper, done }

/// What just happened (the screen turns it into a line or an effect).
enum PourEvent { filled, spilled, short, pepperShake, pepperOk, sneeze }

/// Pouring the elixir into three glasses, then pepper into the Dragon's
/// (25 Nov), without any UI. The widget feeds it time ([tick]) and whether
/// the player holds ([held]); there is no clock inside.
///
/// Hold to pour, let go at the golden line: inside the band the glass is
/// full; below it the player pours on; above the band it spills over and
/// the glass is emptied to start again. The Dragon's glass (the last one)
/// jumps from his warm breath, so its line moves. Then the pepper: three
/// shakes; a fourth makes him sneeze and the count starts again.
class PourGame extends ChangeNotifier {
  PourGame({
    this.glasses = 3,
    this.fillPerSec = 0.32,
    this.line = 0.75,
    this.band = 0.07,
    this.jumpAmp = 0.08,
    this.jumpHz = 0.6,
    this.shakes = 3,
    this.pepperSettleSec = 1.0,
  });

  final int glasses;
  final double fillPerSec, line, band, jumpAmp, jumpHz;
  final int shakes;
  final double pepperSettleSec;

  /// The Dragon's glass: the last one.
  int get dragonGlass => glasses - 1;

  PourStage _stage = PourStage.pouring;
  int _glass = 0;
  late final List<double> _level = List<double>.filled(glasses, 0);
  double _time = 0;
  bool _wasHeld = false;
  int _shook = 0;
  double _settle = 0;
  int _spills = 0;
  int _sneezes = 0;
  int _lastFilled = -1;

  /// Called for every [PourEvent].
  void Function(PourEvent e)? onEvent;

  PourStage get stage => _stage;
  int get glass => _glass;
  double level(int i) => _level[i];
  int get shook => _shook;
  int get spills => _spills;
  int get sneezes => _sneezes;

  /// The glass filled last (for its points); -1 before the first.
  int get lastFilled => _lastFilled;
  bool get done => _stage == PourStage.done;

  /// Where the golden line of glass [i] is now (0 empty .. 1 full).
  double lineOf(int i) => i == dragonGlass
      ? line + jumpAmp * math.sin(_time * 2 * math.pi * jumpHz)
      : line;

  bool get pouringNow => _stage == PourStage.pouring && _wasHeld;

  /// Advances by [dt] seconds; [held] is true while the player holds.
  void tick(double dt, {required bool held}) {
    if (done) return;
    final step = dt.isNaN ? 0.0 : dt.clamp(0.0, 0.1).toDouble();
    _time += step;
    if (_stage == PourStage.pepper) {
      if (_shook == shakes) {
        _settle += step;
        if (_settle >= pepperSettleSec) {
          _stage = PourStage.done;
          _emit(PourEvent.pepperOk);
        }
      }
      notifyListeners();
      return;
    }
    final letGo = _wasHeld && !held;
    _wasHeld = held;
    final i = _glass;
    if (held) {
      _level[i] = math.min(1.0, _level[i] + fillPerSec * step);
      if (_level[i] > lineOf(i) + band) {
        _spills++;
        _level[i] = 0;
        _wasHeld = false;
        _emit(PourEvent.spilled);
      }
    } else if (letGo) {
      final d = _level[i] - lineOf(i);
      if (d.abs() <= band) {
        _lastFilled = i;
        if (_glass + 1 < glasses) {
          _glass++;
        } else {
          _stage = PourStage.pepper;
        }
        _emit(PourEvent.filled);
      } else if (d < -band) {
        _emit(PourEvent.short);
      }
    }
    notifyListeners();
  }

  /// A tap on the pepper pot.
  void shake() {
    if (_stage != PourStage.pepper) return;
    _shook++;
    _settle = 0;
    if (_shook > shakes) {
      _sneezes++;
      _shook = 0;
      _emit(PourEvent.sneeze);
    } else {
      _emit(PourEvent.pepperShake);
    }
    notifyListeners();
  }

  void _emit(PourEvent e) => onEvent?.call(e);
}
