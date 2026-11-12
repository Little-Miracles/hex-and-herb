import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../data/yaga_kitchen_config.dart';
import '../game/yaga_kitchen.dart';
import '../theme.dart';
import 'ingredient_image.dart';
import 'kitchen_vessels.dart';
import 'top_bar.dart';
import 'tr_text.dart';

/// Called when a jar is tapped. [center] is the jar's centre on screen (global
/// coordinates) and [size] its size, so the screen can fly its content to the
/// book. Returns what the rules said.
typedef JarTap = GatherResult Function(JarDef jar, Offset center, Size size);

const List<JarShape> _slotShapes = [
  JarShape.potBelly,
  JarShape.tall,
  JarShape.squat,
  JarShape.round,
  JarShape.flask,
  JarShape.wide,
  JarShape.slim,
  JarShape.apothecary,
];

const List<Color> _slotTints = [
  Color(0xFFBCD6C4),
  Color(0xFFD6C9A0),
  Color(0xFFC5CDE0),
  Color(0xFFD9B8A8),
  Color(0xFFB5D4D0),
  Color(0xFFCDBFD8),
  Color(0xFFD8D2B0),
  Color(0xFFB9CDB0),
];

/// Baba Yaga's cupboard: a wooden shelf with eight code-drawn jars, each with
/// its ingredient inside. Tapping a jar picks it; the close button goes back
/// to the hut. [jars] is already in this visit's (shuffled) order.
class YagaCupboard extends StatefulWidget {
  const YagaCupboard({
    super.key,
    required this.jars,
    required this.game,
    required this.timings,
    required this.onTapJar,
    required this.onClose,
  });

  final List<JarDef> jars;
  final KitchenGame game;
  final KitchenTimings timings;
  final JarTap onTapJar;
  final VoidCallback onClose;

  @override
  State<YagaCupboard> createState() => _YagaCupboardState();
}

class _YagaCupboardState extends State<YagaCupboard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rattle = AnimationController(
      vsync: this, duration: widget.timings.d('rattleMs'));
  final Map<String, GlobalKey> _keys = {};
  String? _rattling;
  String? _caption;
  Timer? _captionTimer;
  Timer? _closeTimer;

  @override
  void initState() {
    super.initState();
    widget.game.addListener(_gameChanged);
  }

  @override
  void dispose() {
    widget.game.removeListener(_gameChanged);
    _captionTimer?.cancel();
    _closeTimer?.cancel();
    _rattle.dispose();
    super.dispose();
  }

  void _gameChanged() {
    // Both right jars are in the satchel: the cupboard has nothing more.
    final done = widget.jars
        .where((j) => j.correct)
        .every((j) => widget.game.has(j.item));
    if (done && _closeTimer == null) {
      _closeTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) widget.onClose();
      });
    }
  }

  void _tap(JarDef jar) {
    final box = _keys[jar.id]?.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    final result = widget.onTapJar(jar, center, box.size);
    setState(() => _caption = jar.name);
    _captionTimer?.cancel();
    _captionTimer = Timer(widget.timings.d('nameMs'), () {
      if (mounted) setState(() => _caption = null);
    });
    if (result == GatherResult.wrong || result == GatherResult.wrongAgain) {
      _rattling = jar.id;
      _rattle.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + TopBar.barHeight;
    return Stack(fit: StackFit.expand, children: [
      GestureDetector(
        key: const Key('cupboard_barrier'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onClose,
        child: const ColoredBox(color: Color(0xCC0B0907)),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(12, top + 4, 12, 12),
        child: LayoutBuilder(builder: (context, box) {
          final panelW = math.min(box.maxWidth, 620.0);
          return Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: panelW,
                child: _panel(panelW),
              ),
            ),
          );
        }),
      ),
    ]);
  }

  Widget _panel(double panelW) {
    const pad = 16.0;
    final jarW = math.min(96.0, (panelW - pad * 2) / 4 - 12);
    final rows = [
      widget.jars.take(4).toList(),
      widget.jars.skip(4).take(4).toList(),
    ];
    return Stack(clipBehavior: Clip.none, children: [
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3A2414), Color(0xFF24150B)],
          ),
          border: Border.all(color: const Color(0xFF6B4524), width: 4),
          boxShadow: const [
            BoxShadow(color: Color(0xAA000000), blurRadius: 18),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(pad, pad + 8, pad, pad),
          child: AnimatedBuilder(
            animation: Listenable.merge([widget.game, _rattle]),
            builder: (context, _) => Column(mainAxisSize: MainAxisSize.min, children: [
              for (var r = 0; r < rows.length; r++) ...[
                _shelf(rows[r], r * 4, jarW),
                if (r < rows.length - 1) const SizedBox(height: 10),
              ],
              SizedBox(
                height: 34,
                child: Center(
                  child: _caption == null
                      ? null
                      : Text(
                          _caption!,
                          style: HexColors.inkText(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFEDEFF5)),
                        ),
                ),
              ),
            ]),
          ),
        ),
      ),
      // Candle light along the top edge.
      Positioned.fill(
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const RadialGradient(
                center: Alignment(0.8, -0.9),
                radius: 1.2,
                colors: [Color(0x33FFB45A), Color(0x00FFB45A)],
              ),
            ),
          ),
        ),
      ),
      Positioned(
        top: -8,
        right: -8,
        child: Material(
          color: const Color(0xFF2B1A0E),
          shape: const CircleBorder(
              side: BorderSide(color: Color(0xFFC9A464), width: 2)),
          child: InkWell(
            key: const Key('cupboard_close'),
            customBorder: const CircleBorder(),
            onTap: widget.onClose,
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Icon(Icons.close, color: Color(0xFFEDEFF5)),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _shelf(List<JarDef> row, int firstSlot, double jarW) {
    final tallest = [
      for (var i = 0; i < row.length; i++)
        GlassJar.heightFor(_slotShapes[firstSlot + i], jarW),
    ].reduce(math.max);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        height: tallest,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < row.length; i++) _jar(row[i], firstSlot + i, jarW),
          ],
        ),
      ),
      // The plank the jars stand on.
      Container(
        height: 12,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(3),
          gradient: const LinearGradient(
              colors: [Color(0xFF7B5230), Color(0xFF5A3A1E)]),
        ),
      ),
    ]);
  }

  Widget _jar(JarDef jar, int slot, double jarW) {
    final taken = widget.game.has(jar.item);
    final key = _keys.putIfAbsent(jar.id, () => GlobalKey());
    var dx = 0.0;
    if (_rattling == jar.id && _rattle.isAnimating) {
      final t = _rattle.value;
      dx = math.sin(t * math.pi * 8) * 5 * (1 - t);
    }
    return GestureDetector(
      key: ValueKey(jar.id),
      behavior: HitTestBehavior.opaque,
      onTap: () => _tap(jar),
      child: Transform.translate(
        offset: Offset(dx, 0),
        child: SizedBox(
          key: key,
          child: GlassJar(
            shape: _slotShapes[slot],
            lid: slot.isEven ? JarLid.cork : JarLid.cloth,
            tint: _slotTints[slot],
            width: jarW,
            cobweb: slot == 2,
            child: taken ? null : IngredientImage(jar.item, size: jarW * .62),
          ),
        ),
      ),
    );
  }
}
