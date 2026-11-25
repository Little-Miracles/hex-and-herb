import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'panel_scale.dart';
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
          final k =
              pulse ? 0.5 + 0.5 * math.sin(clock.value * math.pi * 2) : 0.0;
          return Transform.scale(
            scale: 1 + 0.18 * k,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: HexColors.goldenGlow
                        .withOpacity(pulse ? 0.35 + 0.55 * k : 0.25),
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

/// Room kept free at the right of the strip for the Skip button.
const double kSpellStripRightGap = 96;

/// Where the spell reminder strip opens: a thin band at the very TOP of the
/// screen (just under the top bar), over the sky. It ends above the plaque
/// area (the lower half), so it never covers a plaque.
Rect scrollPanelArea(Size screen, double topInset) {
  final bottom = math.max(topInset + 60, screen.height * 0.5 - 8);
  return Rect.fromLTRB(
    8,
    topInset,
    math.max(120, screen.width - kSpellStripRightGap),
    bottom,
  );
}

/// Thin frosted-glass strip with the spell lines in small text and a ✕ to
/// close. It does not stop the candle, and the plaques stay tappable.
class SpellScrollPanel extends StatelessWidget {
  const SpellScrollPanel(
      {super.key, required this.lines, required this.onClose});

  final List<String> lines;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final top = mq.padding.top + TopBar.barHeight + 4;
    final area = scrollPanelArea(mq.size, top);
    // Sizes are written for the strip on a 390 px phone (286 wide).
    final s = PanelScale(math.min(560.0, area.width), reference: 286);
    return Positioned.fromRect(
      rect: area,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 560, maxHeight: area.height),
          // The strip is as thin as its text; it never grows past the sky.
          child: ClipRRect(
            borderRadius: BorderRadius.circular(s.px(12)),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(s.px(12)),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withOpacity(0.18),
                      Colors.black.withOpacity(0.34),
                    ],
                  ),
                  border: Border.all(
                      color: HexColors.silver.withOpacity(0.55), width: 1.2),
                ),
                child: Stack(
                  children: [
                    SingleChildScrollView(
                      padding:
                          EdgeInsets.fromLTRB(s.px(14), s.px(8), 48, s.px(8)),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in lines)
                            Padding(
                              padding: EdgeInsets.only(bottom: s.px(2)),
                              child: SpellLineText(
                                english: line,
                                textAlign: TextAlign.left,
                                hintColor: HexColors.silverMid,
                                style: TextStyle(
                                  fontSize: s.px(13),
                                  fontWeight: FontWeight.w700,
                                  height: 1.2,
                                  color: HexColors.silverBright,
                                  shadows: const [
                                    Shadow(
                                        color: Colors.black54, blurRadius: 3),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton(
                          tooltip: 'Close',
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.close,
                              size: 20, color: HexColors.silverBright),
                          onPressed: onClose,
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
    );
  }
}
