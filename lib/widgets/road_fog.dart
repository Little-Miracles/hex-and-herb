import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/yaga_road_config.dart';

/// Length of one animation loop. Drift and sway use whole cycles per loop,
/// so the motion never jumps when the controller restarts.
const Duration _kFogLoop = Duration(seconds: 60);

/// Night colours, blue-grey and never a white sheet. The body is dark, the
/// billows are a little lighter and their rims catch the moonlight.
const Color kFogBodyColor = Color(0xFF3B496C);
const Color kFogTopColor = Color(0xFF5D6F97);
const Color kFogBillowLight = Color(0xFF6E81A8);
const Color kFogBillowShade = Color(0xFF29345A);
const Color kFogBillowRim = Color(0xFFA9BBDD);

/// Code-drawn fog over the upper [FogCfg.coverTop] of the screen.
///
/// Layers of billows come from the config; the caller sets [opacity] (0..1)
/// and animates it. Never takes taps.
class RoadFog extends StatefulWidget {
  const RoadFog({super.key, required this.config, required this.opacity});

  final FogCfg config;

  /// Fog strength: 1 hides everything far away, 0 is clear.
  final double opacity;

  @override
  State<RoadFog> createState() => _RoadFogState();
}

class _RoadFogState extends State<RoadFog> with SingleTickerProviderStateMixin {
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: _kFogLoop)..repeat();

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: FogPainter(
            config: widget.config,
            opacity: widget.opacity,
            loop: _loop,
          ),
        ),
      ),
    );
  }
}

/// Paints the fog. Public so tests can drive it with a fixed time.
///
/// A dark body, then 3 to 4 layers of soft overlapping billows that roll
/// slowly at different speeds. When the strength drops the billows part and
/// drift to the sides and a clearing opens in the middle, so the far part of
/// the picture shows bit by bit. A fixed number of radial gradients, no blur.
class FogPainter extends CustomPainter {
  FogPainter({
    required this.config,
    required this.opacity,
    required Animation<double> loop,
  })  : _loop = loop,
        super(repaint: loop);

  final FogCfg config;
  final double opacity;
  final Animation<double> _loop;

  /// The strength the fog is composited with.
  double get paintedOpacity => opacity.clamp(0.0, 1.0).toDouble();

  /// 0 at the start strength, 1 when the fog is gone.
  double get openness {
    final start = config.startOpacity;
    if (start <= 0) return 1;
    return (1 - paintedOpacity / start).clamp(0.0, 1.0).toDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final o = paintedOpacity;
    if (o <= 0 || size.isEmpty) return;
    final h = size.height * config.coverTop;
    if (h <= 0) return;
    final w = size.width;
    final t = _loop.value;
    final open = openness;
    final area = Rect.fromLTWH(0, 0, w, h);

    // Everything is drawn into one layer. The fog does not simply fade: it
    // keeps most of its strength (so the far hut stays hidden until the
    // trial) and opens by parting, with a clearing near the road.
    final strength = o <= 0 ? 0.0 : 1 - 0.3 * open;
    canvas.saveLayer(area, Paint()..color = Color.fromRGBO(0, 0, 0, strength));
    canvas.clipRect(area);

    // Body: a little lighter where the moon touches the top, fully opaque
    // down to the middle, then it melts away so the near road stays clear.
    canvas.drawRect(
      area,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [kFogTopColor, kFogBodyColor, kFogBodyColor],
          stops: [0, 0.4, 1],
        ).createShader(area),
    );

    for (var i = 0; i < config.layers.length; i++) {
      _paintLayer(canvas, w, h, t, open, i, config.layers[i]);
    }

    // The clearing: the further the fog has opened, the wider the hole.
    if (open > 0) {
      canvas.save();
      canvas.translate(w * 0.36, h * 0.66);
      canvas.scale(w * (0.06 + 0.28 * open), h * (0.10 + 0.30 * open));
      canvas.drawCircle(
        Offset.zero,
        1,
        Paint()
          ..blendMode = BlendMode.dstOut
          ..shader = RadialGradient(
            colors: [
              Color.fromRGBO(255, 255, 255, math.min(1.0, 1.3 * open)),
              const Color(0x00FFFFFF),
            ],
            stops: const [0.35, 1],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1)),
      );
      canvas.restore();
    }

    // Soft lower edge: the road in front of the player stays visible.
    canvas.drawRect(
      area,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
          stops: [0, 0.7, 1],
        ).createShader(area),
    );
    canvas.restore();
  }

  void _paintLayer(Canvas canvas, double w, double h, double t, double open,
      int index, FogLayerCfg l) {
    final dir = index.isEven ? 1.0 : -1.0;
    final cycles = math.max(1, (l.speed * _kFogLoop.inSeconds).round());
    final drift = (((t * cycles * dir) % 1.0) + 1.0) % 1.0;
    // Parting: billows slide away from the middle as the fog opens. Layers
    // in front part a little more than the ones behind.
    final layers = config.layers.length;
    final stretch =
        1 + (0.9 + 0.5 * index / math.max(1, layers - 1)) * open;
    final radius = w * l.size;
    final alpha = l.opacity.clamp(0.0, 1.0).toDouble();
    final paint = Paint();

    for (var b = 0; b < l.billows; b++) {
      // Spread over 1.8 widths and wrapped, so the billows tile; the wrap
      // happens far outside the screen.
      final v = (b / l.billows + drift) % 1.0;
      var x = (v * 1.8 - 0.4) * w;
      x = w * 0.5 + (x - w * 0.5) * stretch;
      // More billows in the lower and middle part than at the top.
      final fy = (b * 0.618 + index * 0.29) % 1.0;
      final y = h * (0.1 + 0.85 * math.sqrt(fy)) +
          math.sin(2 * math.pi * (t * (index + 2) + b * 0.37)) * l.sway * h;
      final r = radius *
          (0.8 + 0.4 * ((b * 7 + index * 3) % 5) / 4) *
          (1 + 0.06 * math.sin(2 * math.pi * (t * (index + 1) + b * 0.21)));
      if (x + r < 0 || x - r > w) continue;
      // A circle squashed to a flat billow; the gradient ends exactly at its
      // edge, so no rim can be seen. Light billows catch the moon, shaded
      // ones give the fog its depth.
      final lit = b.isEven;
      final body = lit ? kFogBillowLight : kFogBillowShade;
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(1, 0.68);
      paint.shader = RadialGradient(
        colors: [
          body.withOpacity(0.85 * alpha),
          body.withOpacity(0.6 * alpha),
          Color.lerp(body, kFogBillowRim, lit ? 0.5 : 0.15)!
              .withOpacity(0.3 * alpha),
          body.withOpacity(0.1 * alpha),
          body.withOpacity(0),
        ],
        stops: const [0, 0.35, 0.6, 0.82, 1],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
      canvas.drawCircle(Offset.zero, r, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(FogPainter oldDelegate) =>
      oldDelegate.opacity != opacity || oldDelegate.config != config;
}
