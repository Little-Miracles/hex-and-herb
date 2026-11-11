import 'package:flutter/material.dart';

import '../game/journal_state.dart';
import '../theme.dart';
import 'top_bar.dart';

/// Shows a big golden "+10" (etc.) whenever the journal awards points. It
/// floats up from the centre-top of the screen and fades. It lives in the root
/// overlay, so it sits above the scene and the book, and never takes taps.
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
    JournalState.instance.lastAward.addListener(_onAward);
  }

  @override
  void dispose() {
    JournalState.instance.lastAward.removeListener(_onAward);
    super.dispose();
  }

  void _onAward() {
    final award = JournalState.instance.lastAward.value;
    if (award == null || !mounted || !_shown.add(award.serial)) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => PointsRise(
        points: award.points,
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
/// and fades.
class PointsRise extends StatefulWidget {
  const PointsRise({super.key, required this.points, required this.onDone});

  final int points;
  final VoidCallback onDone;

  @override
  State<PointsRise> createState() => _PointsRiseState();
}

class _PointsRiseState extends State<PointsRise>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + TopBar.barHeight + 12;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          final opacity =
              t < 0.6 ? 1.0 : (1 - (t - 0.6) / 0.4).clamp(0.0, 1.0);
          // Pops in slightly, then rises about 80 px.
          final pop = t < 0.12 ? 0.6 + 0.4 * (t / 0.12) : 1.0;
          return Align(
            alignment: Alignment.topCenter,
            child: Transform.translate(
              offset: Offset(0, top + 90 * (1 - Curves.easeOut.transform(t))),
              child: Opacity(
                opacity: opacity,
                child: Transform.scale(
                  scale: pop,
                  child: Material(
                    type: MaterialType.transparency,
                    child: Text(
                      widget.points > 0
                          ? '+${widget.points}'
                          : widget.points < 0
                              ? '-${-widget.points}'
                              : '+',
                      style: HexColors.inkText(
                        fontSize: 56,
                        fontWeight: FontWeight.w900,
                        color: HexColors.goldenGlow,
                      ).copyWith(
                        decoration: TextDecoration.none,
                        shadows: const [
                          Shadow(color: Colors.black, blurRadius: 10),
                          Shadow(color: Colors.black, blurRadius: 3),
                          Shadow(color: Colors.black, offset: Offset(2, 2)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
