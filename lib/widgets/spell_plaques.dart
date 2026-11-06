import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/spell_game.dart';
import '../theme.dart';
import 'spell_line_text.dart';
import 'top_bar.dart';

/// The 7 spell plaques: parchment strips (at least 44 px high) in the LOWER
/// half of the screen only, so the waking crossroads above stays visible.
/// Wide screens use two columns on either side of the candle; a portrait phone
/// uses one column with the candle at its right edge.
/// Correct lines glow and fly up; a wrong one flashes dull and shakes.
class SpellPlaques extends StatelessWidget {
  const SpellPlaques({
    super.key,
    required this.game,
    required this.ambient,
    required this.shake,
    required this.wrongIndex,
    required this.fadeOut,
    required this.onTap,
    required this.banner,
    required this.showBanner,
    required this.candleSlot,
  });

  final SpellGame game;

  /// Repeating 0..1 clock for the gentle float.
  final Animation<double> ambient;

  /// 0..1 once per wrong tap.
  final Animation<double> shake;
  final int? wrongIndex;

  /// True while the candle is out: all plaques fade away.
  final bool fadeOut;
  final ValueChanged<int> onTap;

  /// The hint banner above the plaques; fades when [showBanner] is false.
  final Widget banner;
  final bool showBanner;

  /// Width kept free for the candle (centre on wide screens, right edge on a
  /// portrait phone).
  final double candleSlot;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(child: LayoutBuilder(builder: (context, c) {
      final phone = c.maxWidth / c.maxHeight < 0.65;
      final safeTop = MediaQuery.of(context).padding.top;
      final top = math.max(c.maxHeight * 0.5, safeTop + TopBar.barHeight + 8);
      final fontSize = phone ? 16.0 : (c.maxWidth < 900 ? 17.0 : 19.0);
      final shown = game.shown;

      Widget plaque(int i) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _Plaque(
              index: i,
              item: shown[i],
              done: game.isDone(i),
              wrong: wrongIndex == i,
              hidden: fadeOut,
              fontSize: fontSize,
              ambient: ambient,
              shake: shake,
              onTap: () => onTap(i),
            ),
          );

      Widget column(Iterable<int> indexes) =>
          Column(mainAxisSize: MainAxisSize.min, children: [
            for (final i in indexes) plaque(i),
          ]);

      final all = List<int>.generate(shown.length, (i) => i);
      final Widget body = phone
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: column(all)),
              SizedBox(width: candleSlot),
            ])
          : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: column(all.take(4))),
              SizedBox(width: candleSlot),
              Expanded(child: column(all.skip(4))),
            ]);

      return Padding(
        padding: EdgeInsets.fromLTRB(10, top, 10, 6),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedOpacity(
                duration: const Duration(milliseconds: 600),
                opacity: showBanner ? 1 : 0,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: banner,
                ),
              ),
              body,
            ],
          ),
        ),
      );
    }));
  }
}

class _Plaque extends StatelessWidget {
  const _Plaque({
    required this.index,
    required this.item,
    required this.done,
    required this.wrong,
    required this.hidden,
    required this.fontSize,
    required this.ambient,
    required this.shake,
    required this.onTap,
  });

  final int index;
  final SpellItem item;
  final bool done;
  final bool wrong;
  final bool hidden;
  final double fontSize;
  final Animation<double> ambient;
  final Animation<double> shake;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gone = done || hidden;
    return AnimatedSlide(
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeIn,
      offset: done ? const Offset(0, -2.5) : Offset.zero,
      child: AnimatedOpacity(
        duration: Duration(milliseconds: done ? 650 : 500),
        opacity: gone ? 0 : 1,
        child: IgnorePointer(
          ignoring: gone,
          child: AnimatedBuilder(
            animation: Listenable.merge([ambient, shake]),
            builder: (context, child) {
              final a = ambient.value * math.pi * 2;
              final bob = math.sin(a + index * 0.9) * 3;
              final dx = wrong ? math.sin(shake.value * math.pi * 8) * 9 * (1 - shake.value) : 0.0;
              return Transform.translate(offset: Offset(dx, bob), child: child);
            },
            child: _PlaqueBody(
              item: item,
              glow: done,
              dull: wrong,
              fontSize: fontSize,
              onTap: onTap,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaqueBody extends StatelessWidget {
  const _PlaqueBody({
    required this.item,
    required this.glow,
    required this.dull,
    required this.fontSize,
    required this.onTap,
  });

  final SpellItem item;
  final bool glow;
  final bool dull;
  final double fontSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = dull
        ? const [Color(0xFF9A948A), Color(0xFF7C766C)]
        : const [Color(0xFFF7E9C9), Color(0xFFE0CB9C)];
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            border: Border.all(color: const Color(0xFF6B4A2B), width: 2),
            boxShadow: [
              BoxShadow(
                color: glow
                    ? HexColors.goldenGlow.withOpacity(0.9)
                    : Colors.black.withOpacity(0.45),
                blurRadius: glow ? 22 : 8,
                spreadRadius: glow ? 4 : 0,
              ),
            ],
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Center(
                child: SpellLineText(
                  english: item.text,
                  style: HexColors.inkText(fontSize: fontSize, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
