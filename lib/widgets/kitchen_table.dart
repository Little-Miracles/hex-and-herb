import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/yaga_kitchen_config.dart';
import '../game/yaga_kitchen.dart';
import 'hut_inside_effects.dart' show paintSteamPuffs;
import 'ingredient_image.dart';
import 'kitchen_vessels.dart';

/// The vial starts to fly: [center] is global, [size] the vial's size.
typedef VialRise = void Function(Offset center, Size size);

/// The work on Baba Yaga's table: the cutting board (swipe or tap it five
/// times), then the chopped herbs go into one of three vessels. A wrong
/// vessel steams and shows a bowl of borscht; the carved box makes the base.
/// It draws nothing while the apprentice is still gathering.
class KitchenTable extends StatefulWidget {
  const KitchenTable({
    super.key,
    required this.game,
    required this.cfg,
    required this.width,
    required this.onStroke,
    required this.onWrongVessel,
    required this.onBase,
    required this.onVial,
    this.onTock,
  });

  final KitchenGame game;
  final YagaKitchenConfig cfg;

  /// Room for the board and the vessels.
  final double width;
  final VoidCallback onStroke;
  final void Function(VesselDef vessel, VesselResult result) onWrongVessel;
  final VoidCallback onBase;
  final VialRise onVial;

  /// A vessel landed on the table (a soft "tock").
  final VoidCallback? onTock;

  /// Key of the soft glow around the board / the vessels (while that step is
  /// the current one).
  static const Key boardGlowKey = Key('board_glow');
  static const Key vesselsGlowKey = Key('vessels_glow');

  @override
  State<KitchenTable> createState() => _KitchenTableState();
}

enum _Fx { none, borscht, base }

class _KitchenTableState extends State<KitchenTable>
    with TickerProviderStateMixin {
  late final AnimationController _jump = AnimationController(
      vsync: this, duration: widget.cfg.timings.d('jumpMs'));
  late final AnimationController _fx =
      AnimationController(vsync: this, duration: const Duration(seconds: 1));

  // The vessels slide onto the table one by one; the glow breathes slowly.
  late final AnimationController _slide = AnimationController(
      vsync: this,
      duration: Duration(
          milliseconds: widget.cfg.timings.ms('vesselSlideMs') * 3 +
              widget.cfg.timings.ms('vesselGapMs') * 2));
  late final AnimationController _breath = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat(reverse: true);
  KitchenStage? _lastStage;
  int _landed = 0;

  final GlobalKey _boxKey = GlobalKey();
  _Fx _kind = _Fx.none;
  String? _fxVessel;
  bool _committed = false;

  // A swipe across the board.
  double _swipeLen = 0;
  double? _knifeX;

  @override
  void initState() {
    super.initState();
    widget.game.addListener(_changed);
    _fx.addListener(_fxTick);
    _slide.addListener(_slideTick);
    _lastStage = widget.game.stage;
    // Back in the hut with the vessels already out: no sliding again.
    if (_lastStage == KitchenStage.vessels || _lastStage == KitchenStage.done) {
      _slide.value = 1;
      _landed = 3;
    }
  }

  @override
  void dispose() {
    widget.game.removeListener(_changed);
    _jump.dispose();
    _fx.dispose();
    _slide.dispose();
    _breath.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final stage = widget.game.stage;
    if (stage == KitchenStage.vessels && _lastStage != KitchenStage.vessels) {
      _landed = 0;
      _slide.forward(from: 0);
    }
    _lastStage = stage;
    setState(() {});
  }

  /// Progress 0..1 of vessel [i] sliding in.
  double _arrival(int i) {
    final tm = widget.cfg.timings;
    final slide = tm.ms('vesselSlideMs');
    final gap = tm.ms('vesselGapMs');
    final ms = _slide.value * _slide.duration!.inMilliseconds;
    return ((ms - i * (slide + gap)) / slide).clamp(0.0, 1.0);
  }

  void _slideTick() {
    while (_landed < 3 && _arrival(_landed) >= 1) {
      _landed++;
      widget.onTock?.call();
    }
  }

  /// A soft breathing outline around [child] while its step is current.
  Widget _glowFrame(Key key, Widget child, bool on) {
    if (!on) return child;
    return AnimatedBuilder(
      key: key,
      animation: _breath,
      builder: (_, c) {
        final t = Curves.easeInOut.transform(_breath.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                  color: Color.fromRGBO(255, 201, 107, 0.18 + 0.22 * t),
                  blurRadius: 12 + 8 * t,
                  spreadRadius: 1 + 2 * t),
            ],
          ),
          child: c,
        );
      },
      child: child,
    );
  }

  bool get _busy => _kind != _Fx.none;

  void _stroke() {
    if (_busy || widget.game.stage != KitchenStage.chopping) return;
    widget.game.chop();
    _jump.forward(from: 0);
    widget.onStroke();
  }

  void _choose(String id) {
    if (_busy || widget.game.stage != KitchenStage.vessels) return;
    final v = widget.cfg.vessel(id);
    if (v == null) return;
    final tm = widget.cfg.timings;
    setState(() {
      _fxVessel = id;
      _committed = false;
      _kind = v.correct ? _Fx.base : _Fx.borscht;
    });
    if (!v.correct) {
      // The point is paid when the steam bursts.
      final r = widget.game.chooseVessel(id);
      widget.onWrongVessel(v, r);
    }
    _fx.duration = v.correct ? tm.d('baseMs') : tm.d('borschtMs');
    _fx.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() {
        _kind = _Fx.none;
        _fxVessel = null;
      });
    });
  }

  void _fxTick() {
    if (_kind != _Fx.base || _committed || _fx.value < 0.78) return;
    _committed = true;
    widget.game.chooseVessel(_fxVessel!);
    widget.onBase();
    final box = _boxKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      final top = box.localToGlobal(Offset(box.size.width / 2, box.size.height * .3));
      widget.onVial(top, Size.square(box.size.width * .6));
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _fx,
        builder: (context, _) => _content(),
      );

  Widget _content() {
    final stage = widget.game.stage;
    final working = stage == KitchenStage.chopping ||
        stage == KitchenStage.vessels ||
        _busy;
    // A FittedBox above needs something with a size, even when idle.
    if (!working) return SizedBox(width: widget.width, height: 1);

    final bw = math.min(widget.width, 420.0);
    final bh = CuttingBoard.heightFor(bw);
    final vw = math.min(120.0, (bw - 24) / 3);
    final showVessels = stage == KitchenStage.vessels || _busy;

    return SizedBox(
      width: bw,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _glowFrame(KitchenTable.boardGlowKey, _board(bw, bh, stage),
            stage == KitchenStage.chopping),
        if (showVessels) ...[
          const SizedBox(height: 14),
          _glowFrame(
            KitchenTable.vesselsGlowKey,
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < widget.cfg.vessels.length; i++)
                  _sliding(i, _vessel(widget.cfg.vessels[i], vw), vw),
              ],
            ),
            stage == KitchenStage.vessels && !_busy,
          ),
        ],
      ]),
    );
  }

  /// Vessel [i] drops onto the table from above, a little after the one
  /// before.
  Widget _sliding(int i, Widget child, double vw) {
    return AnimatedBuilder(
      animation: _slide,
      builder: (_, c) {
        final p = _arrival(i);
        final e = Curves.easeOutBack.transform(p);
        return Opacity(
          opacity: Curves.easeOut.transform(p),
          child: Transform.translate(
              offset: Offset(0, -vw * 0.9 * (1 - e)), child: c),
        );
      },
      child: child,
    );
  }

  // -- the board ------------------------------------------------------------

  Widget _board(double bw, double bh, KitchenStage stage) {
    final cfg = widget.cfg;
    final needed = cfg.strokes;
    final strokes = widget.game.strokes;
    final chopping = stage == KitchenStage.chopping;
    final pileVisible = !chopping && _kind != _Fx.borscht && !_pileGone;
    final cubes = strokes * 2 >= needed;

    final body = SizedBox(
      width: bw,
      height: bh,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: CuttingBoard(width: bw)),
        if (chopping)
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _jump,
              builder: (_, __) => CustomPaint(
                painter: ChopBitsPainter(
                    strokes: strokes, needed: needed, jump: _jump.value),
              ),
            ),
          ),
        if (chopping)
          Positioned(
            left: bw * .04,
            bottom: bh * .06,
            width: bw * .34,
            child: AnimatedCrossFade(
              duration: const Duration(milliseconds: 250),
              crossFadeState:
                  cubes ? CrossFadeState.showSecond : CrossFadeState.showFirst,
              firstChild: Image.asset(
                  IngredientImage.assetOf('aloe_leaf'),
                  fit: BoxFit.contain),
              secondChild: Image.asset(IngredientImage.assetOf('aloe_gel'),
                  fit: BoxFit.contain),
            ),
          ),
        if (chopping) _knife(bw, bh),
        if (pileVisible)
          Positioned(
            left: bw * .2,
            top: bh * .08,
            width: bw * .5,
            height: bh * .8,
            child: _pile(bw * .5, bh * .8),
          ),
      ]),
    );
    if (!chopping) return body;
    return GestureDetector(
      key: const Key('chop_board'),
      behavior: HitTestBehavior.opaque,
      onTap: _stroke,
      onPanStart: (d) {
        _swipeLen = 0;
        setState(() => _knifeX = d.localPosition.dx);
      },
      onPanUpdate: (d) {
        _swipeLen += d.delta.dx.abs();
        setState(() => _knifeX = d.localPosition.dx);
      },
      onPanEnd: (_) {
        final long = _swipeLen >= cfg.minSwipePx;
        setState(() => _knifeX = null);
        if (long) _stroke();
      },
      child: body,
    );
  }

  bool get _pileGone => _kind == _Fx.base && _fx.value > 0.2;

  Widget _knife(double bw, double bh) {
    return AnimatedBuilder(
      animation: _jump,
      builder: (_, __) {
        final down = math.sin(_jump.value * math.pi) * bh * .12;
        final x = (_knifeX ?? bw * .55).clamp(bw * .1, bw * .8);
        return Positioned(
          left: x - bw * .1,
          top: bh * .18 + down,
          child: Transform.rotate(
            angle: -0.12,
            child: IgnorePointer(child: Knife(length: bw * .36)),
          ),
        );
      },
    );
  }

  Widget _pile(double w, double h) {
    final needed = widget.cfg.strokes;
    Widget pile() => SizedBox(
          width: w,
          height: h,
          child: Stack(alignment: Alignment.center, children: [
            CustomPaint(
              size: Size(w, h),
              painter: ChopBitsPainter(
                  strokes: needed, needed: needed, jump: 0, compact: true),
            ),
            Positioned(
              bottom: 0,
              width: w * .7,
              child: Image.asset(IngredientImage.assetOf('aloe_gel'),
                  fit: BoxFit.contain),
            ),
          ]),
        );
    final fade = _kind == _Fx.base
        ? (1 - _fx.value / 0.2).clamp(0.0, 1.0)
        : 1.0;
    return Opacity(
      opacity: fade,
      child: Draggable<String>(
        key: const Key('herb_pile'),
        data: 'pile',
        feedback: Opacity(opacity: .9, child: pile()),
        childWhenDragging: Opacity(opacity: .25, child: pile()),
        child: pile(),
      ),
    );
  }

  // -- the vessels -----------------------------------------------------------

  Widget _vessel(VesselDef v, double vw) {
    final cellH = vw * .95;
    final isFx = _fxVessel == v.id;
    return DragTarget<String>(
      onAccept: (_) => _choose(v.id),
      builder: (context, hovering, _) {
        return GestureDetector(
          key: Key('vessel_${v.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _choose(v.id),
          child: AnimatedBuilder(
            animation: _fx,
            builder: (context, _) => SizedBox(
              width: vw,
              height: cellH,
              child: Stack(
                alignment: Alignment.bottomCenter,
                clipBehavior: Clip.none,
                children: [
                  if (hovering.isNotEmpty)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: const Color(0x33FFD678),
                        ),
                      ),
                    ),
                  _vesselBody(v, vw, isFx),
                  if (isFx && _kind == _Fx.borscht) ..._borschtLayers(vw, cellH),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _vesselBody(VesselDef v, double vw, bool isFx) {
    switch (v.id) {
      case 'pot':
        return ClayPot(width: vw);
      case 'bowl':
        return WoodenBowl(width: vw);
      default:
        var open = 0.0;
        var glow = 0.0;
        double? vial;
        if (isFx && _kind == _Fx.base) {
          final t = _fx.value;
          double ramp(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
          // Open to take the herbs, shut, glow, open again, glow fades.
          open = ramp(0, .12) * (1 - ramp(.2, .38)) + ramp(.65, .8);
          glow = ramp(.38, .62) * (1 - ramp(.85, 1.0));
          if (t >= .7 && t < .78) vial = ramp(.7, .78);
        }
        return SizedBox(
          key: _boxKey,
          width: vw,
          height: vw * .9,
          child: Stack(clipBehavior: Clip.none, children: [
            CarvedBox(width: vw, lidOpen: open.clamp(0.0, 1.0), glow: glow),
            if (vial != null)
              Positioned(
                left: vw * .2,
                width: vw * .6,
                top: vw * (.3 - .3 * vial),
                child: HerbVial(size: vw * .6),
              ),
          ]),
        );
    }
  }

  List<Widget> _borschtLayers(double vw, double cellH) {
    final t = _fx.value;
    double ramp(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
    final burst = 1 - ramp(0, .25);
    final appear = ramp(.1, .3);
    final fade = 1 - ramp(.8, 1.0);
    return [
      Positioned(
        left: 0,
        right: 0,
        top: -vw * 1.5,
        height: vw * 1.7,
        child: IgnorePointer(
          child: Opacity(
            opacity: (1 - ramp(.85, 1.0)),
            child: CustomPaint(
              painter: _SteamPainter(t * 3 % 1, 1.2 + burst * 1.6, vw * .4),
            ),
          ),
        ),
      ),
      Positioned(
        bottom: cellH * .35,
        child: IgnorePointer(
          child: Opacity(
            opacity: appear * fade,
            child: Transform.scale(
              scale: .3 + .7 * Curves.easeOutBack.transform(appear),
              child: Image.asset(IngredientImage.assetOf('borscht'),
                  width: vw * .95, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    ];
  }
}

class _SteamPainter extends CustomPainter {
  _SteamPainter(this.t, this.strength, this.unit);
  final double t;
  final double strength;
  final double unit;

  @override
  void paint(Canvas canvas, Size size) {
    paintSteamPuffs(canvas, Offset(size.width / 2, size.height), unit, t, 9,
        strength: strength);
  }

  @override
  bool shouldRepaint(_SteamPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.strength != strength;
}

class _Bit {
  const _Bit(this.x, this.y, this.kind, this.color, this.angle);
  final double x;
  final double y;
  final int kind; // 0 leaf, 1 needle, 2 chunk
  final Color color;
  final double angle;
}

/// The herbs on the board. They start as a few big pieces; each stroke leaves
/// more and smaller ones, and the bits jump a little right after a stroke.
class ChopBitsPainter extends CustomPainter {
  ChopBitsPainter({
    required this.strokes,
    required this.needed,
    required this.jump,
    this.compact = false,
  });

  final int strokes;
  final int needed;

  /// 0..1 while the bits hop after a stroke; 0 when still.
  final double jump;

  /// A small heap in the middle (the chopped pile).
  final bool compact;

  static const List<Color> _colors = [
    Color(0xFF4F8A2E),
    Color(0xFF6BA83A),
    Color(0xFF3C6B26),
    Color(0xFF8DBB4A),
    Color(0xFFE3C23A),
    Color(0xFFD99A1E),
    Color(0xFFC9A66B),
  ];

  static final List<_Bit> _bits = () {
    final r = math.Random(9);
    return [
      for (var i = 0; i < 48; i++)
        _Bit(
          .22 + r.nextDouble() * .56,
          .22 + r.nextDouble() * .56,
          // Thyme and marjoram leaves, rosemary needles, ginger and turmeric.
          i % 7 == 6 ? 2 : (i % 3 == 1 ? 1 : 0),
          _colors[r.nextInt(_colors.length)],
          r.nextDouble() * math.pi,
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final f = (strokes / needed).clamp(0.0, 1.0);
    final count = (5 + (_bits.length - 5) * f).round();
    final unit = s.shortestSide * (compact ? .14 : .24) * (1 - .62 * f);
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final b = _bits[i];
      var x = b.x, y = b.y;
      if (compact) {
        x = .5 + (x - .5) * .6;
        y = .55 + (y - .5) * .5;
      }
      // Bits hop: each at its own height.
      final hop = jump > 0 && jump < 1
          ? math.sin(jump * math.pi) * s.height * .18 * (1 + (i % 4) * .4)
          : 0.0;
      canvas.save();
      canvas.translate(x * s.width, y * s.height - hop);
      canvas.rotate(b.angle);
      paint.color = b.color;
      switch (b.kind) {
        case 1:
          canvas.drawLine(Offset(-unit * .7, 0), Offset(unit * .7, 0),
              paint
                ..strokeWidth = math.max(1.2, unit * .16)
                ..strokeCap = StrokeCap.round);
          break;
        case 2:
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(
                      center: Offset.zero, width: unit * .8, height: unit * .55),
                  Radius.circular(unit * .15)),
              paint);
          break;
        default:
          canvas.drawOval(
              Rect.fromCenter(
                  center: Offset.zero, width: unit * 1.0, height: unit * .55),
              paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ChopBitsPainter oldDelegate) =>
      oldDelegate.strokes != strokes ||
      oldDelegate.jump != jump ||
      oldDelegate.compact != compact ||
      oldDelegate.needed != needed;
}
