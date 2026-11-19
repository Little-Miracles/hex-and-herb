import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/pause_controller.dart';
import '../data/scene_data.dart';
import '../game/ambient_rules.dart';
import 'cover_frames.dart';
import 'crossroads_props.dart';

/// Code-drawn ambient life of the crossroads: flickering jack-o'-lanterns
/// that wink now and then, a few bats and one faint ghost. It ignores all
/// pointers. When [running] is false nothing is built, so every ticker and
/// timer is stopped; it restarts when [running] turns true again.
class AmbientLife extends StatelessWidget {
  const AmbientLife({
    super.key,
    required this.layout,
    required this.pumpkins,
    this.running = true,
    this.keepOut = const <Rect>[],
  });

  final SceneLayout layout;

  /// Jack-o'-lanterns of the current layout (fractions of the backdrop).
  final List<PumpkinDef> pumpkins;
  final bool running;

  /// Screen rectangles bats and the ghost must stay out of (faces, bubbles).
  final List<Rect> keepOut;

  @override
  Widget build(BuildContext context) {
    if (!running) return const SizedBox.shrink();
    return IgnorePointer(
      child: _AmbientBody(pumpkins: pumpkins, keepOut: keepOut),
    );
  }
}

/// One jack-o'-lantern: a flicker from a slow sine plus its own phase.
class AmbientPumpkin extends StatelessWidget {
  const AmbientPumpkin({
    super.key,
    required this.clock,
    required this.phase,
    required this.face,
  });

  final ValueListenable<double> clock; // seconds
  final double phase;
  final PumpkinFace face;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
        valueListenable: clock,
        builder: (_, t, __) {
          final flicker = 0.5 +
              0.35 * sin(t * 2.4 + phase) +
              0.15 * sin(t * 6.1 + phase * 1.7);
          return CustomPaint(
            painter: PumpkinPainter(flicker.clamp(0.0, 1.0), face: face),
          );
        },
      );
}

class _BatFlight {
  _BatFlight(this.from, this.to, this.start, this.seconds, this.style);
  final Offset from;
  final Offset to;
  final double start;
  final double seconds;
  final int style;
}

class _AmbientBody extends StatefulWidget {
  const _AmbientBody({required this.pumpkins, required this.keepOut});
  final List<PumpkinDef> pumpkins;
  final List<Rect> keepOut;

  @override
  State<_AmbientBody> createState() => _AmbientBodyState();
}

class _AmbientBodyState extends State<_AmbientBody>
    with SingleTickerProviderStateMixin {
  static const int _batStyles = 3; // at most 3 bats, one flies at a time
  final Random _random = Random();
  final ValueNotifier<double> _clock = ValueNotifier<double>(0);
  late final Ticker _ticker;
  Timer? _winkTimer;
  Timer? _winkEnd;
  int? _winkIndex;

  Size _size = Size.zero;
  _BatFlight? _bat;
  double _nextBat = 3;
  int _batCount = 0;

  // Ghost: a slow fade in and out, a new place each cycle.
  Offset _ghostAt = Offset.zero;
  int _ghostCycle = -1;
  static const double _ghostPeriod = 14;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    _scheduleWink();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _winkTimer?.cancel();
    _winkEnd?.cancel();
    _clock.dispose();
    super.dispose();
  }

  void _scheduleWink() {
    _winkTimer?.cancel();
    _winkTimer = PausableTimer(nextWinkDelay(_random), () {
      if (!mounted) return;
      if (widget.pumpkins.isNotEmpty) {
        setState(() => _winkIndex = _random.nextInt(widget.pumpkins.length));
        _winkEnd?.cancel();
        _winkEnd = PausableTimer(const Duration(milliseconds: 400), () {
          if (mounted) setState(() => _winkIndex = null);
        });
      }
      _scheduleWink();
    });
  }

  Rect get _band => Rect.fromLTWH(0, 0, _size.width, _size.height / 3);

  void _onTick(Duration elapsed) {
    final t = elapsed.inMicroseconds / 1e6;
    if (_size.isEmpty) {
      _clock.value = t;
      return;
    }
    final bat = _bat;
    if (bat != null && t > bat.start + bat.seconds) {
      _bat = null;
      _nextBat = t + 2 + _random.nextDouble() * 4;
    } else if (bat == null && t >= _nextBat) {
      final path = rollAvoidingPath(
        random: _random,
        area: Rect.fromLTWH(-30, 0, _size.width + 60, _size.height),
        band: _band,
        keepOut: widget.keepOut,
      );
      if (path == null) {
        _nextBat = t + 2; // skip this cycle
      } else {
        _bat = _BatFlight(path.from, path.to, t, 5 + _random.nextDouble() * 3,
            _batCount++ % _batStyles);
      }
    }
    final cycle = (t / _ghostPeriod).floor();
    if (cycle != _ghostCycle) {
      _ghostCycle = cycle;
      _rollGhost();
    }
    _clock.value = t;
  }

  void _rollGhost() {
    // A spot in the upper half that keeps clear of the keep-out rectangles.
    for (var i = 0; i < 12; i++) {
      final p = Offset(
        _size.width * (0.08 + 0.84 * _random.nextDouble()),
        _size.height * (0.12 + 0.3 * _random.nextDouble()),
      );
      final box = Rect.fromCenter(center: p, width: 90, height: 120);
      if (!widget.keepOut.any(box.overlaps)) {
        _ghostAt = p;
        return;
      }
    }
    _ghostAt = const Offset(-200, -200); // no free spot: stay out of sight
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      _size = Size(c.maxWidth, c.maxHeight);
      final mapper = CoverMapper(_size);
      final side = mapper.side;
      final children = <Widget>[
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _SkyPainter(this, _clock),
            ),
          ),
        ),
      ];
      for (var i = 0; i < widget.pumpkins.length; i++) {
        final p = widget.pumpkins[i];
        final s = side * p.size;
        final at = mapper.toScreen(p.x, p.y);
        children.add(Positioned(
          left: at.dx - s / 2,
          top: at.dy - s,
          width: s,
          height: s,
          child: AmbientPumpkin(
            clock: _clock,
            phase: i * 1.9,
            face: _winkIndex == i ? PumpkinFace.winkLeft : PumpkinFace.normal,
          ),
        ));
      }
      return Stack(children: children);
    });
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.state, ValueListenable<double> clock) : super(repaint: clock);
  final _AmbientBodyState state;

  @override
  void paint(Canvas canvas, Size size) {
    final t = state._clock.value;
    final side = size.shortestSide;

    // Ghost: opacity rises and falls once per cycle.
    final phase = (t % _AmbientBodyState._ghostPeriod) /
        _AmbientBodyState._ghostPeriod;
    final alpha = sin(phase * pi) * 0.28;
    if (alpha > 0.01) {
      final drift = Offset(sin(t * 0.5) * 8, sin(t * 0.8) * 6);
      paintGhost(canvas, state._ghostAt + drift, side * 0.11, alpha);
    }

    final bat = state._bat;
    if (bat != null) {
      final k = ((t - bat.start) / bat.seconds).clamp(0.0, 1.0);
      final pos = Offset.lerp(bat.from, bat.to, k)! +
          Offset(0, sin(k * 18) * side * 0.012);
      final flap = sin(t * 16);
      paintBat(canvas, pos, side * 0.035, flap, bat.style,
          faceRight: bat.to.dx >= bat.from.dx);
    }
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => false;
}

/// A soft, semi-transparent ghost; [height] is its full height.
void paintGhost(Canvas canvas, Offset center, double height, double alpha) {
  final w = height * 0.7;
  final body = Path()
    ..moveTo(center.dx - w / 2, center.dy + height / 2)
    ..lineTo(center.dx - w / 2, center.dy - height * 0.1)
    ..arcToPoint(Offset(center.dx + w / 2, center.dy - height * 0.1),
        radius: Radius.circular(w / 2))
    ..lineTo(center.dx + w / 2, center.dy + height / 2)
    ..lineTo(center.dx + w / 4, center.dy + height * 0.4)
    ..lineTo(center.dx, center.dy + height / 2)
    ..lineTo(center.dx - w / 4, center.dy + height * 0.4)
    ..close();
  canvas.drawPath(
    body,
    Paint()
      ..color = const Color(0xFFE8F0FF).withOpacity(alpha)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
  );
  final eye = Paint()..color = const Color(0xFF1A1A2E).withOpacity(alpha * 1.8);
  canvas.drawCircle(
      Offset(center.dx - w * 0.17, center.dy - height * 0.08), w * 0.07, eye);
  canvas.drawCircle(
      Offset(center.dx + w * 0.17, center.dy - height * 0.08), w * 0.07, eye);
}

/// A bat silhouette with two wing shapes, chosen by [style]; [flap] is -1..1.
void paintBat(Canvas canvas, Offset center, double span, double flap, int style,
    {bool faceRight = true}) {
  canvas.save();
  canvas.translate(center.dx, center.dy);
  if (!faceRight) canvas.scale(-1, 1);
  final paint = Paint()..color = const Color(0xFF0B0816).withOpacity(0.9);
  final lift = flap * span * 0.45;
  for (final dir in const [-1.0, 1.0]) {
    final wing = Path()..moveTo(0, 0);
    if (style.isEven) {
      // Pointed wing.
      wing
        ..quadraticBezierTo(dir * span * 0.5, -span * 0.5 - lift,
            dir * span, -lift * 0.6 - span * 0.1)
        ..quadraticBezierTo(dir * span * 0.7, span * 0.05 - lift * 0.3,
            dir * span * 0.45, span * 0.2)
        ..quadraticBezierTo(dir * span * 0.25, span * 0.05, 0, span * 0.25);
    } else {
      // Scalloped wing.
      wing
        ..quadraticBezierTo(dir * span * 0.55, -span * 0.6 - lift,
            dir * span * 0.95, -lift * 0.5)
        ..quadraticBezierTo(dir * span * 0.8, span * 0.1, dir * span * 0.65, span * 0.12)
        ..quadraticBezierTo(dir * span * 0.5, span * 0.3, dir * span * 0.35, span * 0.15)
        ..quadraticBezierTo(dir * span * 0.2, span * 0.3, 0, span * 0.25);
    }
    wing.close();
    canvas.drawPath(wing, paint);
  }
  canvas.drawOval(
      Rect.fromCenter(
          center: Offset(0, span * 0.1), width: span * 0.3, height: span * 0.5),
      paint);
  canvas.drawCircle(Offset(0, -span * 0.15), span * 0.12, paint);
  canvas.restore();
}
