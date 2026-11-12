// One trip to the Wizard: from the first wrong gate until the laboratory is
// reached or the player is back at the title screen. Baba Yaga's hut can
// happen only once on a trip; the wrong gates are counted for the whole trip.
// No UI in here.

class YagaTrip {
  /// The trip the game is on now. Tests make their own or call [reset].
  static final YagaTrip instance = YagaTrip();

  bool _yagaVisited = false;

  /// True once the player has been at Baba Yaga's on this trip.
  bool get yagaVisited => _yagaVisited;

  void markYagaVisited() => _yagaVisited = true;

  int _misses = 0;

  /// Wrong gates held to the end on this trip (not reset by leaving the star
  /// space).
  int get misses => _misses;

  void addMiss() => _misses++;

  /// A new trip begins (laboratory reached, or back at the title screen).
  void reset() {
    _yagaVisited = false;
    _misses = 0;
  }
}
