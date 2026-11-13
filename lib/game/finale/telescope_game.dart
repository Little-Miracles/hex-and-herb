import 'package:flutter/foundation.dart';

/// The two brass rings of the telescope, without any UI. Angles are in
/// degrees, 0 is the top and positive turns clockwise. The view is solved
/// when both marks are within [toleranceDeg] of the top (the boundary counts).
/// No cost for wrong turns and no turn limit.
class TelescopeGame extends ChangeNotifier {
  TelescopeGame({List<double>? start}) {
    final s = start ?? const [70.0, -110.0];
    _angles[0] = normalise(s.isNotEmpty ? s[0] : 70.0);
    _angles[1] = normalise(s.length > 1 ? s[1] : -110.0);
    _everSolved = solved;
  }

  static const double toleranceDeg = 8.0;

  /// Ring 0 is the inner ring, ring 1 the outer ring.
  final List<double> _angles = [0, 0];
  bool _everSolved = false;

  double get inner => _angles[0];
  double get outer => _angles[1];

  /// Any angle to the range -180 (inclusive) .. 180 (exclusive).
  static double normalise(double a) {
    if (!a.isFinite) return 0;
    return ((a + 180) % 360 + 360) % 360 - 180;
  }

  /// Both marks are near the top now (computed from the angles only, so the
  /// order of the drags never matters).
  bool get solved =>
      inner.abs() <= toleranceDeg && outer.abs() <= toleranceDeg;

  /// True from the first time [solved] was true.
  bool get everSolved => _everSolved;

  /// Turns ring [ring] (0 or 1) by [deltaDeg]; other values do nothing.
  void dragRing(int ring, double deltaDeg) {
    if (ring < 0 || ring > 1 || !deltaDeg.isFinite || deltaDeg == 0) return;
    _angles[ring] = normalise(_angles[ring] + deltaDeg);
    _after();
  }

  /// Puts ring [ring] at [deg] (restore and tests).
  void setRing(int ring, double deg) {
    if (ring < 0 || ring > 1) return;
    _angles[ring] = normalise(deg);
    _after();
  }

  void _after() {
    if (solved) _everSolved = true;
    notifyListeners();
  }
}
