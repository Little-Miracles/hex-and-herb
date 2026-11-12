import 'dart:math' as math;

import 'package:flutter/material.dart';

// Everything here is drawn in code: the jars, pot, bowl, box and board of
// Baba Yaga's kitchen, the marjoram bundle and the herbal vial, and the two
// bottles of the Magician's lab (flaxseed oil, maple syrup). Warm colours,
// a little dust, no pictures.

Paint _fill(Color c) => Paint()..color = c;

Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round;

/// A soft shadow on the table under a vessel.
void _shadow(Canvas canvas, Size s, {double width = 0.8, double y = 0.97}) {
  canvas.drawOval(
      Rect.fromCenter(
          center: Offset(s.width / 2, s.height * y),
          width: s.width * width,
          height: s.height * 0.08),
      Paint()
        ..color = const Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
}

// ---------------------------------------------------------------------------
// Jars
// ---------------------------------------------------------------------------

enum JarShape { potBelly, tall, squat, round, flask, wide, slim, apothecary }

enum JarLid { cork, cloth }

class _JarSpec {
  const _JarSpec(this.aspect, this.neck, this.ny, this.sy, this.by, this.bot,
      this.bw);
  final double aspect; // height / width
  final double neck; // half neck width, fraction of width
  final double ny; // neck top, fraction of height
  final double sy; // shoulder control
  final double by; // widest point
  final double bot; // bottom
  final double bw; // half body width, fraction of width
}

const Map<JarShape, _JarSpec> _jarSpecs = {
  JarShape.potBelly: _JarSpec(1.25, .18, .20, .24, .60, .96, .46),
  JarShape.tall: _JarSpec(1.90, .22, .14, .18, .40, .97, .34),
  JarShape.squat: _JarSpec(.95, .30, .22, .26, .60, .95, .47),
  JarShape.round: _JarSpec(1.15, .20, .22, .26, .58, .95, .45),
  JarShape.flask: _JarSpec(1.50, .15, .20, .50, .72, .96, .45),
  JarShape.wide: _JarSpec(1.05, .34, .20, .22, .50, .95, .46),
  JarShape.slim: _JarSpec(2.00, .20, .12, .14, .35, .97, .26),
  JarShape.apothecary: _JarSpec(1.50, .27, .18, .22, .45, .96, .38),
};

/// Where the painted bottom of a jar is, as a fraction of its height (the
/// rest is the soft shadow below the glass).
double jarBottomFraction(JarShape shape) => _jarSpecs[shape]!.bot;

/// A glass jar with a cork or a cloth-and-string lid. [child] (an ingredient
/// picture) sits inside it. A little dust, and a cobweb if [cobweb] is set.
class GlassJar extends StatelessWidget {
  const GlassJar({
    super.key,
    required this.shape,
    this.lid = JarLid.cork,
    this.tint = const Color(0xFFBCD6C4),
    this.width = 80,
    this.child,
    this.cobweb = false,
  });

  final JarShape shape;
  final JarLid lid;
  final Color tint;
  final double width;
  final Widget? child;
  final bool cobweb;

  /// Height for a [width], so a layout can reserve the room.
  static double heightFor(JarShape shape, double width) =>
      width * _jarSpecs[shape]!.aspect;

  @override
  Widget build(BuildContext context) {
    final spec = _jarSpecs[shape]!;
    final h = width * spec.aspect;
    final inner = Rect.fromLTRB(
      width * (0.5 - spec.bw * 0.78),
      h * (spec.by - (spec.by - spec.sy) * 0.2),
      width * (0.5 + spec.bw * 0.78),
      h * (spec.bot - 0.03),
    );
    return SizedBox(
      width: width,
      height: h,
      child: Stack(children: [
        if (child != null)
          Positioned.fromRect(
            rect: inner,
            child: FittedBox(fit: BoxFit.contain, child: child),
          ),
        Positioned.fill(
          child: CustomPaint(
            painter: JarPainter(shape, lid, tint, cobweb),
          ),
        ),
      ]),
    );
  }
}

class JarPainter extends CustomPainter {
  const JarPainter(this.shape, this.lid, this.tint, this.cobweb);
  final JarShape shape;
  final JarLid lid;
  final Color tint;
  final bool cobweb;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final sp = _jarSpecs[shape]!;
    final w = s.width, h = s.height, cx = w / 2;
    final nw = sp.neck * w, bw = sp.bw * w;
    final ny = sp.ny * h, sy = sp.sy * h, by = sp.by * h, bot = sp.bot * h;

    _shadow(canvas, s, width: sp.bw * 2 + 0.1);

    final body = Path()
      ..moveTo(cx - nw, ny)
      ..cubicTo(cx - nw, sy, cx - bw, sy, cx - bw, by)
      ..cubicTo(cx - bw, by + (bot - by) * .6, cx - bw * .85, bot,
          cx - bw * .6, bot)
      ..lineTo(cx + bw * .6, bot)
      ..cubicTo(cx + bw * .85, bot, cx + bw, by + (bot - by) * .6, cx + bw, by)
      ..cubicTo(cx + bw, sy, cx + nw, sy, cx + nw, ny)
      ..close();

    // Glass: left light, right darker, warm candle light from the right.
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(colors: [
          tint.withOpacity(0.22),
          tint.withOpacity(0.38),
          const Color(0xFF3A2410).withOpacity(0.16),
        ]).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(
      body,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.9, 0.2),
          radius: 0.9,
          colors: [Color(0x33FFB45A), Color(0x00FFB45A)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(body, _stroke(tint.withOpacity(0.85), 1.6));

    // Dust: a few pale specks, the same every time for one shape.
    final rnd = math.Random(shape.index + 3);
    final dust = _fill(const Color(0x30E8D8B0));
    for (var i = 0; i < 14; i++) {
      canvas.drawCircle(
          Offset(cx + (rnd.nextDouble() - .5) * bw * 1.7,
              by + (rnd.nextDouble() - .2) * (bot - by) * .9),
          0.6 + rnd.nextDouble() * 0.9,
          dust);
    }
    // Shine on the left side.
    canvas.drawLine(Offset(cx - bw * .72, by - (by - sy) * .2),
        Offset(cx - bw * .72, bot - (bot - by) * .25),
        _stroke(Colors.white.withOpacity(0.38), w * 0.035));

    _drawLid(canvas, s, sp);
    if (cobweb) _drawCobweb(canvas, s, sp);
  }

  void _drawLid(Canvas canvas, Size s, _JarSpec sp) {
    final w = s.width, h = s.height, cx = w / 2;
    final nw = sp.neck * w, ny = sp.ny * h;
    if (lid == JarLid.cork) {
      final r = RRect.fromRectAndRadius(
          Rect.fromLTRB(cx - nw - w * .02, ny - h * .10, cx + nw + w * .02,
              ny + h * .015),
          Radius.circular(w * .03));
      canvas.drawRRect(
          r,
          Paint()
            ..shader = const LinearGradient(
                    colors: [Color(0xFFC79B63), Color(0xFF8F6A3C)])
                .createShader(r.outerRect));
      final rnd = math.Random(5);
      for (var i = 0; i < 8; i++) {
        canvas.drawCircle(
            Offset(r.left + rnd.nextDouble() * r.width,
                r.top + rnd.nextDouble() * r.height),
            0.8,
            _fill(const Color(0x553A2410)));
      }
    } else {
      final top = ny - h * .09;
      final bottom = ny + h * .05;
      final half = nw + w * .06;
      final cloth = Path()..moveTo(cx - nw * .8, top);
      cloth.quadraticBezierTo(cx, top - h * .03, cx + nw * .8, top);
      cloth.lineTo(cx + half, bottom);
      const bumps = 5;
      for (var i = 0; i < bumps; i++) {
        final x0 = cx + half - (2 * half) * i / bumps;
        final x1 = cx + half - (2 * half) * (i + 1) / bumps;
        cloth.quadraticBezierTo((x0 + x1) / 2, bottom + h * .035, x1, bottom);
      }
      cloth.close();
      canvas.drawPath(cloth, _fill(const Color(0xFFE9DCC0)));
      canvas.drawPath(cloth, _stroke(const Color(0xFF9C8B66), 1));
      // Twine, two turns and a knot.
      final tw = _stroke(const Color(0xFF7A5A32), w * .02);
      final ty = ny + h * .012;
      canvas.drawLine(Offset(cx - nw, ty), Offset(cx + nw, ty), tw);
      canvas.drawLine(Offset(cx - nw, ty + h * .02), Offset(cx + nw, ty + h * .02), tw);
      canvas.drawCircle(Offset(cx + nw * .4, ty + h * .01), w * .02,
          _fill(const Color(0xFF7A5A32)));
    }
  }

  void _drawCobweb(Canvas canvas, Size s, _JarSpec sp) {
    final p = _stroke(Colors.white.withOpacity(0.5), 0.8);
    final corner = Offset(s.width * .96, s.height * sp.ny);
    const spokes = 4;
    for (var i = 0; i < spokes; i++) {
      final a = math.pi * (0.55 + 0.12 * i);
      canvas.drawLine(corner,
          corner + Offset(math.cos(a), math.sin(a)) * s.width * .45, p);
    }
    for (var r = 1.0; r <= 3; r++) {
      final path = Path();
      for (var i = 0; i < spokes; i++) {
        final a = math.pi * (0.55 + 0.12 * i);
        final pt = corner +
            Offset(math.cos(a), math.sin(a)) * s.width * .13 * r;
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(JarPainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.lid != lid ||
      oldDelegate.tint != tint ||
      oldDelegate.cobweb != cobweb;
}

// ---------------------------------------------------------------------------
// Clay pot, wooden bowl, carved box
// ---------------------------------------------------------------------------

/// A round clay pot with two little ears.
class ClayPot extends StatelessWidget {
  const ClayPot({super.key, this.width = 120});
  final double width;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(width, width * .85), painter: const ClayPotPainter());
}

class ClayPotPainter extends CustomPainter {
  const ClayPotPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final w = s.width, h = s.height;
    _shadow(canvas, s);
    final body = Path()
      ..moveTo(.2 * w, .22 * h)
      ..cubicTo(0, .35 * h, .02 * w, .9 * h, .3 * w, .96 * h)
      ..lineTo(.7 * w, .96 * h)
      ..cubicTo(.98 * w, .9 * h, w, .35 * h, .8 * w, .22 * h)
      ..close();
    // Ears.
    for (final x in [.07 * w, .93 * w]) {
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(x, .45 * h), width: .14 * w, height: .2 * h),
          _stroke(const Color(0xFF8A4326), w * .035));
    }
    canvas.drawPath(
        body,
        Paint()
          ..shader = const LinearGradient(colors: [
            Color(0xFFC2704A),
            Color(0xFFA25230),
            Color(0xFF7A3A20),
          ]).createShader(Rect.fromLTWH(0, 0, w, h)));
    // A band of little zigzags and two lines.
    final band = _stroke(const Color(0x66401C0E), 1.4);
    canvas.drawArc(Rect.fromLTRB(.03 * w, .1 * h, .97 * w, .9 * h), .35, 2.4,
        false, band);
    final zig = Path()..moveTo(.12 * w, .52 * h);
    for (var i = 1; i <= 12; i++) {
      zig.lineTo(.12 * w + i * .065 * w, (i.isEven ? .52 : .58) * h);
    }
    canvas.drawPath(zig, _stroke(const Color(0xAAF0D9A8), 1.6));
    canvas.drawLine(Offset(.1 * w, .44 * h), Offset(.9 * w, .44 * h), band);
    canvas.drawLine(Offset(.12 * w, .66 * h), Offset(.88 * w, .66 * h), band);
    // Shine.
    canvas.drawArc(Rect.fromLTRB(.1 * w, .3 * h, .5 * w, .85 * h), 2.5, 1.0,
        false, _stroke(Colors.white.withOpacity(.22), w * .03));
    // Rim and the dark mouth.
    canvas.drawOval(Rect.fromLTRB(.14 * w, .1 * h, .86 * w, .34 * h),
        _fill(const Color(0xFF9A4F2E)));
    canvas.drawOval(Rect.fromLTRB(.19 * w, .14 * h, .81 * w, .3 * h),
        _fill(const Color(0xFF2B1810)));
  }

  @override
  bool shouldRepaint(ClayPotPainter oldDelegate) => false;
}

/// A carved wooden bowl.
class WoodenBowl extends StatelessWidget {
  const WoodenBowl({super.key, this.width = 120});
  final double width;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(width, width * .6), painter: const WoodenBowlPainter());
}

class WoodenBowlPainter extends CustomPainter {
  const WoodenBowlPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final w = s.width, h = s.height;
    _shadow(canvas, s, width: .7, y: .96);
    final body = Path()
      ..moveTo(.02 * w, .27 * h)
      ..cubicTo(.05 * w, .9 * h, .3 * w, .97 * h, .5 * w, .97 * h)
      ..cubicTo(.7 * w, .97 * h, .95 * w, .9 * h, .98 * w, .27 * h)
      ..close();
    canvas.drawPath(
        body,
        Paint()
          ..shader = const LinearGradient(colors: [
            Color(0xFFC08A52),
            Color(0xFF9A6636),
            Color(0xFF6F4423),
          ]).createShader(Rect.fromLTWH(0, 0, w, h)));
    // Grain.
    final grain = _stroke(const Color(0x33401F0A), 1);
    for (var i = 0; i < 5; i++) {
      canvas.drawArc(
          Rect.fromLTRB(.08 * w + i * .02 * w, .1 * h, .92 * w - i * .02 * w,
              .55 * h + i * .09 * h),
          .3,
          2.5,
          false,
          grain);
    }
    // Carved zigzag under the rim.
    final zig = Path()..moveTo(.1 * w, .5 * h);
    for (var i = 1; i <= 16; i++) {
      zig.lineTo(.1 * w + i * .05 * w, (i.isEven ? .5 : .58) * h);
    }
    canvas.drawPath(zig, _stroke(const Color(0xAA3F2410), 1.6));
    // Rim and the dark inside.
    canvas.drawOval(Rect.fromLTRB(.02 * w, .12 * h, .98 * w, .44 * h),
        _fill(const Color(0xFFB07B45)));
    canvas.drawOval(Rect.fromLTRB(.07 * w, .16 * h, .93 * w, .4 * h),
        _fill(const Color(0xFF3B2312)));
  }

  @override
  bool shouldRepaint(WoodenBowlPainter oldDelegate) => false;
}

/// A small carved wooden box with a lid. [lidOpen] 0 (shut) to 1 (open);
/// [glow] 0 to 1 is the green light that leaks through the cracks.
class CarvedBox extends StatelessWidget {
  const CarvedBox({super.key, this.width = 120, this.lidOpen = 0, this.glow = 0});
  final double width;
  final double lidOpen;
  final double glow;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(width, width * .9),
      painter: CarvedBoxPainter(lidOpen: lidOpen, glow: glow));
}

class CarvedBoxPainter extends CustomPainter {
  const CarvedBoxPainter({this.lidOpen = 0, this.glow = 0});
  final double lidOpen;
  final double glow;

  static const Color _green = Color(0xFF6BFF8A);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final w = s.width, h = s.height;
    final open = lidOpen.clamp(0.0, 1.0);
    final g = glow.clamp(0.0, 1.0);
    _shadow(canvas, s, width: .9);
    if (g > 0) {
      canvas.drawCircle(
          Offset(w / 2, h * .62),
          w * .62,
          Paint()
            ..shader = RadialGradient(colors: [
              _green.withOpacity(.35 * g),
              _green.withOpacity(0),
            ]).createShader(Rect.fromCircle(
                center: Offset(w / 2, h * .62), radius: w * .62)));
    }
    final bodyRect = Rect.fromLTRB(.08 * w, .5 * h, .92 * w, .96 * h);
    final body = RRect.fromRectAndRadius(bodyRect, Radius.circular(w * .04));
    canvas.drawRRect(
        body,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF8B5A2F), Color(0xFF5E3B1E)])
              .createShader(bodyRect));
    // Planks and carvings.
    final seam = [bodyRect.top + bodyRect.height * .34, bodyRect.top + bodyRect.height * .68];
    for (final y in seam) {
      canvas.drawLine(Offset(bodyRect.left, y), Offset(bodyRect.right, y),
          _stroke(const Color(0xAA2B160A), 1.4));
    }
    final carve = _stroke(const Color(0x99D8A867), 1.2);
    final c = Offset(w / 2, bodyRect.center.dy + h * .03);
    canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - h * .1)
          ..lineTo(c.dx + w * .1, c.dy)
          ..lineTo(c.dx, c.dy + h * .1)
          ..lineTo(c.dx - w * .1, c.dy)
          ..close(),
        carve);
    canvas.drawCircle(c, w * .03, carve);
    for (final dx in [-1.0, 1.0]) {
      canvas.drawArc(
          Rect.fromCenter(
              center: c + Offset(dx * w * .27, 0), width: w * .2, height: h * .16),
          dx < 0 ? 1.2 : -2.0,
          2.6,
          false,
          carve);
    }
    // Cracks glow along the planks and the lid seam.
    if (g > 0) {
      final cracks = [...seam, bodyRect.top + 1];
      for (final y in cracks) {
        canvas.drawLine(
            Offset(bodyRect.left + 3, y),
            Offset(bodyRect.right - 3, y),
            Paint()
              ..color = _green.withOpacity(.8 * g)
              ..strokeWidth = 3
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
        canvas.drawLine(Offset(bodyRect.left + 3, y),
            Offset(bodyRect.right - 3, y), _stroke(Colors.white.withOpacity(.7 * g), 1));
      }
    }
    // Inside, seen when the lid is up.
    if (open > 0) {
      canvas.drawOval(
          Rect.fromLTRB(.1 * w, .46 * h, .9 * w, .56 * h),
          _fill(Color.lerp(const Color(0xFF1B0F07), const Color(0xFF2E7D32), g)!));
    }
    // The lid turns about its left edge.
    final lid = RRect.fromRectAndRadius(
        Rect.fromLTRB(.04 * w, .32 * h, .96 * w, .52 * h),
        Radius.circular(w * .05));
    canvas.save();
    final hinge = Offset(.04 * w, .52 * h);
    canvas.translate(hinge.dx, hinge.dy);
    canvas.rotate(-open * 0.45);
    canvas.translate(-hinge.dx, -hinge.dy);
    canvas.drawRRect(
        lid,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFA06A38), Color(0xFF714523)])
              .createShader(lid.outerRect));
    canvas.drawLine(Offset(lid.left + w * .08, lid.center.dy),
        Offset(lid.right - w * .08, lid.center.dy), carve);
    // The clasp.
    canvas.drawCircle(Offset(w / 2, lid.bottom - h * .02), w * .035,
        _fill(const Color(0xFFD9B04A)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(CarvedBoxPainter oldDelegate) =>
      oldDelegate.lidOpen != lidOpen || oldDelegate.glow != glow;
}

// ---------------------------------------------------------------------------
// Cutting board and knife
// ---------------------------------------------------------------------------

/// A rustic cutting board with a handle. [child] lies on it.
class CuttingBoard extends StatelessWidget {
  const CuttingBoard({super.key, this.width = 300, this.child});
  final double width;
  final Widget? child;

  static double heightFor(double width) => width * .56;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: heightFor(width),
        child: CustomPaint(painter: const CuttingBoardPainter(), child: child),
      );
}

class CuttingBoardPainter extends CustomPainter {
  const CuttingBoardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final w = s.width, h = s.height;
    final board = RRect.fromRectAndRadius(
        Rect.fromLTRB(0, 0, .88 * w, h), Radius.circular(h * .1));
    final handle = RRect.fromRectAndRadius(
        Rect.fromLTRB(.84 * w, .36 * h, w, .64 * h), Radius.circular(h * .1));
    canvas.drawRRect(
        board.shift(Offset(0, h * .03)), _fill(const Color(0x55000000)));
    for (final r in [board, handle]) {
      canvas.drawRRect(
          r,
          Paint()
            ..shader = const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFD2A46A), Color(0xFFB07C45)])
                .createShader(Rect.fromLTWH(0, 0, w, h)));
    }
    canvas.drawRRect(board, _stroke(const Color(0xFF7B4F27), 2));
    canvas.drawCircle(Offset(.94 * w, .5 * h), h * .05,
        _fill(const Color(0xFF3B2312)));
    // Grain and old knife marks.
    final rnd = math.Random(11);
    final grain = _stroke(const Color(0x30502A10), 1);
    for (var i = 0; i < 9; i++) {
      final y = h * (.08 + i * .105);
      final p = Path()..moveTo(w * .03, y);
      p.cubicTo(w * .25, y + (rnd.nextDouble() - .5) * h * .08, w * .55,
          y + (rnd.nextDouble() - .5) * h * .08, w * .85, y);
      canvas.drawPath(p, grain);
    }
    final marks = _stroke(const Color(0x40401C08), .8);
    for (var i = 0; i < 6; i++) {
      final x = w * (.1 + rnd.nextDouble() * .6);
      final y = h * (.15 + rnd.nextDouble() * .7);
      canvas.drawLine(Offset(x, y), Offset(x + w * .08, y + h * .05), marks);
    }
  }

  @override
  bool shouldRepaint(CuttingBoardPainter oldDelegate) => false;
}

/// A kitchen knife pointing right.
class Knife extends StatelessWidget {
  const Knife({super.key, this.length = 120});
  final double length;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(length, length * .3), painter: const KnifePainter());
}

class KnifePainter extends CustomPainter {
  const KnifePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final w = s.width, h = s.height;
    final blade = Path()
      ..moveTo(.3 * w, .22 * h)
      ..lineTo(.9 * w, .22 * h)
      ..quadraticBezierTo(.99 * w, .3 * h, w, .78 * h)
      ..lineTo(.3 * w, .78 * h)
      ..close();
    canvas.drawPath(
        blade,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFF1F3F6), Color(0xFF9AA1AB)])
              .createShader(Rect.fromLTWH(0, 0, w, h)));
    canvas.drawLine(Offset(.32 * w, .72 * h), Offset(.97 * w, .74 * h),
        _stroke(Colors.white.withOpacity(.8), 1));
    final grip = RRect.fromRectAndRadius(
        Rect.fromLTRB(0, .24 * h, .32 * w, .76 * h), Radius.circular(h * .18));
    canvas.drawRRect(grip, _fill(const Color(0xFF4B2E18)));
    for (final x in [.08 * w, .22 * w]) {
      canvas.drawCircle(Offset(x, .5 * h), h * .06, _fill(const Color(0xFFD9B04A)));
    }
  }

  @override
  bool shouldRepaint(KnifePainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// Marjoram, the herbal vial
// ---------------------------------------------------------------------------

/// A small bunch of marjoram: stems with green oval leaves, tied with twine.
/// There is no picture of marjoram, so this stands in for it everywhere.
class MarjoramBundle extends StatelessWidget {
  const MarjoramBundle({super.key, this.size = 64});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const MarjoramPainter());
}

class MarjoramPainter extends CustomPainter {
  const MarjoramPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final w = s.width, h = s.height;
    final rnd = math.Random(21);
    const greens = [Color(0xFF5E9A3A), Color(0xFF7DB84A), Color(0xFF4A8030)];
    const stems = 7;
    for (var i = 0; i < stems; i++) {
      final k = i - (stems - 1) / 2;
      final bottom = Offset(w * (.5 + k * .02), h * .96);
      final top = Offset(w * (.5 + k * .115), h * (.12 + k.abs() * .045));
      final ctrl = Offset((bottom.dx + top.dx) / 2 + k * w * .03,
          (bottom.dy + top.dy) / 2);
      final stem = Path()
        ..moveTo(bottom.dx, bottom.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, top.dx, top.dy);
      canvas.drawPath(stem, _stroke(const Color(0xFF6B5A2E), w * .02));
      // Pairs of oval leaves going up the stem.
      for (var t = .3; t <= .98; t += .12) {
        final p = _quad(bottom, ctrl, top, t);
        final d = _quad(bottom, ctrl, top, t + .02) - p;
        final a = math.atan2(d.dy, d.dx);
        for (final side in [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(p.dx, p.dy);
          canvas.rotate(a + side * (.8 + rnd.nextDouble() * .3));
          canvas.drawOval(
              Rect.fromLTWH(0, -w * .028, w * .13, w * .056),
              _fill(greens[rnd.nextInt(greens.length)]));
          canvas.restore();
        }
      }
      // A tiny pale flower cluster at the tip.
      canvas.drawCircle(top, w * .028, _fill(const Color(0xFFF4EBD8)));
    }
    // The twine: two turns and a knot.
    final twine = _stroke(const Color(0xFFD9C08A), w * .05);
    canvas.drawLine(Offset(w * .3, h * .68), Offset(w * .7, h * .66), twine);
    canvas.drawLine(Offset(w * .3, h * .74), Offset(w * .7, h * .72),
        _stroke(const Color(0xFFBFA46C), w * .04));
    canvas.drawCircle(
        Offset(w * .56, h * .7), w * .045, _fill(const Color(0xFFD9C08A)));
  }

  static Offset _quad(Offset a, Offset c, Offset b, double t) {
    final u = 1 - t;
    return a * (u * u) + c * (2 * u * t) + b * (t * t);
  }

  @override
  bool shouldRepaint(MarjoramPainter oldDelegate) => false;
}

/// A small vial of green herbal base.
class HerbVial extends StatelessWidget {
  const HerbVial({super.key, this.size = 64});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const HerbVialPainter());
}

class HerbVialPainter extends CustomPainter {
  const HerbVialPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final w = s.width, h = s.height;
    canvas.drawCircle(
        Offset(w / 2, h * .62),
        w * .46,
        Paint()
          ..shader = const RadialGradient(colors: [
            Color(0x556BFF8A),
            Color(0x006BFF8A),
          ]).createShader(
              Rect.fromCircle(center: Offset(w / 2, h * .62), radius: w * .46)));
    final glass = Path()
      ..moveTo(.42 * w, .2 * h)
      ..lineTo(.42 * w, .4 * h)
      ..cubicTo(.2 * w, .45 * h, .16 * w, .9 * h, .5 * w, .92 * h)
      ..cubicTo(.84 * w, .9 * h, .8 * w, .45 * h, .58 * w, .4 * h)
      ..lineTo(.58 * w, .2 * h)
      ..close();
    canvas.save();
    canvas.clipPath(glass);
    canvas.drawRect(Rect.fromLTRB(0, .55 * h, w, h),
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF8BE05A), Color(0xFF2E8B3E)])
              .createShader(Rect.fromLTRB(0, .55 * h, w, h)));
    canvas.restore();
    canvas.drawPath(glass, _stroke(const Color(0xCCDDEEE0), 1.6));
    canvas.drawArc(Rect.fromLTRB(.24 * w, .5 * h, .5 * w, .82 * h), 2.4, 1,
        false, _stroke(Colors.white.withOpacity(.6), w * .03));
    final cork = RRect.fromRectAndRadius(
        Rect.fromLTRB(.39 * w, .08 * h, .61 * w, .22 * h), Radius.circular(w * .03));
    canvas.drawRRect(cork, _fill(const Color(0xFFA9783E)));
  }

  @override
  bool shouldRepaint(HerbVialPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// The Magician's two bottles (not placed in any scene yet)
// ---------------------------------------------------------------------------

/// A slim golden bottle of flaxseed oil with a cork and a flax flower.
class FlaxseedOilBottle extends StatelessWidget {
  const FlaxseedOilBottle({super.key, this.width = 56});
  final double width;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(width, width * 2.8), painter: const FlaxBottlePainter());
}

class FlaxBottlePainter extends CustomPainter {
  const FlaxBottlePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final w = s.width, h = s.height;
    _shadow(canvas, s, width: .8, y: .985);
    final glass = Path()
      ..moveTo(.38 * w, .1 * h)
      ..lineTo(.38 * w, .27 * h)
      ..cubicTo(.38 * w, .33 * h, .16 * w, .32 * h, .16 * w, .4 * h)
      ..lineTo(.16 * w, .95 * h)
      ..quadraticBezierTo(.16 * w, .98 * h, .22 * w, .98 * h)
      ..lineTo(.78 * w, .98 * h)
      ..quadraticBezierTo(.84 * w, .98 * h, .84 * w, .95 * h)
      ..lineTo(.84 * w, .4 * h)
      ..cubicTo(.84 * w, .32 * h, .62 * w, .33 * h, .62 * w, .27 * h)
      ..lineTo(.62 * w, .1 * h)
      ..close();
    canvas.drawPath(
        glass,
        Paint()
          ..shader = const LinearGradient(colors: [
            Color(0xFFF2C75A),
            Color(0xFFE0A526),
            Color(0xFFB57A14),
          ]).createShader(Rect.fromLTWH(0, 0, w, h)));
    canvas.drawPath(glass, _stroke(const Color(0xFF8A5E10), 1.4));
    canvas.drawLine(Offset(.24 * w, .44 * h), Offset(.24 * w, .9 * h),
        _stroke(Colors.white.withOpacity(.45), w * .05));
    // Cork.
    final cork = RRect.fromRectAndRadius(
        Rect.fromLTRB(.35 * w, .02 * h, .65 * w, .12 * h), Radius.circular(w * .04));
    canvas.drawRRect(cork, _fill(const Color(0xFFB88A52)));
    // The flax flower: green stem, five pale blue petals, a yellow heart.
    final c = Offset(w * .5, h * .62);
    canvas.drawPath(
        Path()
          ..moveTo(w * .5, h * .9)
          ..quadraticBezierTo(w * .56, h * .78, w * .5, h * .67),
        _stroke(const Color(0xFF3C7A2C), w * .035));
    canvas.drawOval(
        Rect.fromLTWH(w * .5, h * .78, w * .14, w * .06), _fill(const Color(0xFF4E9A38)));
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * w * .1,
          w * .09, _fill(const Color(0xFF9CC3F2)));
    }
    canvas.drawCircle(c, w * .05, _fill(const Color(0xFFF7D548)));
  }

  @override
  bool shouldRepaint(FlaxBottlePainter oldDelegate) => false;
}

/// A pot-bellied amber jar of maple syrup with a maple leaf on it.
class MapleSyrupJar extends StatelessWidget {
  const MapleSyrupJar({super.key, this.width = 90});
  final double width;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(width, width * 1.15), painter: const MapleJarPainter());
}

class MapleJarPainter extends CustomPainter {
  const MapleJarPainter();

  /// Right half of a maple leaf, top to stem, as fractions of the leaf size.
  static const List<Offset> _half = [
    Offset(0.0, -1.0),
    Offset(0.15, -0.68),
    Offset(0.36, -0.78),
    Offset(0.30, -0.40),
    Offset(0.66, -0.55),
    Offset(0.56, -0.25),
    Offset(0.90, -0.15),
    Offset(0.60, 0.12),
    Offset(0.68, 0.32),
    Offset(0.30, 0.26),
    Offset(0.05, 0.42),
  ];

  /// A maple leaf of [r] around [c].
  static Path leaf(Offset c, double r) {
    final p = Path()..moveTo(c.dx, c.dy + _half.first.dy * r);
    for (final o in _half.skip(1)) {
      p.lineTo(c.dx + o.dx * r, c.dy + o.dy * r);
    }
    for (final o in _half.reversed.skip(1)) {
      p.lineTo(c.dx - o.dx * r, c.dy + o.dy * r);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size;
    final w = s.width, h = s.height;
    _shadow(canvas, s, width: .85);
    final body = Path()
      ..moveTo(.32 * w, .2 * h)
      ..cubicTo(.32 * w, .3 * h, .06 * w, .3 * h, .06 * w, .62 * h)
      ..cubicTo(.06 * w, .9 * h, .2 * w, .96 * h, .5 * w, .96 * h)
      ..cubicTo(.8 * w, .96 * h, .94 * w, .9 * h, .94 * w, .62 * h)
      ..cubicTo(.94 * w, .3 * h, .68 * w, .3 * h, .68 * w, .2 * h)
      ..close();
    canvas.drawPath(
        body,
        Paint()
          ..shader = const LinearGradient(colors: [
            Color(0xFFE79A33),
            Color(0xFFC77A1C),
            Color(0xFF8E4F10),
          ]).createShader(Rect.fromLTWH(0, 0, w, h)));
    canvas.drawPath(body, _stroke(const Color(0xFF6B3A0C), 1.5));
    canvas.drawArc(Rect.fromLTRB(.12 * w, .4 * h, .4 * w, .85 * h), 2.4, 1.0,
        false, _stroke(Colors.white.withOpacity(.4), w * .03));
    // Lid.
    final lid = RRect.fromRectAndRadius(
        Rect.fromLTRB(.28 * w, .06 * h, .72 * w, .22 * h), Radius.circular(w * .04));
    canvas.drawRRect(lid, _fill(const Color(0xFF4F3320)));
    canvas.drawLine(Offset(.3 * w, .12 * h), Offset(.7 * w, .12 * h),
        _stroke(const Color(0x55FFFFFF), 1));
    // Label with the leaf.
    final label = RRect.fromRectAndRadius(
        Rect.fromLTRB(.26 * w, .4 * h, .74 * w, .8 * h), Radius.circular(w * .05));
    canvas.drawRRect(label, _fill(const Color(0xFFF1E3C0)));
    canvas.drawRRect(label, _stroke(const Color(0xFF9C8460), 1));
    canvas.drawPath(leaf(Offset(w * .5, h * .58), w * .14),
        _fill(const Color(0xFFC4381A)));
    canvas.drawLine(Offset(w * .5, h * .58 + w * .14 * .4),
        Offset(w * .5, h * .58 + w * .14 * .9),
        _stroke(const Color(0xFF8A2410), w * .015));
  }

  @override
  bool shouldRepaint(MapleJarPainter oldDelegate) => false;
}
