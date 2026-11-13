import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../game/dark_eyes.dart';
import '../../game/hut_hit.dart' show PictureMap;
import '../../game/hut_steps.dart' show CatEyesCfg;
import '../dark_life.dart' show kEyesGreen, kEyesYellow;

/// How the cat looks at what the player points at.
enum CatEyesState {
  /// Before any pointer interaction, and over a found bundle or nothing.
  normal,

  /// Over a right bundle that is not found yet: green and brighter.
  pleased,

  /// Over a decoy bundle: narrowed, looking away.
  wary,
}

/// One look of the eyes; states are blended by lerping these.
class CatLook {
  const CatLook(this.color, this.glow, this.height, this.away);
  final Color color;

  /// Brightness of the eyes and their glow, 0..1.
  final double glow;

  /// Height of the eye relative to its normal height (1 = normal).
  final double height;

  /// How far the pupils slide away from the pointer, in eye radii.
  final double away;

  static const CatLook normal = CatLook(kEyesYellow, 0.55, 1.0, 0);
  static const CatLook pleased = CatLook(kEyesGreen, 1.0, 1.2, 0);
  static const CatLook wary = CatLook(kEyesYellow, 0.5, 0.35, 1.0);

  static CatLook of(CatEyesState s) {
    switch (s) {
      case CatEyesState.normal:
        return normal;
      case CatEyesState.pleased:
        return pleased;
      case CatEyesState.wary:
        return wary;
    }
  }

  static CatLook lerp(CatLook a, CatLook b, double t) => CatLook(
        Color.lerp(a.color, b.color, t)!,
        a.glow + (b.glow - a.glow) * t,
        a.height + (b.height - a.height) * t,
        a.away + (b.away - a.away) * t,
      );
}

/// The glowing eyes of the black cat on the shelf of the hut, drawn over the
/// eyes painted in the picture. It fills its parent, which must start at the
/// same corner as the background; [map] is the background's cover transform,
/// so the eyes stay on the painted ones while the picture glides. It never
/// takes taps.
///
/// [state] changes the look within [changeMs] (under 300 ms). In the normal
/// state the eyes open and blink slowly on the shared [EyePair] curve; in
/// the other states they stay open so the reaction is always readable.
/// [awayDir] is -1 or 1: the side the cat looks to when it is wary.
class CatEyes extends StatefulWidget {
  const CatEyes({
    super.key,
    required this.map,
    required this.cfg,
    required this.state,
    this.awayDir = 1,
    this.cycleMs = 8000,
    this.changeMs = 250,
  });

  final PictureMap map;
  final CatEyesCfg cfg;
  final CatEyesState state;
  final double awayDir;
  final int cycleMs, changeMs;

  /// Screen centres of the left and right eye.
  static (Offset, Offset) eyeCentres(PictureMap map, CatEyesCfg cfg) => (
        map.toScreen(Offset(cfg.x, cfg.y)),
        map.toScreen(Offset(cfg.x + cfg.gap, cfg.y)),
      );

  @override
  State<CatEyes> createState() => _CatEyesState();
}

class _CatEyesState extends State<CatEyes> with TickerProviderStateMixin {
  late final AnimationController _change = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.changeMs),
    value: 1,
  );
  late final AnimationController _cycle = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.cycleMs),
  )..repeat();
  late CatLook _from = CatLook.of(widget.state);
  late CatLook _to = CatLook.of(widget.state);

  CatLook get _now => CatLook.lerp(_from, _to, _change.value);

  @override
  void didUpdateWidget(CatEyes old) {
    super.didUpdateWidget(old);
    if (old.state != widget.state) {
      _from = _now;
      _to = CatLook.of(widget.state);
      _change.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _change.dispose();
    _cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox.expand(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: CatEyesPainter(
              map: widget.map,
              cfg: widget.cfg,
              look: () => _now,
              calm: () => widget.state == CatEyesState.normal ? 1.0 : 0.0,
              cycle: _cycle,
              cycleMs: widget.cycleMs,
              awayDir: widget.awayDir,
              repaint: Listenable.merge([_change, _cycle]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints one frame of the two eyes.
class CatEyesPainter extends CustomPainter {
  CatEyesPainter({
    required this.map,
    required this.cfg,
    required this.look,
    required this.calm,
    required this.cycle,
    required this.cycleMs,
    required this.awayDir,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final PictureMap map;
  final CatEyesCfg cfg;
  final CatLook Function() look;

  /// 1 while the eyes may blink on their own, 0 while they stay open.
  final double Function() calm;
  final Animation<double> cycle;
  final int cycleMs;
  final double awayDir;

  /// How open the eyes are now: the shared [EyePair] curve while calm,
  /// fully open otherwise.
  double openness() {
    final pair = EyePair(0, 0, 0, cycleMs, false);
    final curve = EyeSchedule.openness(pair, (cycle.value * cycleMs).round());
    // The curve closes the eyes at the ends of the cycle; keep a sliver open
    // so the painted cat never goes fully blank for long.
    final blink = 0.15 + 0.85 * curve;
    final c = calm();
    return blink * c + 1.0 * (1 - c);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final l = look();
    final open = openness();
    final r = cfg.radius * map.scale;
    final (left, right) = CatEyes.eyeCentres(map, cfg);
    for (final centre in [left, right]) {
      // Glow first (soft, fades to nothing at the edge).
      final glowR = r * 3.2;
      canvas.drawCircle(
        centre,
        glowR,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(colors: [
            l.color.withOpacity(0.45 * l.glow * open),
            l.color.withOpacity(0),
          ]).createShader(Rect.fromCircle(center: centre, radius: glowR)),
      );
      // The eye: an oval that narrows when wary and flattens when it blinks.
      final w = r * 2.4;
      final h = math.max(0.4, r * 2.0 * l.height * open);
      final eye = Rect.fromCenter(center: centre, width: w, height: h);
      canvas.drawOval(
        eye,
        Paint()..color = l.color.withOpacity((0.55 + 0.45 * l.glow).clamp(0, 1)),
      );
      // A thin dark pupil slit, sliding away from the pointer when wary.
      final slit = Rect.fromCenter(
        center: centre + Offset(awayDir * l.away * r * 0.7, 0),
        width: math.max(0.8, r * 0.35),
        height: h * 0.9,
      );
      canvas.drawOval(
          slit, Paint()..color = const Color(0xFF14100A).withOpacity(0.85));
    }
  }

  @override
  bool shouldRepaint(CatEyesPainter oldDelegate) =>
      oldDelegate.map.screen != map.screen ||
      oldDelegate.map.alignment != map.alignment ||
      oldDelegate.awayDir != awayDir ||
      oldDelegate.cfg != cfg;
}
