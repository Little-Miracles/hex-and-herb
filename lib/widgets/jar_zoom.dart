import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../game/yaga_kitchen.dart';
import '../theme.dart';
import 'ingredient_image.dart';
import 'tr_text.dart';

/// A tapped jar comes closer over the room (a small zoom), shows its
/// ingredient and name, and then the rules answer: a right one flies to the
/// satchel, a wrong one shakes and goes back. The room under it takes no
/// taps meanwhile.
class JarZoom extends StatefulWidget {
  const JarZoom({
    super.key,
    required this.from,
    required this.name,
    required this.thing,
    required this.resolve,
    required this.onRight,
    required this.onDone,
    this.item,
    this.growMs = 380,
    this.holdMs = 500,
  });

  /// Where the jar stands now (screen pixels of the stack this sits in).
  final Rect from;
  final String name;

  /// Ingredient picture shown in front of the jar; null for the bucket.
  final String? item;

  /// Builds the jar at a given height.
  final Widget Function(double height) thing;

  /// Asked once the jar is close; the game's answer.
  final Future<GatherResult> Function() resolve;

  /// The answer was "right": fly [size] from [center] to the satchel.
  final void Function(Offset center, Size size) onRight;
  final VoidCallback onDone;
  final int growMs;
  final int holdMs;

  static const Key zoomKey = Key('jar_zoom');

  @override
  State<JarZoom> createState() => _JarZoomState();
}

class _JarZoomState extends State<JarZoom> with TickerProviderStateMixin {
  late final AnimationController _grow = AnimationController(
      vsync: this, duration: Duration(milliseconds: widget.growMs));
  late final AnimationController _shake = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 450));
  Size _screen = const Size(1, 1);

  @override
  void initState() {
    super.initState();
    _run();
  }

  Rect _target() {
    final h = math.min(_screen.shortestSide * 0.5, 280.0);
    final w = h * widget.from.width / widget.from.height;
    return Rect.fromCenter(
        center: Offset(_screen.width / 2, _screen.height * 0.46),
        width: w,
        height: h);
  }

  Rect _now() {
    final t = Curves.easeOutBack.transform(_grow.value.clamp(0.0, 1.0));
    return Rect.lerp(widget.from, _target(), t)!;
  }

  Future<void> _run() async {
    await _grow.forward();
    if (!mounted) return;
    await Future<void>.delayed(Duration(milliseconds: widget.holdMs));
    if (!mounted) return;
    final result = await widget.resolve();
    if (!mounted) return;
    if (result == GatherResult.right) {
      final r = _now();
      widget.onRight(r.center, r.size);
      widget.onDone();
      return;
    }
    if (result == GatherResult.wrong || result == GatherResult.wrongAgain) {
      await _shake.forward();
      if (!mounted) return;
    }
    await _grow.reverse();
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _grow.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      _screen = box.biggest;
      return Stack(fit: StackFit.expand, children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: AnimatedBuilder(
            animation: _grow,
            builder: (_, __) => ColoredBox(
                color: Color.fromRGBO(0, 0, 0, 0.45 * _grow.value.clamp(0.0, 1.0))),
          ),
        ),
        AnimatedBuilder(
          animation: Listenable.merge([_grow, _shake]),
          builder: (_, __) {
            final r = _now();
            final s = _shake.value;
            final dx = _shake.isAnimating
                ? math.sin(s * math.pi * 8) * 8 * (1 - s)
                : 0.0;
            final showName = _grow.value > 0.8;
            return Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: r.left + dx,
                top: r.top,
                width: r.width,
                height: r.height,
                child: IgnorePointer(
                  child: KeyedSubtree(
                    key: JarZoom.zoomKey,
                    child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          widget.thing(r.height),
                          if (widget.item != null)
                            Positioned(
                              bottom: -r.height * 0.12,
                              child: IngredientImage(widget.item!,
                                  size: r.height * 0.55),
                            ),
                        ]),
                  ),
                ),
              ),
              if (showName)
                Positioned(
                  left: 0,
                  right: 0,
                  top: r.bottom + r.height * 0.22,
                  child: IgnorePointer(
                    child: Center(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xCC1A120A),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0x88FFC94D)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 5),
                          child: Text(
                            widget.name,
                            style: HexColors.inkText(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFFEDEFF5)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ]);
          },
        ),
      ]);
    });
  }
}
