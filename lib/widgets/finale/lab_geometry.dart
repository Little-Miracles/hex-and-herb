import 'package:flutter/material.dart';

import '../../data/yaga_road_config.dart' show Pt;
import '../hut_inside_effects.dart' show coverPoint;

/// Where [px] (a rectangle in pixels of the lab picture) lands on screen when
/// the picture is painted with BoxFit.cover and [alignment]. The same cover
/// transform as the backdrop, so things stay glued to their spot.
Rect labRectOnScreen(Size screen, double imageAspect, Alignment alignment,
    Rect px, Size picture) {
  final a = coverPoint(screen, imageAspect, alignment,
      Pt(px.left / picture.width, px.top / picture.height));
  final b = coverPoint(screen, imageAspect, alignment,
      Pt(px.right / picture.width, px.bottom / picture.height));
  return Rect.fromPoints(a, b);
}

/// Smallest side of a tappable zone, in logical pixels.
const double kMinHit = 44;
