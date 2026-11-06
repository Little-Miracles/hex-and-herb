import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/spell_game.dart';
import '../theme.dart';
import 'spell_line_text.dart';
import 'top_bar.dart';

/// The 7 spell plaques: large floating parchment strips (at least 48 px high).
/// Correct lines glow and fly up; a wrong one flashes dull and shakes.
/// Short screens use two columns so nothing is cut off.
class SpellPlaques extends StatelessWidget {
  const SpellPlaques({
    super.key,
    required this.game,
    required this.ambient,
    required this.shake,
    required this.wrongIndex,
    required this.fadeOut,
    required this.onTap,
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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final top = MediaQuery.of(context).padding.top + TopBar.barHeight + 8;
      const bottom = 120.0; // room for the candle
      final availH = c.maxHeight - top - bottom;
      final count = game.shown.length;
      const itemH = 62.0;
      final twoCols = availH < count * itemH && c.maxWidth >= 560;
      final cols = twoCols ? 2 : 1;
      final itemW = math.min(
        560.0,
        (c.maxWidth - 24 - (cols - 1) * 12) / cols,
      );
      return Padding(
        padding: EdgeInsets.only(top: top, bottom: bottom),
        child: Center(
          child: SingleChildScrollView(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                for (var i = 0; i < count; i++)
                  SizedBox(
                    width: itemW,
                    child: _Plaque(
                      index: i,
                      item: game.shown[i],
                      done: game.isDone(i),
                      wrong: wrongIndex == i,
                      hidden: fadeOut,
                      ambient: ambient,
                      shake: shake,
                      onTap: () => onTap(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _Plaque extends StatelessWidget {
  const _Plaque({
    required this.index,
    required this.item,
    required this.done,
    required this.wrong,
    required this.hidden,
    required this.ambient,
    required this.shake,
    required this.onTap,
  });

  final int index;
  final SpellItem item;
  final bool done;
  final bool wrong;
  final bool hidden;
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
    required this.onTap,
  });

  final SpellItem item;
  final bool glow;
  final bool dull;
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
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Center(
                child: SpellLineText(
                  english: item.text,
                  style: HexColors.inkText(fontSize: 21, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
