import 'package:flutter/material.dart';

import '../game/journal_state.dart';
import '../theme.dart';
import 'score_counter.dart';
import 'play/translated.dart';
import 'top_bar.dart';

/// The one-line text of an award: the sign (`+`, or the minus sign U+2212),
/// the absolute number, " · " and the reason, for example
/// `+5 · Herb found: Thyme` or `−1 · Not this one: Dill`. A new task reads
/// `New task: <text>`. Pure, so tests can check it.
String signedText(PointsAward award, {String newTaskPrefix = 'New task:'}) {
  if (award.kind == AwardKind.newTask) {
    return '$newTaskPrefix ${award.text}'.trim();
  }
  final n = award.shown;
  final number = n < 0 ? '\u2212${-n}' : '+$n';
  return award.text.isEmpty ? number : '$number \u00B7 ${award.text}';
}

/// Shows a big golden "+10" (etc.) whenever the journal awards points. It
/// floats up from the centre-top of the screen, then flies to the score
/// counter in the top bar. It lives in the root overlay, so it sits above the
/// scene and the book, and never takes taps.
/// Kept inside the book button only as the listener (one per screen).
class PointsFloat extends StatefulWidget {
  const PointsFloat({super.key});

  @override
  State<PointsFloat> createState() => _PointsFloatState();
}

class _PointsFloatState extends State<PointsFloat> {
  /// Awards already on screen, so two listeners never show the same one twice.
  static final Set<int> _shown = {};

  @override
  void initState() {
    super.initState();
    ScoreCounter.flightsAvailable(true);
    JournalState.instance.lastAward.addListener(_onAward);
  }

  @override
  void dispose() {
    JournalState.instance.lastAward.removeListener(_onAward);
    ScoreCounter.flightsAvailable(false);
    super.dispose();
  }

  void _onAward() {
    final award = JournalState.instance.lastAward.value;
    if (award == null || !mounted || !_shown.add(award.serial)) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => PointsRise(
        points: award.shown,
        reason: award.kind == AwardKind.newTask
            ? signedText(award,
                newTaskPrefix: JournalState.instance.newTaskPrefix)
            : award.text,
        semantics: signedText(award,
            newTaskPrefix: JournalState.instance.newTaskPrefix),
        onDone: () {
          entry.remove();
          entry.dispose();
        },
      ),
    );
    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// The floating number itself: starts centre-top just below the top bar, rises
/// and pops, then flies to the score counter and shrinks into it.
class PointsRise extends StatefulWidget {
  const PointsRise({
    super.key,
    required this.points,
    required this.onDone,
    this.reason = '',
    this.semantics,
  });

  final int points;

  /// Why the points came or went; shown under the number.
  final String reason;
  final String? semantics;
  final VoidCallback onDone;

  static const Key reasonKey = Key('points_reason');

  /// How long the float stays on screen.
  static const Duration duration = Duration(seconds: 2);

  /// Share of the time the number rises before it starts to fly.
  static const double riseEnd = 0.5;

  /// Share of the time at which the number lands in the counter.
  static const double landAt = 0.85;

  @override
  State<PointsRise> createState() => _PointsRiseState();
}

const List<Shadow> _shadows = [
  Shadow(color: Colors.black, blurRadius: 10),
  Shadow(color: Colors.black, blurRadius: 3),
  Shadow(color: Colors.black, offset: Offset(2, 2)),
];

class _PointsRiseState extends State<PointsRise>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: PointsRise.duration,
  )
    ..addListener(_watch)
    ..forward().whenComplete(_finish);
  bool _landed = false;
  bool _finished = false;
  Offset? _goal;

  void _watch() {
    if (!_landed && _c.value >= PointsRise.landAt) {
      _landed = true;
      ScoreCounter.arrived();
    }
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    if (!_landed) ScoreCounter.arrived();
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final top = mq.padding.top + TopBar.barHeight + 12;
    final start = Offset(mq.size.width / 2, top + 35);
    // Aim at the counter once the flight begins (the bar does not move).
    _goal = ScoreCounter.target() ?? _goal;
    final goal = _goal ?? Offset(mq.size.width - 70, mq.padding.top + 27);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          final rise = (t / PointsRise.riseEnd).clamp(0.0, 1.0);
          final fly = ((t - PointsRise.riseEnd) /
                  (PointsRise.landAt - PointsRise.riseEnd))
              .clamp(0.0, 1.0);
          final flyE = Curves.easeInCubic.transform(fly);
          // Pops in slightly, then rises about 80 px.
          final pop = rise < 0.24 ? 0.6 + 0.4 * (rise / 0.24) : 1.0;
          final riseOffset = 90 * (1 - Curves.easeOut.transform(rise));
          final at = Offset.lerp(start + Offset(0, riseOffset), goal, flyE)!;
          final scale = pop * (1 - 0.65 * flyE);
          final opacity = t >= PointsRise.landAt
              ? (1 - (t - PointsRise.landAt) / (1 - PointsRise.landAt))
                  .clamp(0.0, 1.0)
              : 1.0;
          return Stack(children: [
            Positioned(
              left: at.dx,
              top: at.dy,
              child: FractionalTranslation(
                translation: const Offset(-0.5, -0.5),
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    child: Semantics(
                      label: widget.semantics,
                      excludeSemantics: widget.semantics != null,
                      child: Material(
                        type: MaterialType.transparency,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.points > 0
                                  ? '+${widget.points}'
                                  : widget.points < 0
                                      ? '-${-widget.points}'
                                      : '+',
                              style: HexColors.inkText(
                                fontSize: 56,
                                fontWeight: FontWeight.w900,
                                color: widget.points < 0
                                    ? const Color(0xFFFF6B6B)
                                    : HexColors.goldenGlow,
                              ).copyWith(
                                decoration: TextDecoration.none,
                                shadows: _shadows,
                              ),
                            ),
                            if (widget.reason.isNotEmpty)
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                    maxWidth: mq.size.width * 0.8),
                                child: MaybeTranslated(
                                  source: widget.reason,
                                  builder: (shown) => Text(
                                    shown,
                                    key: PointsRise.reasonKey,
                                    textAlign: TextAlign.center,
                                    style: HexColors.inkText(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: HexColors.silver,
                                    ).copyWith(
                                      decoration: TextDecoration.none,
                                      shadows: _shadows,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
