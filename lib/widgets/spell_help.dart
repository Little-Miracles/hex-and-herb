import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'spell_line_text.dart';
import 'top_bar.dart';

/// Round help button next to the candle: the spell scroll picture. Tap shows
/// the spell lines. While [pulse] is true it pulses to catch the eye.
class SpellScrollButton extends StatelessWidget {
  const SpellScrollButton({
    super.key,
    required this.clock,
    required this.pulse,
    required this.onTap,
  });

  static const double size = 56;
  static const String asset = 'assets/images/items/spell_scroll.webp';

  /// Repeating 0..1 animation used for the pulse.
  final Animation<double> clock;
  final bool pulse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: AnimatedBuilder(
        animation: clock,
        builder: (_, child) {
          final k = pulse ? 0.5 + 0.5 * math.sin(clock.value * math.pi * 2) : 0.0;
          return Transform.scale(
            scale: 1 + 0.18 * k,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: HexColors.goldenGlow.withOpacity(pulse ? 0.35 + 0.55 * k : 0.25),
                    blurRadius: pulse ? 14 + 14 * k : 10,
                    spreadRadius: pulse ? 2 + 4 * k : 1,
                  ),
                ],
              ),
              child: child,
            ),
          );
        },
        child: Material(
          color: HexColors.parchment,
          shape: const CircleBorder(
            side: BorderSide(color: Color(0xFF6B4A2B), width: 2),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Padding(
                padding: const EdgeInsets.all(7),
                child: Image.asset(
                  asset,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Parchment panel over the scene with the spell lines and a ✕ to close. It
/// sits in the upper part of the screen so the plaques stay reachable, and
/// does not stop the candle.
class SpellScrollPanel extends StatelessWidget {
  const SpellScrollPanel({super.key, required this.lines, required this.onClose});

  final List<String> lines;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final top = mq.padding.top + TopBar.barHeight + 8;
    final maxH = math.max(200.0, mq.size.height * 0.5 - top);
    return Positioned(
      top: top,
      left: 12,
      right: 12,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, maxHeight: maxH),
          child: Material(
            color: HexColors.parchment,
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFF6B4A2B), width: 2),
            ),
            child: Stack(
              children: [
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 52, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final line in lines)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: SpellLineText(
                            english: line,
                            textAlign: TextAlign.left,
                            hintColor: const Color(0xFF6E6252),
                            style: HexColors.inkText(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              height: 1.25,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Positioned(
                  right: 2,
                  top: 2,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.close, color: HexColors.ink),
                      onPressed: onClose,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
