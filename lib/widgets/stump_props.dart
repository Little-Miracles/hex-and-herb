import 'package:flutter/material.dart';

import '../data/scene_data.dart';
import 'cover_frames.dart';
import 'crossroads_props.dart';
import 'wick_flame.dart';

/// The candle and the two small jack-o'-lanterns of the stump, drawn in code
/// IN FRONT of the waiting guest (he would hide the painted ones). Anchors
/// and sizes come from `stump_props` in `crossroads.json`.
class StumpProps extends StatelessWidget {
  const StumpProps({
    super.key,
    required this.props,
    required this.flicker,
    required this.glow,
  });

  final Map<String, StumpProp> props;
  final Animation<double> flicker;
  final Animation<double> glow;

  /// Candle box width / height (the painted candle is about 0.4).
  static const double candleAspect = 0.4;

  /// The wick tip, as a fraction of the candle box height from the top.
  static const double wickFy = 0.06;

  /// The pumpkin fills 0.6 of its painter box in height; its bottom is at
  /// 0.835 of the box.
  static const double _pumpkinFill = 0.6;
  static const double _pumpkinBase = 0.835;

  static const Key candleKey = ValueKey('stump_candle');
  static const Key pumpkinLeftKey = ValueKey('stump_pumpkin_left');
  static const Key pumpkinRightKey = ValueKey('stump_pumpkin_right');

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(builder: (context, c) {
        final mapper = CoverMapper(Size(c.maxWidth, c.maxHeight));
        final children = <Widget>[];
        for (final id in const ['pumpkin_left', 'pumpkin_right']) {
          final p = props[id];
          if (p == null) continue;
          final at = mapper.toScreen(p.x, p.y);
          final s = p.size * mapper.side / _pumpkinFill;
          children.add(Positioned(
            key: id == 'pumpkin_left' ? pumpkinLeftKey : pumpkinRightKey,
            left: at.dx - s / 2,
            top: at.dy - s * _pumpkinBase,
            width: s,
            height: s,
            child: SmallPumpkin(glow: glow),
          ));
        }
        final candle = props['candle'];
        if (candle != null) {
          final at = mapper.toScreen(candle.x, candle.y);
          final h = candle.size * mapper.side;
          final w = h * candleAspect;
          children.add(Positioned(
            key: candleKey,
            left: at.dx - w / 2,
            top: at.dy - h,
            width: w,
            height: h,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const Positioned.fill(
                    child: CustomPaint(painter: _CandlePainter())),
                Positioned.fill(
                  child: WickFlame(
                    fx: 0.5,
                    fy: wickFy,
                    flicker: flicker,
                    // Flame height as a fraction of the box width (the
                    // painted flame is about 0.7 of the candle width).
                    heightFraction: 0.75,
                  ),
                ),
              ],
            ),
          ));
        }
        return Stack(clipBehavior: Clip.none, children: children);
      }),
    );
  }
}

/// An ivory wax candle: a stick, a soft top, one drip and a short wick.
class _CandlePainter extends CustomPainter {
  const _CandlePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final top = h * StumpProps.wickFy + h * 0.08;
    final body = Rect.fromLTRB(w * 0.1, top, w * 0.9, h);
    final wax = RRect.fromRectAndRadius(body, Radius.circular(w * 0.18));
    canvas.drawRRect(
      wax,
      Paint()
        ..shader = const LinearGradient(colors: [
          Color(0xFFDCCDA6),
          Color(0xFFF3E7C9),
          Color(0xFFC9B58A),
        ]).createShader(body),
    );
    canvas.drawOval(
      Rect.fromLTRB(w * 0.1, top - w * 0.12, w * 0.9, top + w * 0.12),
      Paint()..color = const Color(0xFFF3E7C9),
    );
    // A drip.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.62, top, w * 0.14, h * 0.28),
        Radius.circular(w * 0.07),
      ),
      Paint()..color = const Color(0xFFF3E7C9),
    );
    // Wick.
    canvas.drawLine(
      Offset(w * 0.5, top),
      Offset(w * 0.5, h * StumpProps.wickFy),
      Paint()
        ..color = const Color(0xFF2B1B0E)
        ..strokeWidth = w * 0.07
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_CandlePainter old) => false;
}
