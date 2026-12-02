import 'dart:async';

import 'package:flutter/material.dart';

import '../data/replay_mode.dart';
import '../game/pause_controller.dart';
import '../game/journal_state.dart';
import '../theme.dart';

/// The total score in the top bar: a small glowing number with a tiny star.
/// One source of truth: [JournalState.score]. The widget keeps no score of its
/// own; it only decides when the shown number catches up.
///
/// When points were earned or taken, the "+N / -N" of `PointsRise` flies to
/// this counter and calls [ScoreCounter.arrived]; then the number ticks to
/// the new total with a short pulse (green-gold for plus, red for minus).
/// Any other change of the score (a restore, a reset) is shown at once. If the
/// flying number never arrives, the number catches up after
/// [ScoreCounter.maxWait] anyway.
class ScoreCounter extends StatefulWidget {
  const ScoreCounter({super.key, this.journal});

  /// Default: [JournalState.instance]. Tests pass their own.
  final JournalState? journal;

  static const Key textKey = Key('score_counter_text');
  static const Key counterKey = Key('score_counter');
  static const Key demoKey = Key('score_counter_demo');

  /// Longest wait for the flying number before the counter catches up.
  static const Duration maxWait = Duration(seconds: 3);

  /// Counters on screen now (the newest is the one the number flies to).
  static final List<_ScoreCounterState> _live = [];

  /// Where the number should land (global coordinates), or null when no
  /// counter is on screen.
  static Offset? target() {
    for (final s in _live.reversed) {
      final box = s.context.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) {
        return box.localToGlobal(box.size.center(Offset.zero));
      }
    }
    return null;
  }

  /// The flying number landed: every counter shows the new total now.
  static void arrived() {
    for (final s in List.of(_live)) {
      s._catchUp();
    }
  }

  /// True when a flying number will announce itself with [arrived].
  static bool get _flightExpected => _flights > 0;
  static int _flights = 0;

  /// `PointsFloat` calls these while it is mounted.
  static void flightsAvailable(bool on) => _flights += on ? 1 : -1;

  @override
  State<ScoreCounter> createState() => _ScoreCounterState();
}

class _ScoreCounterState extends State<ScoreCounter>
    with SingleTickerProviderStateMixin {
  late JournalState _journal;
  late final AnimationController _tick = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  int _from = 0;
  int _shown = 0;
  int _direction = 0; // +1 earned, -1 taken, 0 nothing to pulse
  int _seenSerial = 0;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _journal = widget.journal ?? JournalState.instance;
    _shown = _from = _journal.score;
    _seenSerial = _journal.lastAward.value?.serial ?? 0;
    _journal.addListener(_onJournal);
    ScoreCounter._live.add(this);
  }

  @override
  void didUpdateWidget(ScoreCounter old) {
    super.didUpdateWidget(old);
    final next = widget.journal ?? JournalState.instance;
    if (next != _journal) {
      _journal.removeListener(_onJournal);
      _journal = next;
      _journal.addListener(_onJournal);
      _shown = _from = _journal.score;
      _seenSerial = _journal.lastAward.value?.serial ?? 0;
    }
  }

  @override
  void dispose() {
    ScoreCounter._live.remove(this);
    _journal.removeListener(_onJournal);
    _wait?.cancel();
    _tick.dispose();
    super.dispose();
  }

  void _onJournal() {
    if (!mounted) return;
    // The award is set right after the score changes, so look one microtask
    // later.
    scheduleMicrotask(() {
      if (!mounted) return;
      final award = _journal.lastAward.value;
      final fresh = award != null && award.serial != _seenSerial;
      if (fresh) _seenSerial = award.serial;
      final flies = fresh &&
          award.points != 0 &&
          identical(_journal, JournalState.instance) &&
          ScoreCounter._flightExpected;
      if (flies) {
        _wait?.cancel();
        _wait = PausableTimer(ScoreCounter.maxWait, _catchUp);
      } else if (_wait == null) {
        _catchUp();
      }
    });
  }

  void _catchUp() {
    if (!mounted) return;
    _wait?.cancel();
    _wait = null;
    final target = _journal.score;
    if (target == _shown && !_tick.isAnimating) return;
    _from = _shown;
    _direction = target > _from ? 1 : (target < _from ? -1 : 0);
    _shown = target;
    _tick.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Score $_shown',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: Listenable.merge([_tick, ReplayMode.on]),
        builder: (context, _) {
          // A replay of the demo (2 Dec): the stars still count but buy
          // nothing; the star stays gold, the number is grey, "demo" above.
          final demo = ReplayMode.on.value;
          final t = Curves.easeOut.transform(_tick.value);
          final number = _tick.isAnimating
              ? (_from + (_shown - _from) * t).round()
              : _shown;
          // Pulse: swells up a little and glows in the colour of the change.
          final pulse = _tick.isAnimating ? (1 - (2 * t - 1).abs()) : 0.0;
          final glow = _direction < 0
              ? const Color(0xFFFF5A5A)
              : (_direction > 0
                  ? const Color(0xFFB8E86B)
                  : HexColors.goldenGlow);
          final color = Color.lerp(HexColors.goldenGlow, glow, pulse)!;
          return Transform.scale(
            scale: 1 + 0.25 * pulse,
            child: Container(
              key: ScoreCounter.counterKey,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 32),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.star_rounded,
                      size: 16,
                      color: color,
                      shadows: [Shadow(color: color, blurRadius: 8)]),
                  const SizedBox(width: 3),
                  Stack(clipBehavior: Clip.none, children: [
                    Text(
                      '$number',
                      key: ScoreCounter.textKey,
                      // A plain font: the counter must never wait for a
                      // download.
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: demo ? HexColors.silverMid : color,
                        decoration: TextDecoration.none,
                        shadows: [
                          if (!demo)
                            Shadow(
                                color: color.withOpacity(0.8), blurRadius: 10),
                          const Shadow(color: Colors.black87, blurRadius: 3),
                        ],
                      ),
                    ),
                    if (demo)
                      const Positioned(
                        top: -9,
                        left: 0,
                        right: 0,
                        child: Text(
                          'demo',
                          key: ScoreCounter.demoKey,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.visible,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: HexColors.silverMid,
                            decoration: TextDecoration.none,
                            shadows: [
                              Shadow(color: Colors.black87, blurRadius: 3),
                            ],
                          ),
                        ),
                      ),
                  ]),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
