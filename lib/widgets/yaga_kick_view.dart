import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../data/wizard_road_config.dart' show BabaCfg, Pt, YagaKickCfg;
import '../game/kick_plan.dart';
import 'hut_inside_effects.dart' show coverPoint;
import 'placeholder_asset.dart';
import 'tr_text.dart';

/// Lets the screen run the two parts of the outcome one after the other.
class YagaKickController {
  _YagaKickViewState? _state;

  /// Baba Yaga walks in from the left edge. Waits for the hut to be fully
  /// shown first. Completes when she has stopped. Runs once.
  Future<void> walkIn() => _state?._walkIn() ?? Future<void>.value();

  /// The kick: lean and lunge, thump, jolt, BONK, tumble. Runs once and
  /// completes when the picture has left the screen.
  Future<void> kick() => _state?._kick() ?? Future<void>.value();

  /// Where Baba Yaga's head is, as fractions of the view (x, y in 0..1), for
  /// placing her speech bubble. Null before the first build.
  Offset? get headFraction => _state?._headFraction;
}

/// The Yaga outcome picture: the hut fades in, Baba Yaga walks in, and at the
/// end she kicks the apprentice out in cartoon style. No sparkles, no
/// lightning, no glow.
///
/// Every number comes from [config] and [timeline]. Pictures that fail to
/// load become a labelled [PlaceholderWidget] at the same spot and size. The
/// view never takes taps.
class YagaKickView extends StatefulWidget {
  const YagaKickView({
    super.key,
    required this.config,
    required this.timeline,
    required this.bonkText,
    this.controller,
    this.onThump,
  });

  final YagaKickCfg config;
  final KickTimeline timeline;

  /// English source of the burst word; translated on the fly.
  final String bonkText;
  final YagaKickController? controller;

  /// The thump segment begins (the screen plays the stomp and cuts it).
  final VoidCallback? onThump;

  @override
  State<YagaKickView> createState() => _YagaKickViewState();
}

class _YagaKickViewState extends State<YagaKickView>
    with TickerProviderStateMixin {
  late final AnimationController _fade;
  late final AnimationController _walk;
  late final AnimationController _kickClock;

  bool _walkStarted = false;
  bool _kickStarted = false;
  bool _thumped = false;
  Offset? _headFraction;

  YagaKickCfg get _cfg => widget.config;
  BabaCfg get _baba => _cfg.baba;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _fade = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _cfg.fadeMs),
    )..forward();
    _walk = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _baba.walkMs),
    );
    _kickClock = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: math.max(1, widget.timeline.totalMs)),
    )..addListener(_onKickTick);
  }

  @override
  void didUpdateWidget(YagaKickView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._state = null;
      widget.controller?._state = this;
    }
  }

  @override
  void dispose() {
    widget.controller?._state = null;
    _fade.dispose();
    _walk.dispose();
    _kickClock.dispose();
    super.dispose();
  }

  Future<void> _walkIn() async {
    if (_walkStarted) return;
    _walkStarted = true;
    if (!_fade.isCompleted) await _fade.forward();
    if (!mounted) return;
    await _walk.forward();
  }

  Future<void> _kick() async {
    if (_kickStarted) return;
    _kickStarted = true;
    if (!mounted) return;
    await _kickClock.forward();
  }

  void _onKickTick() {
    final ms = _kickClock.value * widget.timeline.totalMs;
    if (!_thumped && ms >= widget.timeline.thump.startMs) {
      _thumped = true;
      widget.onThump?.call();
    }
  }

  double get _ms => _kickClock.value * widget.timeline.totalMs;

  static String _name(String path) => path.split('/').last;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        return AnimatedBuilder(
          animation: Listenable.merge([_fade, _walk, _kickClock]),
          builder: (context, _) => _scene(size),
        );
      }),
    );
  }

  Widget _scene(Size size) {
    final tl = widget.timeline;
    final ms = _ms;
    final unit = math.max(size.height, size.width / _cfg.imageAspect);

    // Jolt of the whole picture.
    final jolt = joltOffset(
      (ms - tl.jolt.startMs).floor(),
      tl.jolt.durationMs,
      _cfg.joltPx,
      tl.joltSeed,
    );

    var picture = Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.hardEdge,
      children: [
        Image.asset(
          _cfg.backdrop,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          errorBuilder: (context, error, stack) => PlaceholderWidget(
            label: _name(_cfg.backdrop),
            color: const Color(0xFF3A2A16),
          ),
        ),
        _babaWidget(size, unit, ms),
        if (ms >= tl.bonk.startMs && ms < tl.bonk.endMs) _bonk(size, unit, ms),
      ],
    );

    Widget out = Transform.translate(offset: jolt, child: picture);

    // Tumble: the whole picture turns and leaves to the right.
    if (ms > tl.tumble.startMs) {
      final q = Curves.easeIn
          .transform(((ms - tl.tumble.startMs) / tl.tumble.durationMs).clamp(0.0, 1.0));
      final travel = 1.2 * size.width + 0.6 * size.height;
      out = Transform.translate(
        offset: Offset(travel * q, size.height * 0.1 * q),
        child: Transform.rotate(angle: 0.5 * q, child: out),
      );
    }
    return Opacity(opacity: _fade.value, child: out);
  }

  Widget _babaWidget(Size size, double unit, double ms) {
    final b = _baba;
    final tl = widget.timeline;
    final h = b.heightFraction * unit;
    final walkP = _walk.value;
    final x = b.startX + (b.stopX - b.startX) * walkP;
    // Small bounce with every step, never more than the config allows.
    final bounce = walkP > 0 && walkP < 1
        ? math.sin(walkP * b.steps * math.pi).abs() * b.bounce * h
        : 0.0;
    final foot = coverPoint(size, _cfg.imageAspect, Alignment.center, Pt(x, b.y));

    // Lean forward and lunge during the tilt, then hold the pose.
    final tiltP = Curves.easeOut.transform(
        ((ms - tl.tilt.startMs) / tl.tilt.durationMs).clamp(0.0, 1.0));
    final dir = b.flipX ? -1.0 : 1.0;
    final lunge = dir * unit * 0.05 * tiltP;
    final angle = dir * 0.3 * tiltP;

    _headFraction = Offset(
      ((foot.dx + lunge) / size.width).clamp(0.0, 1.0),
      ((foot.dy - bounce - h * 0.85) / size.height).clamp(0.0, 1.0),
    );

    final picture = Image.asset(
      b.image,
      fit: BoxFit.fitHeight,
      errorBuilder: (context, error, stack) => PlaceholderWidget(
        label: _name(b.image),
        color: const Color(0xFF8A2F2F),
        width: h * 0.55,
        height: h,
      ),
    );
    return Positioned(
      left: foot.dx + lunge,
      top: foot.dy - bounce,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -1),
        child: Transform.rotate(
          angle: angle,
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: h,
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(b.flipX ? -1 : 1, 1, 1),
              child: picture,
            ),
          ),
        ),
      ),
    );
  }

  /// "BONK!" in thick cartoon letters with spinning flat stars around it.
  Widget _bonk(Size size, double unit, double ms) {
    final seg = widget.timeline.bonk;
    final q = ((ms - seg.startMs) / seg.durationMs).clamp(0.0, 1.0);
    final pop = Curves.easeOutBack.transform(math.min(1.0, q * 3));
    final fade = q > 0.8 ? (1 - q) / 0.2 : 1.0;
    final fontSize = unit * 0.16;
    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      letterSpacing: 2,
    );
    return Positioned.fill(
      child: Opacity(
        opacity: fade.clamp(0.0, 1.0),
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: size,
              painter: _StarsPainter(
                count: widget.timeline.starCount,
                progress: q,
                unit: unit,
              ),
            ),
            Transform.scale(
              scale: pop,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    widget.bonkText,
                    style: base.copyWith(
                      foreground: Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = fontSize * 0.14
                        ..strokeJoin = StrokeJoin.round
                        ..color = const Color(0xFF20110A),
                    ),
                  ),
                  Text(
                    widget.bonkText,
                    style: base.copyWith(color: const Color(0xFFFFD84A)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Flat five-pointed cartoon stars flying out of the middle and spinning.
class _StarsPainter extends CustomPainter {
  const _StarsPainter({
    required this.count,
    required this.progress,
    required this.unit,
  });

  final int count;
  final double progress;
  final double unit;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final fill = Paint()..color = const Color(0xFFFFD84A);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 0.006
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF20110A);
    for (var i = 0; i < count; i++) {
      final a = 2 * math.pi * i / count + 0.3;
      final dist = unit * (0.12 + 0.22 * Curves.easeOut.transform(progress));
      final p = c + Offset(math.cos(a), math.sin(a)) * dist;
      final r = unit * (0.03 + 0.012 * (i % 3));
      final path = _star(p, r, progress * math.pi * 4 * (i.isEven ? 1 : -1));
      canvas.drawPath(path, fill);
      canvas.drawPath(path, edge);
    }
  }

  Path _star(Offset c, double r, double spin) {
    final path = Path();
    for (var k = 0; k < 10; k++) {
      final rad = k.isEven ? r : r * 0.45;
      final a = spin + k * math.pi / 5 - math.pi / 2;
      final pt = c + Offset(math.cos(a), math.sin(a)) * rad;
      k == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(_StarsPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.count != count ||
      oldDelegate.unit != unit;
}
