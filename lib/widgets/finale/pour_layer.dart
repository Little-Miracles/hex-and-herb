import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;

import '../../game/finale/pour_game.dart';

/// Pouring the elixir at the crossroads (25 Nov): three glasses on the
/// stump — the Water Spirit's, the Leshy's and the Dragon's — a jug over the
/// glass being poured, a golden line on every glass, then a pepper pot over
/// the Dragon's glass. Hold anywhere to pour, let go at the line; tap the
/// pepper pot to shake it. The goblets, the jug and the pepper pot are the
/// author's pictures (Canva, 25 Nov); everything is sized from the screen
/// (rubber). The rules live in [PourGame]; lines are the screen's.
class PourLayer extends StatefulWidget {
  const PourLayer({super.key, required this.game, this.gone = const <int>{}});

  final PourGame game;

  /// Glasses that already flew to their owners (26 Nov): not drawn here.
  final Set<int> gone;

  static const Key holdKey = Key('pour_hold');
  static const Key pepperKey = Key('pour_pepper');
  static Key glassKey(int i) => Key('pour_glass_$i');

  /// The glasses, left to right (the owners of the three goblets).
  static const List<String> goblets = _PourLayerState.goblets;

  /// Where glass [i] of [n] stands on a screen of [s]: bottom centre and size.
  /// The glasses with the jug over them and the pepper pot (2 Dec: the
  /// bubbles keep off it, they go up to the sky instead).
  static Rect playArea(Size s, int n) {
    final first = glassBox(s, 0, n);
    final last = glassBox(s, n - 1, n);
    final h = first.size.height;
    return Rect.fromLTRB(
      first.foot.dx - first.size.width * 0.75 - h * 0.25,
      first.foot.dy - h * 1.5,
      last.foot.dx + last.size.width * 0.5 + h * 0.25,
      first.foot.dy,
    );
  }

  static ({Offset foot, Size size}) glassBox(Size s, int i, int n) =>
      _PourLayerState.glassBox(s, i, n);

  @override
  State<PourLayer> createState() => _PourLayerState();
}

class _PourLayerState extends State<PourLayer> with TickerProviderStateMixin {
  late final Ticker _ticker;
  late final AnimationController _splash; // drops over the spilled glass
  late final AnimationController _shakeAnim; // the pot wiggles, grains fall
  Duration _last = Duration.zero;
  bool _held = false;
  int _splashGlass = 0;

  static const Color elixir = Color(0xFF1FA86F);
  static const Color gold = Color(0xFFFFD36B);

  @override
  void initState() {
    super.initState();
    _splash = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 650));
    _shakeAnim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 450));
    _ticker = createTicker(_onTick)..start();
    widget.game.addListener(_changed);
  }

  @override
  void dispose() {
    widget.game.removeListener(_changed);
    _ticker.dispose();
    _splash.dispose();
    _shakeAnim.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final g = widget.game;
    final before = g.spills;
    final glass = g.glass;
    g.tick(dt, held: _held && g.stage == PourStage.pouring);
    if (g.spills != before) {
      _splashGlass = glass;
      _splash.forward(from: 0);
      _held = false;
    }
    if (g.done) _ticker.stop();
  }

  /// The glasses, left to right: the Water Spirit's, the Leshy's, the
  /// Dragon's (the last one jumps and gets the pepper).
  static const List<String> goblets = ['vodyanoy', 'leshy', 'dragon'];

  /// Where the elixir is in each picture (fractions of its height): the top
  /// of a full glass and the bottom of the bowl.
  static const Map<String, (double, double)> bowls = {
    'vodyanoy': (0.152, 0.488),
    'leshy': (0.125, 0.383),
    'dragon': (0.126, 0.384),
    'apprentice': (0.129, 0.393),
  };

  static const String _dir = 'assets/images/finale/brew';
  static const double _aspect = 294 / 640; // the goblet pictures

  /// Where glass [i] stands: its bottom centre and its size.
  static ({Offset foot, Size size}) glassBox(Size s, int i, int n) {
    final h = s.shortestSide * 0.34;
    final w = h * _aspect;
    final gap = w * 1.25;
    final x = s.width / 2 + (i - (n - 1) / 2) * gap;
    return (foot: Offset(x, s.height * 0.9), size: Size(w, h));
  }

  /// The y of the elixir in glass [i] at [level] (0..1 of a full glass).
  static double levelY(({Offset foot, Size size}) b, String id, double level) {
    final (top, bottom) = bowls[id]!;
    final yTop = b.foot.dy - b.size.height + b.size.height * top;
    final yBot = b.foot.dy - b.size.height + b.size.height * bottom;
    return yBot - (yBot - yTop) * level.clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      final g = widget.game;
      final n = g.glasses;
      final pepper = g.stage == PourStage.pepper;
      final boxes = [for (var i = 0; i < n; i++) glassBox(size, i, n)];
      final dg = boxes[g.dragonGlass];
      final potSide = dg.size.height * 0.42;
      final potCentre = Offset(dg.foot.dx + dg.size.width * 0.15,
          dg.foot.dy - dg.size.height - potSide * 0.55);
      return Stack(clipBehavior: Clip.none, children: [
        // Hold anywhere to pour.
        if (g.stage == PourStage.pouring)
          Positioned.fill(
            child: Listener(
              key: PourLayer.holdKey,
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => _held = true,
              onPointerUp: (_) => _held = false,
              onPointerCancel: (_) => _held = false,
              child: const SizedBox.expand(),
            ),
          ),
        for (var i = 0; i < n; i++)
          if (!widget.gone.contains(i)) _goblet(boxes[i], i),
        // The golden lines and the stream.
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _PourPainter(
                game: g,
                boxes: boxes,
                ids: goblets,
                splash: _splash,
                splashGlass: _splashGlass,
                held: _held,
              ),
            ),
          ),
        ),
        if (g.stage == PourStage.pouring) _jug(boxes[g.glass], g.glass),
        if (pepper)
          Positioned(
            left: potCentre.dx - potSide / 2,
            top: potCentre.dy - potSide / 2,
            width: potSide,
            height: potSide * 1.6,
            child: GestureDetector(
              key: PourLayer.pepperKey,
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) {
                g.shake();
                _shakeAnim.forward(from: 0);
              },
              child: AnimatedBuilder(
                animation: _shakeAnim,
                builder: (_, __) {
                  final t = _shakeAnim.value;
                  final wiggle = math.sin(t * math.pi * 4) * (1 - t) * 0.35;
                  return Stack(clipBehavior: Clip.none, children: [
                    Positioned(
                      left: 0,
                      top: 0,
                      width: potSide,
                      height: potSide,
                      child: Transform.rotate(
                        angle: math.pi * 0.85 + wiggle,
                        child: Image.asset('$_dir/dragon_pepper_pot.webp',
                            fit: BoxFit.contain),
                      ),
                    ),
                    Positioned.fill(
                      child: CustomPaint(
                        painter:
                            _PepperPainter(t: t, shook: g.shook, of: g.shakes),
                      ),
                    ),
                  ]);
                },
              ),
            ),
          ),
      ]);
    });
  }

  /// One goblet: the empty picture, and the full one shown from the elixir
  /// level down (so the elixir follows the shape of the bowl).
  Widget _goblet(({Offset foot, Size size}) b, int i) {
    final id = goblets[i];
    final g = widget.game;
    final r = Rect.fromLTWH(b.foot.dx - b.size.width / 2,
        b.foot.dy - b.size.height, b.size.width, b.size.height);
    return Positioned.fromRect(
      key: PourLayer.glassKey(i),
      rect: r,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: g,
          builder: (_, __) {
            final y = levelY(b, id, g.level(i)) - r.top;
            return Stack(fit: StackFit.expand, children: [
              Image.asset('$_dir/goblet_${id}_empty.webp', fit: BoxFit.fill),
              if (g.level(i) > 0)
                ClipRect(
                  clipper: _FromY(y),
                  child: Image.asset('$_dir/goblet_${id}_full.webp',
                      fit: BoxFit.fill),
                ),
            ]);
          },
        ),
      ),
    );
  }

  /// The copper jug over the glass being poured, tipped while held.
  Widget _jug(({Offset foot, Size size}) b, int i) {
    final h = b.size.height * 0.62;
    final w = h * 448 / 640;
    final centre = Offset(
        b.foot.dx - b.size.width * 0.75, b.foot.dy - b.size.height * 1.12);
    return Positioned(
      left: centre.dx - w / 2,
      top: centre.dy - h / 2,
      width: w,
      height: h,
      child: IgnorePointer(
        child: AnimatedRotation(
          turns: _held ? 0.2 : 0.04,
          duration: const Duration(milliseconds: 250),
          // The picture's spout is on the left: mirrored, it pours right,
          // into the glass (25 Nov: it poured from the handle).
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(-1, 1, 1),
            child: Image.asset('$_dir/elixir_jug.webp', fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}

/// Shows a child from [y] (in its own box) down.
class _FromY extends CustomClipper<Rect> {
  _FromY(this.y);
  final double y;
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, y.clamp(0.0, size.height), size.width, size.height);
  @override
  bool shouldReclip(_FromY old) => old.y != y;
}

class _PourPainter extends CustomPainter {
  _PourPainter({
    required this.game,
    required this.boxes,
    required this.ids,
    required this.splash,
    required this.splashGlass,
    required this.held,
  }) : super(repaint: Listenable.merge([game, splash]));

  final PourGame game;
  final List<({Offset foot, Size size})> boxes;
  final List<String> ids;
  final Animation<double> splash;
  final int splashGlass;
  final bool held;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = boxes.first.size.width * 0.035;
    for (var i = 0; i < boxes.length; i++) {
      final b = boxes[i];
      final active = game.stage == PourStage.pouring && i == game.glass;
      if (!active) continue;
      // The golden line where to stop.
      final y = _PourLayerState.levelY(b, ids[i], game.lineOf(i));
      final half = b.size.width * 0.5;
      canvas.drawLine(
          Offset(b.foot.dx - half, y),
          Offset(b.foot.dx + half, y),
          Paint()
            ..color = _PourLayerState.gold
            ..strokeWidth = stroke * 1.2
            ..strokeCap = StrokeCap.round
            ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3));
    }
    // The stream from the jug's spout into the glass.
    if (game.stage == PourStage.pouring && held) {
      final b = boxes[game.glass];
      final spout = Offset(
          b.foot.dx - b.size.width * 0.12, b.foot.dy - b.size.height * 1.02);
      final into = Offset(b.foot.dx,
          _PourLayerState.levelY(b, ids[game.glass], game.level(game.glass)));
      canvas.drawLine(
          spout,
          into,
          Paint()
            ..color = _PourLayerState.elixir
            ..strokeWidth = stroke * 1.8
            ..strokeCap = StrokeCap.round);
    }
    // Spilled: drops fly out of the glass and fall.
    final t = splash.value;
    if (t > 0 && t < 1) {
      final b = boxes[splashGlass];
      final o = b.foot - Offset(0, b.size.height * 0.95);
      final p = Paint()..color = _PourLayerState.elixir.withOpacity(1 - t);
      for (var k = 0; k < 9; k++) {
        final a = -math.pi / 2 + (k - 4) * 0.32;
        final r = b.size.width * (0.3 + 1.1 * t);
        final d = o +
            Offset(
                math.cos(a) * r, math.sin(a) * r + b.size.height * 0.8 * t * t);
        canvas.drawCircle(d, stroke * 1.6, p);
      }
    }
  }

  @override
  bool shouldRepaint(_PourPainter old) => true;
}

class _PepperPainter extends CustomPainter {
  _PepperPainter({required this.t, required this.shook, required this.of});
  final double t;
  final int shook, of;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    // Grains while it shakes, from the holes down into the glass.
    if (t > 0 && t < 1) {
      final p = Paint()..color = const Color(0xFFB02A1A);
      for (var k = 0; k < 9; k++) {
        canvas.drawCircle(
            Offset(w * 0.45 + (k - 4) * w * 0.04,
                w * 0.85 + t * w * 0.6 + (k % 3) * w * 0.05),
            w * 0.025,
            p);
      }
    }
    // The count: dots under the pot.
    for (var k = 0; k < of; k++) {
      final c =
          Offset(w / 2 + (k - (of - 1) / 2) * w * 0.22, size.height - w * 0.06);
      canvas.drawCircle(
          c,
          w * 0.07,
          Paint()
            ..color =
                k < shook ? const Color(0xFFFFD36B) : const Color(0x80E6E6F0));
    }
  }

  @override
  bool shouldRepaint(_PepperPainter old) => old.t != t || old.shook != shook;
}
