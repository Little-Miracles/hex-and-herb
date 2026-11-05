import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'placeholder_asset.dart';

/// Code-only animation that, on the Academy first visit, raises the book from
/// the scroll with a glow and then flies it to the bottom-right corner,
/// leaving a short ghostly-blue trail (Requirements 6.1–6.4).
///
/// It runs two back-to-back phases driven by a single [AnimationController]:
///
///  1. **Rise** (400–800 ms): the book grows from nothing at [startAnchor]
///     with a uniform scale and fading-in opacity (6.1).
///  2. **Fly** (400–800 ms): the book translates along an [Offset] tween from
///     [startAnchor] to the bottom-right corner, shrinking (but staying fully
///     visible) as it goes, dropping a ghostly-blue trail of at most 20 glow
///     dots that each fade to zero opacity within 600 ms (6.2, 6.3). The book
///     lands as the whole image, still visible, with the ghostly glow behind
///     it so the persistent corner button can take its place.
///
/// Only uniform scale, translation, and opacity are used — no particle engine.
/// The trail is painted by [_TrailPainter], a plain [CustomPainter], with at
/// most [_maxTrailDots] simultaneous dots (6.3).
///
/// When the fly completes, [onCompleted] fires so the Academy screen can
/// replace this widget with the persistent round book button in the corner
/// (6.4).
///
/// Both [startAnchor] and the bottom-right target are expressed in the local
/// coordinate space of the [Stack] this widget is placed in, which is assumed
/// to fill its parent via [Positioned.fill]. The caller passes the stack size
/// so the corner target and trail can be computed without a [LayoutBuilder].
class BookFlyAnimation extends StatefulWidget {
  const BookFlyAnimation({
    super.key,
    required this.stackSize,
    required this.startAnchor,
    required this.bookSize,
    required this.onCompleted,
    this.target,
    this.riseDuration = const Duration(milliseconds: 500),
    this.flyDuration = const Duration(milliseconds: 500),
  })  : assert(bookSize > 0, 'bookSize must be positive'),
        assert(
          riseDuration >= const Duration(milliseconds: 400) &&
              riseDuration <= const Duration(milliseconds: 800),
          'riseDuration must be 400–800 ms (6.1)',
        ),
        assert(
          flyDuration >= const Duration(milliseconds: 400) &&
              flyDuration <= const Duration(milliseconds: 800),
          'flyDuration must be 400–800 ms (6.2)',
        );

  /// Size of the [Stack] this animation is laid into, used to place the
  /// bottom-right corner target.
  final Size stackSize;

  /// Where the book rises from — the scroll center, in stack-local
  /// coordinates (the book's center sits here during the rise).
  final Offset startAnchor;

  /// The book's displayed side length at full size (it is square-ish).
  final double bookSize;

  /// Fired once the fly phase finishes, so the screen can show the corner
  /// book button (6.4).
  final VoidCallback onCompleted;

  /// Where the book flies to, in stack-local coordinates (the book's centre
  /// lands here). When null, the book flies to the bottom-right corner. The
  /// Academy screen passes the top bar's book slot so the book flies UP
  /// (layout addendum req 2).
  final Offset? target;

  /// Rise duration, clamped to 400–800 ms by assertion (6.1).
  final Duration riseDuration;

  /// Fly duration, clamped to 400–800 ms by assertion (6.2).
  final Duration flyDuration;

  @override
  State<BookFlyAnimation> createState() => _BookFlyAnimationState();
}

class _BookFlyAnimationState extends State<BookFlyAnimation>
    with SingleTickerProviderStateMixin {
  /// Hard cap on simultaneous trail dots (6.2, 6.3).
  static const int _maxTrailDots = 20;

  /// Each trail dot fades to zero within this window (6.2).
  static const Duration _dotLifetime = Duration(milliseconds: 600);

  /// Brown fallback for the book placeholder, matching [BookButton].
  static const Color _brown = Color(0xFF6B4A2B);

  late final AnimationController _controller;

  /// Fraction of the whole run spent rising vs. flying, derived from the two
  /// durations so a single controller can drive both phases.
  late final double _riseFraction;

  late final Animation<double> _riseScale; // 0 → 1 uniform scale
  late final Animation<double> _riseOpacity; // 0 → 1 fade in
  late final Animation<Offset> _flyOffset; // start → corner
  late final Animation<double> _flyScale; // 1 → small

  /// Live trail dots, oldest first. Capped at [_maxTrailDots]; each stores the
  /// controller value at which it was spawned so its age (and fade) can be
  /// computed every frame.
  final List<_GlowDot> _dots = <_GlowDot>[];

  bool _completed = false;

  @override
  void initState() {
    super.initState();

    final int totalMs =
        widget.riseDuration.inMilliseconds + widget.flyDuration.inMilliseconds;
    _riseFraction = widget.riseDuration.inMilliseconds / totalMs;

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs),
    )
      ..addListener(_onTick)
      ..addStatusListener(_onStatus);

    // Rise phase: interval [0, _riseFraction].
    final CurvedAnimation rise = CurvedAnimation(
      parent: _controller,
      curve: Interval(0.0, _riseFraction, curve: Curves.easeOut),
    );
    _riseScale = Tween<double>(begin: 0.0, end: 1.0).animate(rise);
    _riseOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(rise);

    // Fly phase: interval [_riseFraction, 1].
    final CurvedAnimation fly = CurvedAnimation(
      parent: _controller,
      curve: Interval(_riseFraction, 1.0, curve: Curves.easeInOut),
    );
    _flyOffset = Tween<Offset>(
      begin: widget.startAnchor,
      end: widget.target ?? _cornerTarget(),
    ).animate(fly);
    _flyScale = Tween<double>(begin: 1.0, end: 0.45).animate(fly);

    _controller.forward();
  }

  /// Bottom-right corner target (book center), inset so the book clears the
  /// edges where the persistent button will later sit.
  Offset _cornerTarget() {
    final double inset = widget.bookSize * 0.6;
    return Offset(
      widget.stackSize.width - inset,
      widget.stackSize.height - inset,
    );
  }

  /// Whether the controller is currently inside the fly phase.
  bool get _flying => _controller.value > _riseFraction;

  void _onTick() {
    // Drop trail dots only during the fly, at the current book center.
    if (_flying) {
      _maybeSpawnDot();
      _pruneDeadDots();
    }
    if (mounted) setState(() {});
  }

  /// Adds a dot at the current book center if the newest one is old enough to
  /// space the trail out, keeping the total at or below [_maxTrailDots].
  void _maybeSpawnDot() {
    const double minSpacingValue = 1.0 / 40.0; // ~every 1/40 of the run
    final double now = _controller.value;
    if (_dots.isNotEmpty && now - _dots.last.bornAt < minSpacingValue) {
      return;
    }
    _dots.add(_GlowDot(center: _flyOffset.value, bornAt: now));
    if (_dots.length > _maxTrailDots) {
      _dots.removeAt(0);
    }
  }

  /// Removes dots that have fully faded (older than [_dotLifetime]).
  void _pruneDeadDots() {
    final int totalMs = _controller.duration!.inMilliseconds;
    final double lifetimeValue = _dotLifetime.inMilliseconds / totalMs;
    final double now = _controller.value;
    _dots.removeWhere((d) => now - d.bornAt >= lifetimeValue);
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_completed) {
      _completed = true;
      widget.onCompleted();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Current book center and uniform scale, switching between phases. The book
  /// fades in during the rise, then stays fully visible through the fly and at
  /// the landing spot (it no longer fades out at the end).
  (Offset center, double scale, double opacity) _bookTransform() {
    if (_flying) {
      return (_flyOffset.value, _flyScale.value, 1.0);
    }
    return (widget.startAnchor, _riseScale.value, _riseOpacity.value);
  }

  @override
  Widget build(BuildContext context) {
    final (Offset center, double scale, double opacity) = _bookTransform();
    final double side = widget.bookSize;

    final int totalMs = _controller.duration!.inMilliseconds;
    final double lifetimeValue = _dotLifetime.inMilliseconds / totalMs;

    return IgnorePointer(
      child: Stack(
        children: <Widget>[
          // Ghostly-blue trail behind the book.
          Positioned.fill(
            child: CustomPaint(
              painter: _TrailPainter(
                dots: _dots,
                now: _controller.value,
                lifetimeValue: lifetimeValue,
                color: HexColors.ghostGlow,
                radius: side * 0.12,
              ),
            ),
          ),
          // The book itself: uniform scale + opacity, positioned by its center.
          Positioned(
            left: center.dx - side / 2,
            top: center.dy - side / 2,
            width: side,
            height: side,
            child: Opacity(
              opacity: opacity.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: scale.clamp(0.0, 1.0),
                child: _buildBook(side),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The whole book image with a ghostly-blue glow, falling back to the brown
  /// "Book" placeholder when the asset is missing (matches [BookButton]).
  Widget _buildBook(double side) {
    return DecoratedBox(
      decoration: BoxDecoration(
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: HexColors.ghostGlow.withOpacity(0.7),
            blurRadius: side * 0.3,
            spreadRadius: side * 0.05,
          ),
        ],
      ),
      child: Image.asset(
        'assets/images/academy/book_closed.webp',
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => PlaceholderWidget(
          label: 'Book',
          color: _brown,
          width: side,
          height: side,
        ),
      ),
    );
  }
}

/// One ghostly-blue trail dot: where it appeared and the controller value at
/// birth.
class _GlowDot {
  const _GlowDot({required this.center, required this.bornAt});

  final Offset center;
  final double bornAt;
}

/// Paints the ghostly-blue trail: each dot is a soft glowing circle whose opacity
/// falls linearly from full to zero across its 600 ms lifetime (6.2).
///
/// This is a plain [CustomPainter] — no particle system — drawing at most
/// 20 circles per frame (6.3).
class _TrailPainter extends CustomPainter {
  _TrailPainter({
    required this.dots,
    required this.now,
    required this.lifetimeValue,
    required this.color,
    required this.radius,
  });

  final List<_GlowDot> dots;
  final double now;
  final double lifetimeValue;
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    for (final _GlowDot dot in dots) {
      final double age = (now - dot.bornAt) / lifetimeValue;
      final double opacity = (1.0 - age).clamp(0.0, 1.0);
      if (opacity <= 0.0) continue;

      // Older dots shrink slightly as they fade, keeping the trail tidy.
      final double r = radius * (0.5 + 0.5 * opacity);
      final Paint paint = Paint()
        ..color = color.withOpacity(opacity)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, math.max(1.0, r * 0.5));
      canvas.drawCircle(dot.center, r, paint);
    }
  }

  @override
  bool shouldRepaint(_TrailPainter oldDelegate) {
    return oldDelegate.now != now ||
        oldDelegate.dots.length != dots.length ||
        oldDelegate.color != color ||
        oldDelegate.radius != radius;
  }
}
