import 'package:flutter/material.dart';

import 'draw_kit.dart';
import 'slot_art.dart';

/// The spoon of flaxseed oil, in the `spoon` picture slot (aspect 1.6).
class SpoonArt extends StatelessWidget {
  const SpoonArt({super.key, required this.width, required this.height});

  final double width, height;

  @override
  Widget build(BuildContext context) => SlotArt(
        slot: 'spoon',
        width: width,
        height: height,
        fallback: const CustomPaint(painter: SpoonPainter()),
      );
}

/// The glass of elixir in Vodyanoy's window (26 Nov): the same goblet the
/// player filled at the pour. While the picture is missing, the old drawing
/// in the `elixir_glass` slot stands in. Its box is [aspect] wide to high.
class ElixirGlassArt extends StatelessWidget {
  const ElixirGlassArt({super.key, required this.width, required this.height});

  final double width, height;

  /// Width / height of the goblet pictures.
  static const double aspect = 294 / 640;

  static const String asset = 'assets/images/finale/brew/goblet_vodyanoy_full.webp';
  static const Key pictureKey = Key('give_glass_picture');

  @override
  Widget build(BuildContext context) => Image.asset(
        asset,
        key: pictureKey,
        width: width,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => SlotArt(
          slot: 'elixir_glass',
          width: width,
          height: height,
          fallback: const CustomPaint(painter: ElixirGlassPainter()),
        ),
      );
}

const Color _wood = Color(0xFFA9763F);
const Color _oil = Color(0xFFE8B730);

/// A wooden spoon, bowl on the left, holding a spoonful of golden oil.
class SpoonPainter extends CustomPainter {
  const SpoonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    contactShadow(canvas, Rect.fromLTWH(w * 0.1, h * 0.8, w * 0.8, h * 0.1));

    // The handle: a slim tapered wooden bar, lit from the top-left.
    final handle = Path()
      ..moveTo(w * 0.34, h * 0.40)
      ..lineTo(w * 0.96, h * 0.34)
      ..quadraticBezierTo(w * 0.99, h * 0.42, w * 0.96, h * 0.50)
      ..lineTo(w * 0.34, h * 0.56)
      ..close();
    final hb = handle.getBounds();
    canvas.drawPath(
        handle, Paint()..shader = bodyGradient(hb, _wood).createShader(hb));
    rim(canvas, handle, _wood);

    // The bowl.
    final bowl = Rect.fromLTWH(w * 0.04, h * 0.22, w * 0.42, h * 0.52);
    final bowlPath = Path()..addOval(bowl);
    canvas.drawOval(
        bowl,
        Paint()
          ..shader = bodyGradient(bowl, _wood, round: true).createShader(bowl));
    rim(canvas, bowlPath, _wood);
    specular(canvas, bowl, 0.25); // wood: a faint streak

    // The oil: lighter at the surface, with a thin bright meniscus.
    final oil = bowl.deflate(bowl.width * 0.1);
    canvas.drawOval(
      oil,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.5),
          colors: [
            Color.lerp(_oil, Colors.white, 0.45)!,
            _oil,
            Color.lerp(_oil, Colors.brown, 0.4)!,
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(oil),
    );
    canvas.drawArc(
      oil.deflate(oil.height * 0.05),
      3.4,
      2.2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.5
        ..color = Colors.white.withOpacity(0.8),
    );
  }

  @override
  bool shouldRepaint(SpoonPainter oldDelegate) => false;
}

const Color _elixir = Color(0xFF2FB87A);

/// A small tumbler of emerald elixir with a soft glow.
class ElixirGlassPainter extends CustomPainter {
  const ElixirGlassPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    contactShadow(canvas, Rect.fromLTWH(w * 0.2, h * 0.9, w * 0.6, h * 0.07));
    softGlow(canvas, Offset(w * 0.5, h * 0.55), w * 0.7, _elixir);

    final glass = Path()
      ..moveTo(w * 0.14, h * 0.10)
      ..lineTo(w * 0.86, h * 0.10)
      ..lineTo(w * 0.76, h * 0.90)
      ..quadraticBezierTo(w * 0.74, h * 0.95, w * 0.68, h * 0.95)
      ..lineTo(w * 0.32, h * 0.95)
      ..quadraticBezierTo(w * 0.26, h * 0.95, w * 0.24, h * 0.90)
      ..close();
    final gb = glass.getBounds();

    // The glass body is pale and see-through.
    canvas.drawPath(
      glass,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x66E6F4FF), Color(0x33203040), Color(0x55101820)],
        ).createShader(gb),
    );

    // The elixir inside: lighter at the top, a meniscus line.
    final level = h * 0.26;
    final liquid = Path()
      ..moveTo(w * 0.155, level)
      ..lineTo(w * 0.845, level)
      ..lineTo(w * 0.755, h * 0.89)
      ..quadraticBezierTo(w * 0.735, h * 0.93, w * 0.68, h * 0.93)
      ..lineTo(w * 0.32, h * 0.93)
      ..quadraticBezierTo(w * 0.265, h * 0.93, w * 0.245, h * 0.89)
      ..close();
    final lb = liquid.getBounds();
    canvas.drawPath(
      liquid,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(_elixir, Colors.white, 0.35)!,
            _elixir,
            Color.lerp(_elixir, Colors.black, 0.3)!,
          ],
        ).createShader(lb),
    );
    meniscus(canvas, Rect.fromLTWH(w * 0.16, level, w * 0.68, 3));

    rim(canvas, glass, const Color(0xFF8AA0B0), lit: true);
    specular(canvas, gb, 0.6);
  }

  @override
  bool shouldRepaint(ElixirGlassPainter oldDelegate) => false;
}
