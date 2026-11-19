import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../game/pause_controller.dart';
import '../game/spell_game.dart';
import '../theme.dart';
import 'spell_line_text.dart';
import 'top_bar.dart';

/// Top edge of the plaque area: the LOWER half of the screen only, so the
/// waking crossroads above stays visible. The phone candle and scroll button
/// sit just above this line.
double spellPlaquesTop(Size screen, double safeTop) =>
    math.max(screen.height * 0.5, safeTop + TopBar.barHeight + 8);

/// The 7 spell plaques: frosted-glass strips (at least 44 px high, like the
/// speech bubbles) in the LOWER half of the screen only. Wide screens use two
/// columns on either side of the candle; a portrait phone uses one full-width
/// column (the candle and scroll button sit above it).
/// Correct lines glow gold and fly up; a wrong one flashes red and shakes.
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

  /// Width kept free for the candle in the middle of a wide screen. Not used
  /// on a portrait phone, where the candle sits above the plaques.
  final double candleSlot;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(child: LayoutBuilder(builder: (context, c) {
      final phone = c.maxWidth / c.maxHeight < 0.65;
      final safeTop = MediaQuery.of(context).padding.top;
      final top = spellPlaquesTop(Size(c.maxWidth, c.maxHeight), safeTop);
      final fontSize = phone ? 16.0 : (c.maxWidth < 900 ? 17.0 : 19.0);
      final shown = game.shown;

      // A used plaque flies up, then its slot collapses so the rest slide
      // together (no empty plaque is left).
      Widget plaque(int i) => _PlaqueSlot(
            key: ValueKey('${game.attempt}-$i'),
            done: game.isDone(i),
            child: Padding(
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
          ));

      Widget column(Iterable<int> indexes) =>
          Column(mainAxisSize: MainAxisSize.min, children: [
            for (final i in indexes) plaque(i),
          ]);

      final all = List<int>.generate(shown.length, (i) => i);
      final Widget body = phone
          ? column(all)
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

/// Keeps a plaque's place until it has flown away, then collapses its height
/// (animated). If the plaque comes back (a wrong tap steps the spell back) the
/// slot opens again.
class _PlaqueSlot extends StatefulWidget {
  const _PlaqueSlot({super.key, required this.done, required this.child});

  final bool done;
  final Widget child;

  @override
  State<_PlaqueSlot> createState() => _PlaqueSlotState();
}

class _PlaqueSlotState extends State<_PlaqueSlot> {
  static const Duration _flight = Duration(milliseconds: 650);
  Timer? _timer;
  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    _collapsed = widget.done;
  }

  @override
  void didUpdateWidget(_PlaqueSlot old) {
    super.didUpdateWidget(old);
    if (widget.done == old.done) return;
    _timer?.cancel();
    if (widget.done) {
      _timer = PausableTimer(_flight, () {
        if (mounted) setState(() => _collapsed = true);
      });
    } else {
      setState(() => _collapsed = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedSize(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none, // keep the glow and shadow of the plaque
        child: _collapsed
            ? const SizedBox(width: double.infinity, height: 0)
            : widget.child,
      );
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
              wrong: wrong,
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
    required this.wrong,
    required this.fontSize,
    required this.onTap,
  });

  final SpellItem item;
  final bool glow;
  final bool wrong;
  final double fontSize;
  final VoidCallback onTap;

  static const double _radius = 12;

  @override
  Widget build(BuildContext context) {
    final rim = glow
        ? HexColors.goldenGlow
        : wrong
            ? const Color(0xFFFF5A4D)
            : HexColors.silver.withOpacity(0.55);
    final shape = BorderRadius.circular(_radius);
    // The gold glow sits behind the glass; no dark shadow, because it would
    // show through the translucent panel.
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: glow
            ? [
                BoxShadow(
                  color: HexColors.goldenGlow.withOpacity(0.85),
                  blurRadius: 22,
                  spreadRadius: 3,
                ),
              ]
            : const [],
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: shape,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  (glow
                          ? HexColors.goldenGlow
                          : wrong
                              ? const Color(0xFFFF3B30)
                              : Colors.white)
                      .withOpacity(glow || wrong ? 0.42 : 0.20),
                  (wrong ? const Color(0xFF7A0F0A) : Colors.black)
                      .withOpacity(glow ? 0.20 : 0.34),
                ],
              ),
              border: Border.all(color: rim, width: glow || wrong ? 1.8 : 1.2),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: shape,
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Center(
                      child: SpellLineText(
                        english: item.text,
                        hintColor: HexColors.silverMid,
                        style: TextStyle(
                          fontSize: fontSize,
                          fontWeight: FontWeight.w700,
                          color: HexColors.silverBright,
                          shadows: const [
                            Shadow(color: Colors.black54, blurRadius: 3),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
