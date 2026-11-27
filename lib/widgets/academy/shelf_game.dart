import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../data/academy_return_config.dart';
import '../../game/academy_cards.dart';
import '../cover_frames.dart';

const String kBookCoverImage = 'assets/images/academy/book_cover.webp';
const String kBookSpineImage = 'assets/images/academy/book_spine.webp';

/// Picture sizes (pixels) of the two book files: the proportions only.
const double _kCoverAspect = 695 / 900;
const double _kSpineAspect = 202 / 900;

/// What the book is doing.
enum BookMode { idle, dragging, returning, settling, placed }

/// The small game "the book onto its shelf": the hanging shelves bob up and
/// down, each empty place has a brass plate with a sign under it, the player
/// drags the book over a place (it turns into the spine) and drops it.
///
/// Everything is a fraction of the backdrop picture (same cover mapping as
/// the backdrop) or of the screen; nothing is a fixed pixel size.
class ShelfGame extends StatefulWidget {
  const ShelfGame({
    super.key,
    required this.config,
    required this.signs,
    required this.onDrop,
    this.enabled = true,
    this.pan,
    this.dragging,
  });

  /// The view of the picture (see [CoverMapper.pan]); the places, plates and
  /// the spine stay glued to the picture while it moves. Null = centred.
  final ValueListenable<double>? pan;

  /// Set to true while the book is being dragged, so the screen does not pan
  /// the view under the player's finger.
  final ValueNotifier<bool>? dragging;

  final AcademyReturnConfig config;

  /// The sign of each place, in the order of `config.places`.
  final List<ShelfSign> signs;

  /// Called the moment the book is dropped, with the place under it (-1 for
  /// none) and the verdict.
  final void Function(int place, ShelfDrop result) onDrop;

  /// False while a line of the ghost is being waited for.
  final bool enabled;

  static const Key bookKey = ValueKey('academy_book');
  static const Key spineKey = ValueKey('academy_spine');
  static Key placeKey(int i) => ValueKey('shelf_place_$i');
  /// The glowing golden frame around an empty place.
  static Key frameKey(int i) => ValueKey('shelf_frame_$i');

  /// The rectangle of the waiting book on a screen of [size]. On a portrait
  /// screen the book lies on the desk of the picture and pans with it.
  static Rect startBookRect(Size size, AcademyReturnConfig cfg,
      [double pan = 0.5]) {
    if (size.width < size.height) {
      final m = CoverMapper(size, pan: pan);
      final h = cfg.bookPicHeight * m.side;
      final p = cfg.bookOnPicture;
      return Rect.fromCenter(
          center: m.toScreen(p.dx, p.dy), width: h * _kCoverAspect, height: h);
    }
    final h = cfg.bookHeight * size.height;
    final start = cfg.bookStart;
    final c = Offset(start.dx * size.width, start.dy * size.height);
    return Rect.fromCenter(center: c, width: h * _kCoverAspect, height: h);
  }

  /// The centre of a place on screen: a point of the picture, glued to it.
  static Offset centreOf(ShelfPlaceDef p, Size size, [double pan = 0.5]) =>
      CoverMapper(size, pan: pan).toScreen(p.x, p.y);

  /// The plates and places, for the speech bubbles to keep off.
  static List<Rect> keepClear(Size size, AcademyReturnConfig cfg,
      [double pan = 0.5]) {
    final side = CoverMapper(size).side;
    return [
      for (final p in cfg.places)
        Rect.fromCenter(
                center: centreOf(p, size, pan),
                width: cfg.plateW * side,
                height: (p.h + cfg.plateH + cfg.plateGap) * side)
            .inflate(cfg.bobAmp * size.height),
    ];
  }

  @override
  State<ShelfGame> createState() => ShelfGameState();
}

class ShelfGameState extends State<ShelfGame> with TickerProviderStateMixin {
  /// Runs for a minute and repeats: every bob period divides 60.
  late final AnimationController _clock =
      AnimationController(vsync: this, duration: const Duration(seconds: 60));
  late final AnimationController _move = AnimationController(vsync: this);

  /// The golden frames on the empty places breathe (27 Nov: no signs — the
  /// player guesses which of the glowing places is the right one).
  late final AnimationController _glow = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat(reverse: true);

  BookMode _mode = BookMode.idle;
  Offset _pointer = Offset.zero;
  Offset _from = Offset.zero;
  int _target = -1;
  Curve _curve = Curves.easeOut;
  int? _pid;

  BookMode get mode => _mode;

  @override
  void initState() {
    super.initState();
    // Still shelves (amplitude 0) need no clock.
    if (widget.config.bobAmp > 0) _clock.repeat();
  }

  @override
  void dispose() {
    _clock.dispose();
    _move.dispose();
    _glow.dispose();
    super.dispose();
  }

  // ── Geometry ─────────────────────────────────────────────────────────────

  double get _seconds => _clock.value * 60;

  double get _pan => widget.pan?.value ?? 0.5;

  /// The place [i] now, bobbing.
  Rect placeRect(int i, Size size) {
    final cfg = widget.config;
    final p = cfg.places[i];
    final side = CoverMapper(size).side;
    final c = ShelfGame.centreOf(p, size, _pan);
    final dy = math.sin(2 * math.pi * (_seconds / p.bobSeconds + p.phase)) *
        cfg.bobAmp *
        size.height;
    return Rect.fromCenter(
        center: c.translate(0, dy), width: p.w * side, height: p.h * side);
  }

  /// A place counts a little beyond its own edges.
  Rect _hitRect(int i, Size size) => placeRect(i, size)
      .inflate(widget.config.hitSlop * CoverMapper(size).side);

  // ── Pointer ──────────────────────────────────────────────────────────────

  void _down(PointerDownEvent e, Size size) {
    if (!widget.enabled || _pid != null) return;
    if (_mode != BookMode.idle) return;
    final rect = ShelfGame.startBookRect(size, widget.config, _pan);
    if (!rect.contains(e.localPosition)) return;
    _pid = e.pointer;
    widget.dragging?.value = true;
    setState(() {
      _mode = BookMode.dragging;
      _pointer = e.localPosition;
    });
  }

  void _moveTo(PointerMoveEvent e) {
    if (e.pointer != _pid) return;
    setState(() => _pointer = e.localPosition);
  }

  int _placeAt(Offset p, Size size) => placeUnder(p, [
        for (var i = 0; i < widget.config.places.length; i++) _hitRect(i, size)
      ]);

  void _up(PointerEvent e, Size size, {bool cancel = false}) {
    if (e.pointer != _pid) return;
    _pid = null;
    widget.dragging?.value = false;
    final place = cancel ? -1 : _placeAt(e.localPosition, size);
    final result = dropResult(place, widget.signs);
    _from = e.localPosition;
    switch (result) {
      case ShelfDrop.right:
        _target = place;
        _run(BookMode.settling, widget.config.settleMs, Curves.easeIn);
      case ShelfDrop.wrong:
        _run(BookMode.returning, widget.config.returnMs, Curves.easeOutBack);
      case ShelfDrop.none:
        _run(BookMode.returning, widget.config.returnMs, Curves.easeOut);
    }
    widget.onDrop(place, result);
  }

  void _run(BookMode mode, int ms, Curve curve) {
    _curve = curve;
    setState(() => _mode = mode);
    _move
      ..duration = Duration(milliseconds: ms)
      ..forward(from: 0).whenComplete(() {
        if (!mounted) return;
        setState(() => _mode =
            mode == BookMode.settling ? BookMode.placed : BookMode.idle);
      });
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      return Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) => _down(e, size),
        onPointerMove: _moveTo,
        onPointerUp: (e) => _up(e, size),
        onPointerCancel: (e) => _up(e, size, cancel: true),
        child: AnimatedBuilder(
          animation: Listenable.merge(
              [_clock, _move, _glow, if (widget.pan != null) widget.pan!]),
          builder: (context, _) => Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: _layers(size),
          ),
        ),
      );
    });
  }

  List<Widget> _layers(Size size) {
    final cfg = widget.config;
    final side = CoverMapper(size).side;
    final out = <Widget>[];
    // The frames glow while the book is still looking for its place.
    final showFrames =
        _mode != BookMode.placed && _mode != BookMode.settling;
    final over = _mode == BookMode.dragging ? _placeAt(_pointer, size) : -1;
    for (var i = 0; i < cfg.places.length; i++) {
      final place = placeRect(i, size);
      out.add(Positioned.fromRect(
          key: ShelfGame.placeKey(i),
          rect: place,
          child: const IgnorePointer(child: SizedBox.expand())));
      if (showFrames) {
        final frame = place.inflate(place.width * 0.18);
        out.add(Positioned.fromRect(
            key: ShelfGame.frameKey(i),
            rect: frame,
            child: IgnorePointer(
                child: _GlowFrame(
                    t: Curves.easeInOut.transform(_glow.value),
                    hot: i == over,
                    width: frame.width))));
      }
    }

    final start = ShelfGame.startBookRect(size, cfg, _pan);
    final spineH = cfg.places.first.h * side;
    Rect spineAt(Offset c) => Rect.fromCenter(
        center: c, width: spineH * _kSpineAspect, height: spineH);

    switch (_mode) {
      case BookMode.idle:
        out.add(_cover(start));
      case BookMode.dragging:
        final over = _placeAt(_pointer, size);
        out.add(over >= 0
            ? _spine(spineAt(_pointer))
            : _cover(Rect.fromCenter(
                center: _pointer, width: start.width, height: start.height)));
      case BookMode.returning:
        final t = _curve.transform(_move.value);
        final c = Offset.lerp(_from, start.center, t)!;
        out.add(_cover(Rect.fromCenter(
            center: c, width: start.width, height: start.height)));
      case BookMode.settling:
        final t = _curve.transform(_move.value);
        final c = Offset.lerp(_from, placeRect(_target, size).center, t)!;
        out.add(_spine(spineAt(c)));
      case BookMode.placed:
        out.add(_spine(spineAt(placeRect(_target, size).center)));
    }
    return out;
  }

  Widget _cover(Rect r) => Positioned.fromRect(
        key: ShelfGame.bookKey,
        rect: r,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.45),
                  blurRadius: r.height * 0.06,
                  offset: Offset(r.width * 0.03, r.height * 0.03)),
            ]),
            child: Image.asset(kBookCoverImage,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    const ColoredBox(color: Color(0xFF3A2A16))),
          ),
        ),
      );

  Widget _spine(Rect r) => Positioned.fromRect(
        key: ShelfGame.spineKey,
        rect: r,
        child: IgnorePointer(
          child: Image.asset(kBookSpineImage,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: Color(0xFF3A2A16))),
        ),
      );
}


/// A golden frame that breathes (brighter and dimmer), brightest when the
/// book is held over it. Its line and glow are fractions of its width.
class _GlowFrame extends StatelessWidget {
  const _GlowFrame({required this.t, required this.hot, required this.width});

  final double t;
  final bool hot;
  final double width;

  @override
  Widget build(BuildContext context) {
    final a = hot ? 1.0 : 0.45 + 0.55 * t;
    const gold = Color(0xFFFFCB4D);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.15),
        border: Border.all(
            color: gold.withOpacity(a), width: math.max(1.5, width * 0.07)),
        color: gold.withOpacity(hot ? 0.22 : 0.06 + 0.08 * t),
        boxShadow: [
          BoxShadow(
              color: gold.withOpacity(0.6 * a),
              blurRadius: width * (hot ? 0.9 : 0.4 + 0.4 * t),
              spreadRadius: width * 0.05),
        ],
      ),
    );
  }
}
