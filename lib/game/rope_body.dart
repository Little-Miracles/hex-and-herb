/// Pure rope physics for the Baba Yaga road (no Flutter imports).
/// Units: fractions of the screen height, y grows downward.

/// Climb speed `t` seconds after the creature was released.
/// Starts at [start], rises linearly to [full] at [ramp], then stays at [full].
double climbSpeed(
  double t, {
  required double start,
  required double full,
  required double ramp,
}) {
  if (!(t > 0)) return start;
  if (ramp <= 0 || t >= ramp) return full;
  return start + (full - start) * (t / ramp);
}

class RopeBody {
  RopeBody({
    required this.length,
    required this.pullDistance,
    required this.minY,
  }) : y = (length - pullDistance).clamp(minY, length).toDouble();

  /// End of the rope (lowest allowed position).
  final double length;
  final double pullDistance;

  /// Highest allowed position (the creature stops here when climbing).
  final double minY;

  /// Where the creature hangs when it appears.
  double get restY => length - pullDistance;

  /// Current position of the creature's top, always within [minY, length].
  double y;
  bool held = false;

  /// Seconds since the last release (or since creation). The screen feeds
  /// this to [climbSpeed], so the ramp restarts on every release.
  double sinceRelease = 0;

  double _grabY = 0;

  /// Climbs while not held. A held body is not moved.
  void update(double dt, double speed) {
    if (!(dt > 0)) return;
    if (held) return;
    sinceRelease += dt;
    if (speed > 0) {
      y = (y - speed * dt).clamp(minY, length).toDouble();
    }
  }

  void grab() {
    held = true;
    _grabY = y;
  }

  /// [dy] is the downward drag since the grab.
  void dragTo(double dy) {
    if (!held) return;
    y = (_grabY + dy).clamp(minY, length).toDouble();
  }

  void release() {
    held = false;
    sinceRelease = 0;
  }

  /// Puts the creature back at its resting place (new round).
  void reset() {
    held = false;
    sinceRelease = 0;
    y = restY.clamp(minY, length).toDouble();
  }
}
