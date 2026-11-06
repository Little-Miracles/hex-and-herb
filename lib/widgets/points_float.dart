import 'package:flutter/material.dart';

import '../game/journal_state.dart';
import '../theme.dart';

/// Shows a small "+10" (etc.) that floats up and fades whenever the journal
/// awards points. Meant to sit on top of the book button; it never takes taps.
class PointsFloat extends StatefulWidget {
  const PointsFloat({super.key});

  @override
  State<PointsFloat> createState() => _PointsFloatState();
}

class _PointsFloatState extends State<PointsFloat> {
  final List<PointsAward> _active = [];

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
    if (award == null || !mounted) return;
    setState(() => _active.add(award));
  }

  void _remove(PointsAward award) {
    if (mounted) setState(() => _active.remove(award));
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final a in _active)
            _Rise(key: ValueKey(a.serial), award: a, onDone: () => _remove(a)),
        ],
      ),
    );
  }
}

class _Rise extends StatefulWidget {
  const _Rise({super.key, required this.award, required this.onDone});

  final PointsAward award;
  final VoidCallback onDone;

  @override
  State<_Rise> createState() => _RiseState();
}

class _RiseState extends State<_Rise> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = _c.value;
        // Starts a little below the book button and floats up toward it,
        // fading out in the last third.
        final opacity = t < 0.65 ? 1.0 : (1 - (t - 0.65) / 0.35).clamp(0.0, 1.0);
        return Positioned(
          right: 4,
          top: 78 - 38 * Curves.easeOut.transform(t),
          child: Opacity(
            opacity: opacity,
            child: Text(
              '+${widget.award.points}',
              style: HexColors.inkText(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: HexColors.goldenGlow,
              ).copyWith(shadows: const [
                Shadow(color: Colors.black, blurRadius: 6),
                Shadow(color: Colors.black, blurRadius: 2),
              ]),
            ),
          ),
        );
      },
    );
  }
}
