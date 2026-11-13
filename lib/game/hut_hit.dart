import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment;


/// The picture-to-screen mapping of the hut: the picture covers the screen
/// (`BoxFit.cover`) and [alignment] is the view. It is the same transform as
/// `coverPoint`, so taps, glows and clips stay glued to the picture while it
/// glides.
class PictureMap {
  PictureMap(this.screen, this.alignment, this.picture);

  final Size screen;
  final Alignment alignment;

  /// Picture size in its own pixels.
  final Size picture;

  /// Screen pixels per picture pixel.
  double get scale =>
      math.max(screen.width / picture.width, screen.height / picture.height);

  Offset get origin => Offset(
        (screen.width - picture.width * scale) * (1 + alignment.x) / 2,
        (screen.height - picture.height * scale) * (1 + alignment.y) / 2,
      );

  Offset toScreen(Offset p) => origin + p * scale;

  Offset toPicture(Offset s) => (s - origin) / scale;

  Rect rectToScreen(Rect r) => Rect.fromPoints(toScreen(r.topLeft), toScreen(r.bottomRight));
}
