import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/finale/brew_game.dart';
import '../ingredient_image.dart';

/// What the bench by the cauldron offers now.
enum BenchMode { none, water, herbs, pouch }

/// The things by the cauldron (25 Nov, the author's way instead of the
/// satchel strip):
/// - [BenchMode.water]: the Water Spirit's spring bottle. Drag it over the
///   cauldron, a ring shows; turn the bottle along the ring and a big drop
///   of water falls in.
/// - [BenchMode.herbs]: Baba Yaga's pot, the same way; the cork pops and
///   her six herbs fall in one by one ([BrewGame.dropBase]).
/// - [BenchMode.pouch]: the Wizard's starry pouch. Tap it: it opens and
///   shows a lemon, honey, the starlight vial and three crystals. Drag the
///   lemon, the honey and the vial into the cauldron; a crystal is refused
///   ([onRefuse]) and goes back. With all three in, [BrewGame.dropPart].
/// Everything is sized from the cauldron and the screen (rubber).
class BrewBench extends StatefulWidget {
  const BrewBench({
    super.key,
    required this.mode,
    required this.brew,
    required this.cauldron,
    this.onWaterDone,
    this.onRefuse,
    this.onPouchItem,
    this.onMiss,
  });

  /// The pot or the bottle was let go away from the cauldron (it goes back;
  /// 27 Nov: a miss costs a point — the target is shown, so it is fair).
  final VoidCallback? onMiss;

  static const Key targetKey = ValueKey('brew_bench_target');

  final BenchMode mode;
  final BrewGame brew;

  /// The cauldron on screen (the Stack this sits in).
  final Rect cauldron;

  final VoidCallback? onWaterDone;

  /// A crystal was dragged to the cauldron: not now.
  final VoidCallback? onRefuse;

  /// One of the Wizard's things went in ([id]).
  final void Function(String id)? onPouchItem;

  static const String bottle =
      'assets/images/finale/brew/vodyanoy_water_bottle.webp';
  static const String potOpen =
      'assets/images/finale/brew/herbal_pot_open.webp';
  static const String potCork =
      'assets/images/finale/brew/herbal_pot_cork.webp';
  static const String pouchClosed = 'assets/images/finale/stone_pouch.webp';
  static const String pouchOpen =
      'assets/images/finale/brew/wizard_pouch_open.webp';
  static const String dipper = 'assets/images/finale/brew/honey_dipper.webp';
  static const String vial = 'assets/images/finale/magician_part.webp';

  static const List<String> herbs = [
    'aloe_leaf_whole',
    'ginger',
    'turmeric',
    'thyme',
    'marjoram',
    'rosemary',
  ];

  /// What lies in the open pouch: the three needed things and the crystals.
  static const List<String> pouchNeeded = ['lemon', 'honey', 'starlight'];
  static const Map<String, String> crystals = {
    'rock_crystal': 'assets/images/finale/stone_rock_crystal.webp',
    'moonstone': 'assets/images/finale/stone_moonstone.webp',
    'labradorite': 'assets/images/finale/stone_labradorite.webp',
  };

  static const Key bottleKey = Key('bench_bottle');
  static const Key potKey = Key('bench_pot');
  static const Key pouchKey = Key('bench_pouch');
  static const Key ringKey = Key('bench_ring');
  static Key pouchItemKey(String id) => Key('bench_item_$id');

  @override
  State<BrewBench> createState() => _BrewBenchState();
}

/// Where a vessel is in its little story.
enum _Vessel { home, dragging, tipping, pouring, gone }

class _BrewBenchState extends State<BrewBench> with TickerProviderStateMixin {
  // The bottle or the pot.
  _Vessel _vessel = _Vessel.home;
  Offset? _dragAt; // centre while dragged
  double _tilt = 0; // degrees turned so far (0..100)
  double? _lastAngle; // radians, while the finger goes round the ring
  late final AnimationController _fall; // drop or herbs falling, cork flying
  late final AnimationController _ring; // the ring's arrow swings

  // The pouch.
  bool _pouchOpen = false;
  final Set<String> _given = <String>{};
  String? _dragItem;
  Offset? _itemAt;
  String? _splash; // the thing falling in now
  late final AnimationController _splashAnim;

  @override
  void initState() {
    super.initState();
    _fall = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1800));
    _ring = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1400))
      ..repeat(reverse: true);
    _splashAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
  }

  @override
  void didUpdateWidget(BrewBench old) {
    super.didUpdateWidget(old);
    if (old.mode != widget.mode) {
      _vessel = _Vessel.home;
      _tilt = 0;
      _lastAngle = null;
      _dragAt = null;
      _fall.reset();
    }
  }

  @override
  void dispose() {
    _fall.dispose();
    _ring.dispose();
    _splashAnim.dispose();
    super.dispose();
  }

  Rect get _c => widget.cauldron;

  /// The drop zone: the whole cauldron and a margin around it.
  Rect get _zone => _c.inflate(_c.width * 0.3);

  double get _vesselH => _c.height * 1.05;

  /// Where the vessel waits: on the ground left of the cauldron.
  Offset get _home =>
      Offset(_c.left - _vesselH * 0.55, _c.bottom - _vesselH * 0.5);

  /// Where it hangs over the cauldron while it is turned.
  Offset get _over => Offset(_c.center.dx, _c.top - _vesselH * 0.55);

  double get _ringR => _vesselH * 0.85;

  // ── The vessel ────────────────────────────────────────────────────────────

  void _vesselDown(PointerDownEvent e) {
    if (_vessel != _Vessel.home) return;
    setState(() {
      _vessel = _Vessel.dragging;
      _dragAt = e.localPosition + _homeTopLeft;
    });
  }

  Offset get _homeTopLeft => _home - Offset(_vesselH * 0.4, _vesselH / 2);

  void _vesselMove(PointerMoveEvent e) {
    if (_vessel != _Vessel.dragging) return;
    setState(() => _dragAt = (_dragAt ?? _home) + e.delta);
  }

  void _vesselUp() {
    if (_vessel != _Vessel.dragging) return;
    final at = _dragAt ?? _home;
    final hit = _zone.contains(at);
    setState(() {
      _dragAt = null;
      _vessel = hit ? _Vessel.tipping : _Vessel.home;
    });
    // Let go far from its shelf but not over the cauldron: a miss. A short
    // touch that hardly moved it is not a miss.
    if (!hit && (at - _home).distance > _vesselH * 0.6) widget.onMiss?.call();
  }

  void _ringDown(PointerDownEvent e) {
    _lastAngle = _angle(e.localPosition);
  }

  void _ringMove(PointerMoveEvent e) {
    if (_vessel != _Vessel.tipping) return;
    final a = _angle(e.localPosition);
    final prev = _lastAngle;
    _lastAngle = a;
    if (prev == null) return;
    var d = a - prev;
    while (d > math.pi) {
      d -= 2 * math.pi;
    }
    while (d <= -math.pi) {
      d += 2 * math.pi;
    }
    if (d.abs() > math.pi / 2) return;
    setState(() => _tilt = (_tilt + d.abs() * 180 / math.pi).clamp(0, 100));
    if (_tilt >= 90) _pour();
  }

  /// The angle of [p] (in the ring's own box) around the ring's centre.
  double _angle(Offset p) {
    final v = p - Offset(_ringR * 1.25, _ringR * 1.25);
    return math.atan2(v.dy, v.dx);
  }

  void _pour() {
    if (_vessel != _Vessel.tipping) return;
    setState(() => _vessel = _Vessel.pouring);
    _fall.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() => _vessel = _Vessel.gone);
      if (widget.mode == BenchMode.water) {
        widget.onWaterDone?.call();
      } else if (widget.mode == BenchMode.herbs) {
        widget.brew.dropBase(true);
      }
    });
  }

  Widget _vesselArt() {
    if (widget.mode == BenchMode.water) {
      return Image.asset(BrewBench.bottle, fit: BoxFit.contain);
    }
    // The pot with its cork on, until it pours.
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fill(
          child: Image.asset(BrewBench.potOpen, fit: BoxFit.contain)),
      if (_vessel != _Vessel.pouring && _vessel != _Vessel.gone)
        Positioned(
          left: _vesselH * 0.18,
          top: -_vesselH * 0.02,
          width: _vesselH * 0.42,
          height: _vesselH * 0.22,
          child: Image.asset(BrewBench.potCork, fit: BoxFit.fill),
        ),
    ]);
  }

  List<Widget> _vesselLayer() {
    if (_vessel == _Vessel.gone) return const [];
    final h = _vesselH;
    final w = h * 0.8;
    final centre = switch (_vessel) {
      _Vessel.home => _home,
      _Vessel.dragging => _dragAt ?? _home,
      _ => _over,
    };
    final angle = (_vessel == _Vessel.tipping || _vessel == _Vessel.pouring)
        ? (_vessel == _Vessel.pouring ? 100 : _tilt) * math.pi / 180
        : 0.0;
    final key =
        widget.mode == BenchMode.water ? BrewBench.bottleKey : BrewBench.potKey;
    final out = <Widget>[];
    if (_vessel == _Vessel.dragging || _vessel == _Vessel.home) {
      // The target (27 Nov): a breathing golden ring over the cauldron and
      // an arrow bouncing down into it — bring the pot here. It burns
      // brighter while the pot is over it.
      final over = _vessel == _Vessel.dragging &&
          _zone.contains(_dragAt ?? _home);
      out.add(Positioned.fromRect(
        key: BrewBench.targetKey,
        rect: _zone.inflate(_c.width * 0.25),
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _ring,
            builder: (_, __) => CustomPaint(
              painter: _TargetPainter(
                zone: _zone.shift(-_zone.inflate(_c.width * 0.25).topLeft),
                t: Curves.easeInOut.transform(_ring.value),
                hot: over,
              ),
            ),
          ),
        ),
      ));
    }
    if (_vessel == _Vessel.tipping) {
      out.add(Positioned(
        left: _over.dx - _ringR * 1.25,
        top: _over.dy - _ringR * 1.25,
        width: _ringR * 2.5,
        height: _ringR * 2.5,
        child: Listener(
          key: BrewBench.ringKey,
          behavior: HitTestBehavior.opaque,
          onPointerDown: _ringDown,
          onPointerMove: _ringMove,
          onPointerUp: (_) => _lastAngle = null,
          child: AnimatedBuilder(
            animation: _ring,
            builder: (_, __) => CustomPaint(
              painter: _RingPainter(
                radius: _ringR,
                done: _tilt / 90,
                swing: _ring.value,
              ),
            ),
          ),
        ),
      ));
    }
    out.add(Positioned(
      left: centre.dx - w / 2,
      top: centre.dy - h / 2,
      width: w,
      height: h,
      child: IgnorePointer(
        ignoring: _vessel != _Vessel.home && _vessel != _Vessel.dragging,
        child: Listener(
          key: key,
          behavior: HitTestBehavior.opaque,
          onPointerDown: _vesselDown,
          onPointerMove: _vesselMove,
          onPointerUp: (_) => _vesselUp(),
          onPointerCancel: (_) => _vesselUp(),
          child: Transform.rotate(angle: angle, child: _vesselArt()),
        ),
      ),
    ));
    if (_vessel == _Vessel.pouring) out.add(_pouring());
    return out;
  }

  /// What falls out: one big drop of spring water, or the six herbs one by
  /// one (and the cork flies off).
  Widget _pouring() {
    final mouth = _over + Offset(_vesselH * 0.45, _vesselH * 0.05);
    final into = Offset(_c.center.dx, _c.top + _c.height * 0.25);
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _fall,
          builder: (_, __) {
            final t = _fall.value;
            final kids = <Widget>[];
            if (widget.mode == BenchMode.water) {
              final k = Curves.easeIn.transform((t / 0.7).clamp(0, 1));
              final p = Offset.lerp(mouth, into, k)!;
              final r = _c.width * 0.09;
              kids.add(Positioned(
                left: p.dx - r,
                top: p.dy - r * 1.3,
                width: r * 2,
                height: r * 2.6,
                child:
                    CustomPaint(painter: _DropPainter(splash: (t - 0.7) / 0.3)),
              ));
            } else {
              // The cork flies off up and to the side.
              final ck = (t / 0.35).clamp(0.0, 1.0);
              kids.add(Positioned(
                left: mouth.dx + ck * _vesselH * 0.6,
                top: mouth.dy -
                    _vesselH * 0.3 -
                    math.sin(ck * math.pi) * _vesselH * 0.5,
                width: _vesselH * 0.3,
                height: _vesselH * 0.3,
                child: Opacity(
                  opacity: 1 - ck,
                  child: Image.asset(BrewBench.potCork, fit: BoxFit.contain),
                ),
              ));
              final n = BrewBench.herbs.length;
              final s = _c.width * 0.28;
              for (var i = 0; i < n; i++) {
                final start = 0.15 + i * 0.12;
                final k = ((t - start) / 0.3).clamp(0.0, 1.0);
                if (k <= 0 || k >= 1) continue;
                final p = Offset.lerp(mouth, into, Curves.easeIn.transform(k))!;
                kids.add(Positioned(
                  left: p.dx - s / 2,
                  top: p.dy - s / 2,
                  width: s,
                  height: s,
                  child: Transform.rotate(
                    angle: k * 3,
                    child: IngredientImage(BrewBench.herbs[i], size: s),
                  ),
                ));
              }
            }
            return Stack(clipBehavior: Clip.none, children: kids);
          },
        ),
      ),
    );
  }

  // ── The pouch ─────────────────────────────────────────────────────────────

  Offset get _pouchHome =>
      Offset(_c.right + _vesselH * 0.55, _c.bottom - _vesselH * 0.45);

  /// The open pouch: a panel low in the middle of the screen.
  Rect _panel(Size size) {
    final w = math.min(size.width * 0.9, size.height * 0.55);
    final h = w * 0.62;
    return Rect.fromLTWH(
        (size.width - w) / 2, size.height - h - size.height * 0.03, w, h);
  }

  List<String> get _pouchItems => [
        for (final id in BrewBench.pouchNeeded)
          if (!_given.contains(id)) id,
        ...BrewBench.crystals.keys,
      ];

  Offset _itemHome(Size size, int i, int n) {
    final p = _panel(size);
    final row = i < 3 ? 0 : 1;
    final inRow = row == 0 ? math.min(3, n) : n - 3;
    final k = row == 0 ? i : i - 3;
    final gap = p.width * 0.22;
    return Offset(p.center.dx + (k - (inRow - 1) / 2) * gap,
        p.top + p.height * (row == 0 ? 0.42 : 0.72));
  }

  Widget _itemArt(String id, double s) {
    if (id == 'starlight') {
      return Image.asset(BrewBench.vial, fit: BoxFit.contain);
    }
    final crystal = BrewBench.crystals[id];
    if (crystal != null) return Image.asset(crystal, fit: BoxFit.contain);
    return IngredientImage(id, size: s);
  }

  void _itemUp(String id) {
    final at = _itemAt;
    setState(() {
      _dragItem = null;
      _itemAt = null;
    });
    if (at == null || !_zone.contains(at)) return;
    if (BrewBench.crystals.containsKey(id)) {
      widget.onRefuse?.call();
      return;
    }
    setState(() {
      _given.add(id);
      _splash = id;
    });
    widget.onPouchItem?.call(id);
    _splashAnim.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() => _splash = null);
      if (BrewBench.pouchNeeded.every(_given.contains)) {
        setState(() => _pouchOpen = false);
        widget.brew.dropPart(overSwirlCentre: true);
      }
    });
  }

  List<Widget> _pouchLayer(Size size) {
    final out = <Widget>[];
    final ph = _vesselH * 0.9;
    if (!_pouchOpen) {
      out.add(Positioned(
        left: _pouchHome.dx - ph / 2,
        top: _pouchHome.dy - ph / 2,
        width: ph,
        height: ph,
        child: GestureDetector(
          key: BrewBench.pouchKey,
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _pouchOpen = true),
          child: Image.asset(BrewBench.pouchClosed, fit: BoxFit.contain),
        ),
      ));
      return out;
    }
    final p = _panel(size);
    out.add(Positioned.fromRect(
      rect: p,
      child: IgnorePointer(
        child: Image.asset(BrewBench.pouchOpen, fit: BoxFit.contain),
      ),
    ));
    // The cauldron shows where to bring a thing.
    if (_dragItem != null) {
      out.add(Positioned.fromRect(
        rect: _zone,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                    color: const Color(0xFFFFD36B).withOpacity(0.45),
                    blurRadius: _c.width * 0.3),
              ],
            ),
          ),
        ),
      ));
    }
    final items = _pouchItems;
    final s = p.width * 0.17;
    for (var i = 0; i < items.length; i++) {
      final id = items[i];
      final home = _itemHome(size, i, items.length);
      final at = _dragItem == id ? (_itemAt ?? home) : home;
      out.add(Positioned(
        left: at.dx - s / 2,
        top: at.dy - s / 2,
        width: s,
        height: s,
        child: Listener(
          key: BrewBench.pouchItemKey(id),
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => setState(() {
            _dragItem = id;
            _itemAt = home;
          }),
          onPointerMove: (e) {
            if (_dragItem != id) return;
            setState(() => _itemAt = (_itemAt ?? home) + e.delta);
          },
          onPointerUp: (_) => _itemUp(id),
          onPointerCancel: (_) => setState(() {
            _dragItem = null;
            _itemAt = null;
          }),
          child: _itemArt(id, s),
        ),
      ));
    }
    if (_splash != null) {
      out.add(Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _splashAnim,
            builder: (_, __) {
              final t = _splashAnim.value;
              // The builder can run once more after the fall ended (25 Nov).
              final id = _splash;
              if (id == null) return const SizedBox.shrink();
              final top = Offset(_c.center.dx, _c.top - _c.height * 0.6);
              final into = Offset(_c.center.dx, _c.top + _c.height * 0.25);
              final sz = _c.width * 0.35;
              final Widget art;
              if (id == 'honey') {
                // The dipper drips over the cauldron.
                art = Image.asset(BrewBench.dipper, fit: BoxFit.contain);
                return Stack(children: [
                  Positioned(
                    left: top.dx - sz * 0.3,
                    top: top.dy - sz * 0.5 + t * sz * 0.2,
                    width: sz * 0.6,
                    height: sz * 1.4,
                    child: Opacity(
                        opacity: 1 - (t - 0.7).clamp(0, 0.3) / 0.3, child: art),
                  ),
                ]);
              }
              if (id == 'starlight') {
                final p = Offset.lerp(top, into, Curves.easeIn.transform(t))!;
                return Stack(children: [
                  Positioned(
                    left: p.dx - sz * 0.25,
                    top: p.dy - sz * 0.25,
                    width: sz * 0.5,
                    height: sz * 0.5,
                    child: const CustomPaint(painter: _StarDropPainter()),
                  ),
                ]);
              }
              final p = Offset.lerp(top, into, Curves.easeIn.transform(t))!;
              return Stack(children: [
                Positioned(
                  left: p.dx - sz / 2,
                  top: p.dy - sz / 2,
                  width: sz,
                  height: sz,
                  child: Opacity(
                      opacity: 1 - (t - 0.8).clamp(0, 0.2) / 0.2,
                      child: _itemArt(id, sz)),
                ),
              ]);
            },
          ),
        ),
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      return Stack(clipBehavior: Clip.none, children: [
        if (widget.mode == BenchMode.water || widget.mode == BenchMode.herbs)
          ..._vesselLayer(),
        if (widget.mode == BenchMode.pouch) ..._pouchLayer(size),
      ]);
    });
  }
}

/// The ring around the vessel over the cauldron: a dashed circle with a
/// curved arrow that swings to show "turn", and a gold arc of how far it is.
class _RingPainter extends CustomPainter {
  _RingPainter({required this.radius, required this.done, required this.swing});
  final double radius, done, swing;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final w = radius * 0.08;
    final dash = Paint()
      ..color = const Color(0xB3E6E6F0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.6;
    for (var i = 0; i < 36; i += 2) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: radius),
          i * math.pi / 18, math.pi / 18, false, dash);
    }
    final gold = Paint()
      ..color = const Color(0xFFFFD36B)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w;
    canvas.drawArc(Rect.fromCircle(center: c, radius: radius), -math.pi / 2,
        math.pi / 2 * done.clamp(0.0, 1.0), false, gold);
    // The arrow: a short arc from the top, swinging a little.
    final a0 = -math.pi / 2 + 0.15 + swing * 0.25;
    const len = 0.7;
    canvas.drawArc(Rect.fromCircle(center: c, radius: radius * 1.15), a0, len,
        false, gold..strokeWidth = w * 0.8);
    final tip =
        c + Offset(math.cos(a0 + len), math.sin(a0 + len)) * radius * 1.15;
    final dir = a0 + len + math.pi / 2;
    final head = Path()
      ..moveTo(
          tip.dx + math.cos(dir) * w * 2.2, tip.dy + math.sin(dir) * w * 2.2)
      ..lineTo(tip.dx + math.cos(dir + 2.4) * w * 2,
          tip.dy + math.sin(dir + 2.4) * w * 2)
      ..lineTo(tip.dx + math.cos(dir - 2.4) * w * 2,
          tip.dy + math.sin(dir - 2.4) * w * 2)
      ..close();
    canvas.drawPath(head, Paint()..color = const Color(0xFFFFD36B));
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.done != done || old.swing != swing;
}

/// A big glassy drop of spring water; [splash] (0..1) rings on landing.
class _DropPainter extends CustomPainter {
  _DropPainter({required this.splash});
  final double splash;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (splash <= 0) {
      final path = Path()
        ..moveTo(w / 2, 0)
        ..quadraticBezierTo(w, h * 0.6, w / 2, h)
        ..quadraticBezierTo(0, h * 0.6, w / 2, 0)
        ..close();
      canvas.drawPath(
          path,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE6FBFF), Color(0xFF5FC8E0), Color(0xFF1E7FA0)],
            ).createShader(Offset.zero & size));
      canvas.drawCircle(Offset(w * 0.38, h * 0.55), w * 0.1,
          Paint()..color = const Color(0xCCFFFFFF));
      return;
    }
    final t = splash.clamp(0.0, 1.0);
    final p = Paint()
      ..color = const Color(0xFF9EE6F5).withOpacity(1 - t)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.06;
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(w / 2, h * 0.85),
            width: w * (0.6 + 2 * t),
            height: w * (0.2 + 0.6 * t)),
        p);
  }

  @override
  bool shouldRepaint(_DropPainter old) => old.splash != splash;
}

/// One falling drop of starlight: a soft glowing star.
class _StarDropPainter extends CustomPainter {
  const _StarDropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = const RadialGradient(colors: [
            Color(0xFFFFFFFF),
            Color(0xFFFFE9A8),
            Color(0x00FFD36B),
          ]).createShader(Rect.fromCircle(center: c, radius: r)));
    final star = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final rr = i.isEven ? r * 0.55 : r * 0.22;
      final p = c + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    star.close();
    canvas.drawPath(star, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_StarDropPainter old) => false;
}


/// The pot's target over the cauldron: a dashed golden ring that breathes
/// and a small arrow that bounces down into it. Sizes are fractions of the
/// zone.
class _TargetPainter extends CustomPainter {
  _TargetPainter({required this.zone, required this.t, required this.hot});

  final Rect zone;
  final double t;
  final bool hot;

  @override
  void paint(Canvas canvas, Size size) {
    const gold = Color(0xFFFFD36B);
    final r = zone.shortestSide * 0.42;
    final c = zone.center;
    final a = hot ? 1.0 : 0.55 + 0.45 * t;
    canvas.drawCircle(
      c,
      r * 1.05,
      Paint()
        ..color = gold.withOpacity((hot ? 0.35 : 0.12) * a)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.25),
    );
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2, r * 0.06)
      ..strokeCap = StrokeCap.round
      ..color = gold.withOpacity(a);
    const dashes = 18;
    for (var i = 0; i < dashes; i++) {
      final start = (i / dashes) * 2 * math.pi + t * 0.4;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), start,
          (2 * math.pi / dashes) * 0.55, false, ring);
    }
    // The arrow above the ring, bouncing down.
    final ah = r * 0.45;
    final tip = Offset(c.dx, c.dy - r - ah * 0.15 - (1 - t) * ah * 0.5);
    final arrow = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - ah * 0.45, tip.dy - ah * 0.5)
      ..lineTo(tip.dx - ah * 0.16, tip.dy - ah * 0.5)
      ..lineTo(tip.dx - ah * 0.16, tip.dy - ah)
      ..lineTo(tip.dx + ah * 0.16, tip.dy - ah)
      ..lineTo(tip.dx + ah * 0.16, tip.dy - ah * 0.5)
      ..lineTo(tip.dx + ah * 0.45, tip.dy - ah * 0.5)
      ..close();
    canvas.drawShadow(arrow, Colors.black, 3, false);
    canvas.drawPath(arrow, Paint()..color = gold.withOpacity(a));
  }

  @override
  bool shouldRepaint(_TargetPainter old) =>
      old.t != t || old.hot != hot || old.zone != zone;
}
