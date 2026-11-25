import 'package:flutter/foundation.dart';

import '../../data/finale_config.dart';
import '../yaga_kitchen.dart' show KitchenLedger;

/// One beat of the Dragon's rhythm: a short tap (a spark) or a long press
/// (a flame).
enum Beat { dot, dash }

/// What the Dragon is doing in the warm step.
enum RhythmPhase { demo, input, done }

/// The answer to one press.
enum PressResult { ok, wrong, roundDone, allDone, ignored }

/// The Dragon's warmth as a "repeat after me" rhythm, without any UI (25 Nov:
/// holding a needle still could not be done; tapping a rhythm is a game).
///
/// The Dragon shows a pattern of dots and dashes ([RhythmPhase.demo]); the
/// player repeats it on the Dragon ([RhythmPhase.input]): a press shorter
/// than [RhythmCfg.longMs] is a dot, a longer one a dash. A wrong beat
/// starts the round again with a new demo ([onMistake]); every finished round
/// warms the water ([warmth]). After the last round the water is warm. The
/// patterns and times come from data. A mistake never changes the score.
class WarmthGame extends ChangeNotifier {
  WarmthGame(this.cfg, this.ledger);

  /// Journal id of the one event this step writes.
  static const String eventId = 'finale_warm';

  final BrewConfig cfg;
  final KitchenLedger ledger;

  int _round = 0;
  int _pos = 0;
  RhythmPhase _phase = RhythmPhase.demo;
  int _mistakes = 0;

  /// Called on a wrong beat (the round starts again with a demo).
  VoidCallback? onMistake;

  RhythmCfg get rhythm => cfg.rhythm;

  /// The pattern of round [i] as beats ('.' dot, '-' dash; anything else is
  /// skipped).
  List<Beat> pattern(int i) => [
        for (final c in rhythm.patterns[i].split(''))
          if (c == '.') Beat.dot else if (c == '-') Beat.dash
      ];

  int get rounds => rhythm.patterns.length;
  int get round => _round;

  /// The beats of the current round.
  List<Beat> get current =>
      _phase == RhythmPhase.done ? const [] : pattern(_round);

  /// How many beats of the current round the player has got right.
  int get pos => _pos;

  RhythmPhase get phase => _phase;
  bool get done => _phase == RhythmPhase.done;
  int get mistakes => _mistakes;

  /// 0 (cold) to 1 (warm): the finished share of the rounds.
  double get warmth => rounds == 0 ? 1 : _round / rounds;

  /// The demo of the round is over: the player's turn.
  void demoDone() {
    if (_phase != RhythmPhase.demo) return;
    _phase = RhythmPhase.input;
    _pos = 0;
    notifyListeners();
  }

  /// The player let go of the Dragon after [ms] milliseconds.
  PressResult press(int ms) {
    if (_phase != RhythmPhase.input) return PressResult.ignored;
    final beat = ms >= rhythm.longMs ? Beat.dash : Beat.dot;
    final want = current[_pos];
    if (beat != want) {
      _mistakes++;
      _pos = 0;
      _phase = RhythmPhase.demo;
      notifyListeners();
      onMistake?.call();
      return PressResult.wrong;
    }
    _pos++;
    if (_pos < current.length) {
      notifyListeners();
      return PressResult.ok;
    }
    _round++;
    _pos = 0;
    if (_round >= rounds) {
      _phase = RhythmPhase.done;
      ledger.record(eventId,
          text: cfg.text('warm_text'), points: cfg.pointsWarm);
      notifyListeners();
      return PressResult.allDone;
    }
    _phase = RhythmPhase.demo;
    notifyListeners();
    return PressResult.roundDone;
  }

  /// A step that was already finished before a reload.
  void markDone() {
    if (done) return;
    _round = rounds;
    _phase = RhythmPhase.done;
    notifyListeners();
  }
}
