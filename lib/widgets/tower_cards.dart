import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/tower_spell_choice.dart';
import 'spell_prompt.dart';

/// The four spell cards at the Wizard's tower, stacked in the order of
/// [TowerSpellChoice.order].
///
/// A wrong card wobbles from side to side for [wobbleMs] and stays in its
/// place; when it stops, [onWobbleEnd] is called (the screen then calls
/// `TowerSpellChoice.wobbleEnded`). Once the right card is chosen it glows and
/// no card takes taps. The column is scaled down when it would not fit, so
/// four cards never overlap and never leave the screen. Texts are English
/// sources; [SpellPrompt] translates each as one sentence.
class TowerCards extends StatefulWidget {
  const TowerCards({
    super.key,
    required this.choice,
    required this.texts,
    required this.wobbleMs,
    required this.wobblePx,
    required this.onTap,
    required this.onWobbleEnd,
    this.chosen,
  });

  final TowerSpellChoice choice;

  /// English text of each card.
  final Map<TowerCard, String> texts;
  final int wobbleMs;
  final double wobblePx;
  final ValueChanged<TowerCard> onTap;
  final VoidCallback onWobbleEnd;

  /// The right card once it was tapped; null before.
  final TowerCard? chosen;

  /// Key of a card, for tests.
  static Key keyOf(TowerCard c) => Key('tower_card_${c.name}');

  @override
  State<TowerCards> createState() => _TowerCardsState();
}

class _TowerCardsState extends State<TowerCards>
    with SingleTickerProviderStateMixin {
  late final AnimationController _wobble = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.wobbleMs),
  )..addStatusListener(_status);

  TowerCard? _shaking;

  @override
  void initState() {
    super.initState();
    _syncWobble();
  }

  @override
  void didUpdateWidget(TowerCards oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncWobble();
  }

  /// Starts the animation when the choice has a card that wobbles.
  void _syncWobble() {
    final w = widget.choice.wobbling;
    if (w != null && _shaking == null) {
      _shaking = w;
      _wobble.forward(from: 0);
    }
  }

  void _status(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    _shaking = null;
    if (mounted) widget.onWobbleEnd();
  }

  @override
  void dispose() {
    _wobble.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final width = (box.maxWidth - 32).clamp(120.0, 380.0);
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in widget.choice.order)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: _card(c, width),
              ),
          ],
        ),
      );
    });
  }

  Widget _card(TowerCard c, double width) {
    final won = widget.chosen != null;
    final card = SizedBox(
      width: width,
      child: SpellPrompt(
        key: TowerCards.keyOf(c),
        text: widget.texts[c] ?? '',
        onTap: () => widget.onTap(c),
        maxWidth: width,
        pulse: false,
        glow: c == widget.chosen,
      ),
    );
    return IgnorePointer(
      ignoring: won,
      child: AnimatedBuilder(
        animation: _wobble,
        child: card,
        builder: (context, child) {
          if (c != _shaking) return child!;
          final t = _wobble.value;
          // Three swings that die down.
          final dx = widget.wobblePx * math.sin(t * 6 * math.pi) * (1 - 0.6 * t);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
      ),
    );
  }
}
