import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../data/wizard_road_config.dart' show BabaCfg, Pt, YagaKickCfg;
import '../game/frame_cache.dart';
import '../game/kick_plan.dart';
import 'bam_burst.dart';
import 'hut_inside_effects.dart' show coverPoint;
import 'placeholder_asset.dart';

/// Lets the screen run the two parts of the outcome one after the other.
class YagaKickController {
  _YagaKickViewState? _state;

  /// The hut is fully shown, then Baba Yaga slides in from the left edge on
  /// the first swing frame. Completes when she has stopped. Runs once.
  Future<void> slideIn() => _state?._slideIn() ?? Future<void>.value();

  /// The hit: the swing frames, the BAM burst with the jolt, the tumble. Runs
  /// once and completes when the picture has left the screen.
  Future<void> kick() => _state?._kick() ?? Future<void>.value();

  /// Beside Baba Yaga's face, as fractions of the view (x, y in 0..1), for
  /// placing her speech bubble. Null before the first build.
  Offset? get headFraction => _state?._headFraction;
}

/// The Yaga outcome picture: the hut fades in, Baba Yaga slides in, and at
/// the end she hits the apprentice out with the wooden spoon, comic style.
///
/// Every number comes from [config] and [timeline]. Pictures that fail to
/// load become a labelled [PlaceholderWidget] at the same spot and size. The
/// view never takes taps.
class YagaKickView extends StatefulWidget {
  const YagaKickView({
    super.key,
    required this.config,
    required this.timeline,
    required this.bamText,
    this.controller,
    this.onHit,
  });

  final YagaKickCfg config;
  final KickTimeline timeline;

  /// English source of the burst word; translated on the fly.
  final String bamText;
  final YagaKickController? controller;

  /// The last swing frame is on screen (the screen plays the BAM sound).
  final VoidCallback? onHit;

  @override
  State<YagaKickView> createState() => _YagaKickViewState();
}

class _YagaKickViewState extends State<YagaKickView>
    with TickerProviderStateMixin {
  late final AnimationController _fade;
  late final AnimationController _slide;
  late final AnimationController _kickClock;

  bool _slideStarted = false;
  bool _kickStarted = false;
  bool _hit = false;
  bool _preloaded = false;
  Offset? _headFraction;

  YagaKickCfg get _cfg => widget.config;
  BabaCfg get _baba => _cfg.baba;

  late final List<String> _frames = numberedFrames(
      _baba.framesDir, _baba.framesPrefix, _baba.frameCount);

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _fade = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _cfg.fadeMs),
    )..forward();
    _slide = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _baba.slideMs),
    );
    _kickClock = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: math.max(1, widget.timeline.totalMs)),
    )..addListener(_onKickTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_preloaded) return;
    _preloaded = true;
    // Decode the frames while the hut fades in and she talks.
    preloadFrames(context, _frames);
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
    _slide.dispose();
    _kickClock.dispose();
    // 37 big frames; the next screen does not need them.
    evictFrames(_frames);
    super.dispose();
  }

  Future<void> _slideIn() async {
    if (_slideStarted) return;
    _slideStarted = true;
    if (!_fade.isCompleted) await _fade.forward();
    if (!mounted) return;
    await _slide.forward();
  }

  Future<void> _kick() async {
    if (_kickStarted) return;
    _kickStarted = true;
    if (!mounted) return;
    await _kickClock.forward();
  }

  void _onKickTick() {
    if (!_hit && _ms >= widget.timeline.bam.startMs) {
      _hit = true;
      widget.onHit?.call();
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
          animation: Listenable.merge([_fade, _slide, _kickClock]),
          builder: (context, _) => _scene(size),
        );
      }),
    );
  }

  Widget _scene(Size size) {
    final tl = widget.timeline;
    final ms = _ms;
    final unit = math.max(size.height, size.width / _cfg.imageAspect);

    // Jolt of the whole picture, starting with the hit.
    final jolt = joltOffset(
      (ms - tl.jolt.startMs).floor(),
      tl.jolt.durationMs,
      _cfg.joltPx,
      tl.joltSeed,
    );

    final baba = _babaGeometry(size, unit);
    final inBam = ms >= tl.bam.startMs && ms < tl.bam.endMs;
    final flashing = inBam &&
        tl.flashes.any((f) => ms >= f.startMs && ms < f.endMs);

    final picture = Stack(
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
        _babaWidget(baba, ms),
        if (ms >= tl.bam.startMs) _burst(baba, unit, ms),
        // Quick white flashes, like the lightning on the road.
        if (flashing)
          const Positioned.fill(
            child: ColoredBox(color: Color(0xCCFFFFFF)),
          ),
      ],
    );

    Widget out = Transform.translate(offset: jolt, child: picture);

    // Tumble: the whole picture turns and leaves to the right.
    if (ms > tl.tumble.startMs) {
      final q = Curves.easeIn.transform(
          ((ms - tl.tumble.startMs) / tl.tumble.durationMs).clamp(0.0, 1.0));
      final travel = 1.2 * size.width + 0.6 * size.height;
      out = Transform.translate(
        offset: Offset(travel * q, size.height * 0.1 * q),
        child: Transform.rotate(angle: 0.5 * q, child: out),
      );
    }
    return Opacity(opacity: _fade.value, child: out);
  }

  /// Where her frame stands: top-left corner and size on screen.
  ({Rect box, Offset foot}) _babaGeometry(Size size, double unit) {
    final b = _baba;
    final h = b.heightFraction * unit;
    final w = h * b.frameAspect;
    final x = b.startX +
        (b.stopX - b.startX) * Curves.easeOutCubic.transform(_slide.value);
    // Her feet stand on the floor line; the frame has a little room below.
    final foot = coverPoint(size, _cfg.imageAspect, Alignment.center, Pt(x, b.y));
    final left = foot.dx - w / 2;
    final top = foot.dy - h * b.footY;
    final box = Rect.fromLTWH(left, top, w, h);
    final face = Offset(
        box.left + box.width * b.faceAnchor.x, box.top + box.height * b.faceAnchor.y);
    _headFraction = Offset(
      (face.dx / size.width).clamp(0.0, 1.0),
      (face.dy / size.height).clamp(0.0, 1.0),
    );
    return (box: box, foot: foot);
  }

  Widget _babaWidget(({Rect box, Offset foot}) g, double ms) {
    final b = _baba;
    final index = swingFrameAt(
        (ms - widget.timeline.swing.startMs).floor(), b.fps, b.frameCount);
    final path = _frames[index];
    return Positioned.fromRect(
      rect: g.box,
      child: Image.asset(
        path,
        fit: BoxFit.fitHeight,
        gaplessPlayback: true,
        errorBuilder: (context, error, stack) => PlaceholderWidget(
          label: _name(path),
          color: const Color(0xFF8A2F2F),
          width: g.box.width,
          height: g.box.height,
        ),
      ),
    );
  }

  /// The BAM burst at the spoon head; it goes with the picture when it tumbles.
  Widget _burst(({Rect box, Offset foot}) g, double unit, double ms) {
    final tl = widget.timeline;
    final b = _baba;
    final at = Offset(g.box.left + g.box.width * b.bamAnchor.x,
        g.box.top + g.box.height * b.bamAnchor.y);
    final radius = _cfg.burstSize * unit;
    final box = radius * 2.6;
    var fade = 1.0;
    if (ms > tl.bam.endMs) {
      fade = (1 - (ms - tl.bam.endMs) / (tl.tumble.durationMs * 0.5))
          .clamp(0.0, 1.0);
    }
    return Positioned(
      left: at.dx - box / 2,
      top: at.dy - box / 2,
      width: box,
      height: box,
      child: Opacity(
        opacity: fade,
        child: BamBurst(
          text: widget.bamText,
          radius: radius,
          msSinceHit: (ms - tl.bam.startMs).floor(),
          popMs: tl.popMs,
          flickerMs: tl.bam.durationMs,
          rays: _cfg.rays,
          sparks: _cfg.sparks,
          seed: tl.burstSeed,
        ),
      ),
    );
  }
}
