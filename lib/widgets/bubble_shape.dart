import 'dart:math' as math;
import 'dart:ui';

/// Which edge of the bubble the tail grows from.
enum BubbleTailSide { none, left, right, top, bottom }

/// The edge nearest to [tip], or none when the tip lies inside [body].
BubbleTailSide bubbleTailSide(Rect body, Offset? tip) {
  if (tip == null || body.contains(tip)) return BubbleTailSide.none;
  final dx = tip.dx < body.left
      ? body.left - tip.dx
      : (tip.dx > body.right ? tip.dx - body.right : 0.0);
  final dy = tip.dy < body.top
      ? body.top - tip.dy
      : (tip.dy > body.bottom ? tip.dy - body.bottom : 0.0);
  if (dx >= dy) {
    return tip.dx > body.right ? BubbleTailSide.right : BubbleTailSide.left;
  }
  return tip.dy > body.bottom ? BubbleTailSide.bottom : BubbleTailSide.top;
}

/// Where the tail leaves the outline: the middle of its base on the edge.
/// Kept clear of the rounded corners, as close to the tip as the edge allows.
Offset bubbleTailBase(Rect body, Offset tip, BubbleTailSide side,
    {double radiusX = 30, double radiusY = 26, double half = 13}) {
  switch (side) {
    case BubbleTailSide.left:
    case BubbleTailSide.right:
      final lo = body.top + radiusY + half;
      final hi = body.bottom - radiusY - half;
      final y = lo > hi ? body.center.dy : tip.dy.clamp(lo, hi).toDouble();
      return Offset(side == BubbleTailSide.left ? body.left : body.right, y);
    case BubbleTailSide.top:
    case BubbleTailSide.bottom:
      final lo = body.left + radiusX + half;
      final hi = body.right - radiusX - half;
      final x = lo > hi ? body.center.dx : tip.dx.clamp(lo, hi).toDouble();
      return Offset(x, side == BubbleTailSide.top ? body.top : body.bottom);
    case BubbleTailSide.none:
      return body.center;
  }
}

/// The classic comic speech bubble as ONE closed contour: a soft rounded
/// (slightly oval) body with a curved wedge-shaped tail that grows out of
/// the outline itself and ends exactly at [tip]. There is no seam where the
/// tail meets the body, so one fill and one stroke cover everything.
///
/// The outline runs clockwise from the top-left corner. [tip] null, or inside
/// the body, gives the body alone.
Path bubblePath(Rect body, Offset? tip) {
  final rx = math.min(30.0, body.width / 2);
  final ry = math.min(26.0, body.height / 2);
  final side = bubbleTailSide(body, tip);
  const half = 13.0;

  final path = Path()..moveTo(body.left + rx, body.top);

  // Draws one straight edge from the current point to [end], with the tail
  // grown out of it when [tailHere]. [dir] is the unit direction of travel.
  void edge(Offset end, Offset dir, bool tailHere) {
    if (tailHere) {
      final c = bubbleTailBase(body, tip!, side,
          radiusX: rx, radiusY: ry, half: half);
      final a = c - dir * half;
      final b = c + dir * half;
      // How far the tip sits to one side of the base decides which way the
      // wedge leans; straight ahead leans a little to the travel direction.
      final lateral = (tip - c).dx * dir.dx + (tip - c).dy * dir.dy;
      final lean = lateral >= 0 ? 1.0 : -1.0;
      final hook = dir * (half * 0.6 * lean);
      // Concave flanks: the controls are pulled in towards the tail's axis.
      final c1 = Offset.lerp(a, tip, 0.5)! + dir * (half * 0.45) + hook;
      final c2 = Offset.lerp(tip, b, 0.5)! - dir * (half * 0.45) + hook;
      path
        ..lineTo(a.dx, a.dy)
        ..quadraticBezierTo(c1.dx, c1.dy, tip.dx, tip.dy)
        ..quadraticBezierTo(c2.dx, c2.dy, b.dx, b.dy);
    }
    path.lineTo(end.dx, end.dy);
  }

  void corner(Offset to) =>
      path.arcToPoint(to, radius: Radius.elliptical(rx, ry), clockwise: true);

  edge(Offset(body.right - rx, body.top), const Offset(1, 0),
      side == BubbleTailSide.top);
  corner(Offset(body.right, body.top + ry));
  edge(Offset(body.right, body.bottom - ry), const Offset(0, 1),
      side == BubbleTailSide.right);
  corner(Offset(body.right - rx, body.bottom));
  edge(Offset(body.left + rx, body.bottom), const Offset(-1, 0),
      side == BubbleTailSide.bottom);
  corner(Offset(body.left, body.bottom - ry));
  edge(Offset(body.left, body.top + ry), const Offset(0, -1),
      side == BubbleTailSide.left);
  corner(Offset(body.left + rx, body.top));
  path.close();
  return path;
}
