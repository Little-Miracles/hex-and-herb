import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/yaga_road_config.dart';

/// Length of one animation loop. Drift and sway use whole cycles per loop,
/// so the motion never jumps when the controller restarts.
const Duration _kFogLoop = Duration(seconds: 60);

/// Blue-grey night mist (dark, not a white sheet). It has to be lighter than
/// the night picture under it, or it cannot be seen at all.
const Color kFogColor = Color(0xFF5E7299);

/// The top of the mist is a little lighter.
const Color kFogTopColor = Color(0xFF7A8DB4);

/// Slightly lighter drifting patches, so the sway can be seen.
const Color kFogPatchColor = Color(0xFF8094BC);

/// Code-drawn mist over the upper [FogCfg.coverTop] of the screen.
///
/// Layers come from the config; the caller sets [opacity] (0..1) and
/// animates it. Never takes taps.
class RoadFog extends StatefulWidget {
  const RoadFog({super.key, required this.config, required this.opacity});

  final FogCfg config;

  /// Overall fog strength, multiplied with each layer's own opacity.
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

/// Paints the mist layers. Public so tests can drive it with a fixed time.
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

  /// The strength the mist is really composited with (never above [kMaxFogOpacity]).
  double get paintedOpacity => opacity.clamp(0.0, kMaxFogOpacity);

  static const int _blobsPerLayer = 6;

  @override
  void paint(Canvas canvas, Size size) {
    // Everything is painted at full strength into one layer that is then
    // composited with [opacity], so the mist can never be denser than that.
    final o = paintedOpacity;
    if (o <= 0 || size.isEmpty) return;
    final h = size.height * config.coverTop;
    if (h <= 0) return;
    final t = _loop.value;
    final area = Rect.fromLTWH(0, 0, size.width, h);
    canvas.saveLayer(area, Paint()..color = Color.fromRGBO(0, 0, 0, o));
    canvas.clipRect(area);

    // Body: it thins out near the lower edge so the mist melts into the
    // scene.
    final body = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          kFogTopColor,
          kFogColor,
          kFogColor.withOpacity(0),
        ],
        stops: const [0, 0.65, 1],
      ).createShader(area);
    canvas.drawRect(area, body);

    for (var i = 0; i < config.layers.length; i++) {
      _paintLayer(canvas, size, h, t, i, config.layers[i]);
    }
    // Soft lower edge: the near path and the pumpkins stay visible.
    canvas.drawRect(
      area,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
          stops: [0, 0.6, 1],
        ).createShader(area),
    );
    canvas.restore();
  }

  void _paintLayer(
      Canvas canvas, Size size, double h, double t, int index, FogLayerCfg l) {
    final w = size.width;
    final cycles = math.max(1, (l.speed * _kFogLoop.inSeconds).round());
    final drift = (t * cycles) % 1.0;
    final swayCycles = index + 2;
    final sway = math.sin(2 * math.pi * (t * swayCycles + index * 0.37));
    final blobW = w * 0.7;
    final blobH = h * 0.55;
    final alpha = (0.8 * l.opacity).clamp(0.0, 1.0);

    for (var b = 0; b < _blobsPerLayer; b++) {
      // Blobs are spread over one width and wrap around, so they tile.
      final u = (b / _blobsPerLayer + drift) % 1.0;
      final cy = h * (0.15 + 0.7 * (((b * 5 + index * 3) % 7) / 7)) +
          sway * l.sway * h * (b.isEven ? 1 : -1);
      for (final shift in const [0.0, -1.0]) {
        final cx = (u + shift) * w + blobW * 0.2;
        if (cx + blobW < 0 || cx - blobW > w) continue;
        final rect = Rect.fromCenter(
            center: Offset(cx, cy), width: blobW * 2, height: blobH * 2);
        final paint = Paint()
          ..shader = RadialGradient(
            colors: [
              kFogPatchColor.withOpacity(alpha),
              kFogPatchColor.withOpacity(0),
            ],
          ).createShader(rect);
        canvas.drawOval(rect, paint);
      }
    }
  }

  @override
  bool shouldRepaint(FogPainter oldDelegate) =>
      oldDelegate.opacity != opacity || oldDelegate.config != config;
}
