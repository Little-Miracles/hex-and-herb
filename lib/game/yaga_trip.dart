// One trip to the Wizard: from the first wrong gate until the laboratory is
// reached or the player is back at the title screen. Baba Yaga's hut can
// happen only once on a trip. No UI in here.

class YagaTrip {
  /// The trip the game is on now. Tests make their own or call [reset].
  static final YagaTrip instance = YagaTrip();

  bool _yagaVisited = false;

  /// True once the player has been at Baba Yaga's on this trip.
  bool get yagaVisited => _yagaVisited;

  void markYagaVisited() => _yagaVisited = true;

  /// A new trip begins (laboratory reached, or back at the title screen).
  void reset() => _yagaVisited = false;
}
