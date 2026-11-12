/// Decides what a tap on a crossroads sign does. Pure Dart, no UI.
library;

/// Where the path choice is.
enum PathPhase { locked, waiting, lifting, clip, leaving, done, helping }

/// What the screen must do after a tap.
enum PathTapResult { ignored, startedLightPath, openedCentre, openedShortcut }

class PathChoice {
  static const String yaga = 'path_yaga';
  static const String wizard = 'path_wizard';
  static const String centre = 'path_wrong';

  PathPhase _phase = PathPhase.locked;
  String? _chosen;
  int _lightPathsStarted = 0;
  int _clipsStarted = 0;
  int _routesStarted = 0;
  bool _shortcutOpen = false;
  bool _yagaOnly = false;
  String _shortcutTarget = yaga;

  PathPhase get phase => _phase;

  /// 'path_yaga', 'path_wizard' or null.
  String? get chosen => _chosen;

  int get lightPathsStarted => _lightPathsStarted;
  int get clipsStarted => _clipsStarted;
  int get routesStarted => _routesStarted;

  /// The story is over: the player may choose.
  void unlock() {
    if (_phase == PathPhase.locked) _phase = PathPhase.waiting;
  }

  /// Helpers are talking: all taps are ignored until [openShortcut].
  void holdForHelpers() {
    if (_phase == PathPhase.locked || _phase == PathPhase.waiting) {
      _phase = PathPhase.helping;
    }
  }

  /// The helpers are done and there is no shortcut: the signs work as usual.
  void releaseHelpers() {
    if (_phase == PathPhase.helping) _phase = PathPhase.waiting;
  }

  /// The helpers are done: the sign named by [target] (Baba Yaga by default)
  /// opens the shortcut. With [yagaOnly] every other sign and the centre
  /// pumpkin stay dead.
  void openShortcut({bool yagaOnly = false, String target = yaga}) {
    if (_phase != PathPhase.helping) return;
    _phase = PathPhase.waiting;
    _shortcutOpen = true;
    _yagaOnly = yagaOnly;
    _shortcutTarget = target;
  }

  /// A tap on a sign or on the centre sign.
  PathTapResult tap(String id) {
    if (_phase != PathPhase.waiting) return PathTapResult.ignored;
    if (_shortcutOpen) {
      if (id == _shortcutTarget) {
        _chosen = id;
        _phase = PathPhase.leaving;
        _routesStarted++;
        return PathTapResult.openedShortcut;
      }
      if (_yagaOnly) return PathTapResult.ignored;
    }
    if (id == yaga || id == wizard) {
      _chosen = id;
      _phase = PathPhase.lifting;
      _lightPathsStarted++;
      return PathTapResult.startedLightPath;
    }
    if (id == centre) {
      _phase = PathPhase.done;
      return PathTapResult.openedCentre;
    }
    return PathTapResult.ignored;
  }

  /// The light path reached the forest: start the clip (once).
  void lightReachedForest() {
    if (_phase != PathPhase.lifting) return;
    _phase = PathPhase.clip;
    _clipsStarted++;
  }

  /// No frame could be decoded: skip the clip and leave right away (once).
  void clipSkipped() {
    if (_phase != PathPhase.lifting) return;
    _phase = PathPhase.leaving;
    _routesStarted++;
  }

  /// The last frame was shown: start the route change (once).
  void clipFinished() {
    if (_phase != PathPhase.clip) return;
    _phase = PathPhase.leaving;
    _routesStarted++;
  }

  /// The route has been pushed.
  void routeOpened() {
    if (_phase != PathPhase.leaving) return;
    _phase = PathPhase.done;
  }
}
