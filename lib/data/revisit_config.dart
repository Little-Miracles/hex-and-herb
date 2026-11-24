import '../game/frame_cache.dart';

/// One keeper who turns the player away from a road that is already done.
class RevisitKeeper {
  const RevisitKeeper({
    required this.who,
    required this.dir,
    required this.prefix,
    required this.count,
    required this.line,
  });

  /// Key of the face in the scene file and of the speaker (`<who>_road`).
  final String who;
  final String dir;
  final String prefix;
  final int count;

  /// Key of the line in the crossroads dialogue.
  final String line;

  List<String> get frames => numberedFrames(dir, prefix, count);
}

/// The `revisit` block of `assets/data/crossroads_story.json`.
class RevisitConfig {
  const RevisitConfig({
    this.fps = 6,
    this.shakeMs = 450,
    this.soundOne = '',
    this.soundAll = '',
    this.keepers = const <String, RevisitKeeper>{},
    this.lineAll = 'revisit_all',
  });

  static const int defaultCount = 34;
  static const double defaultFps = 6;

  final double fps;
  final int shakeMs;
  final String soundOne;
  final String soundAll;

  /// Keyed by road id ('path_wizard', 'path_yaga').
  final Map<String, RevisitKeeper> keepers;
  final String lineAll;

  factory RevisitConfig.fromJson(Map<String, dynamic> json) {
    final sounds = (json['sounds'] as Map?) ?? const {};
    final keepers = <String, RevisitKeeper>{};
    for (final e in ((json['keepers'] as Map?) ?? const {}).entries) {
      final m = e.value as Map;
      keepers[e.key.toString()] = RevisitKeeper(
        who: m['who'].toString(),
        dir: m['dir'].toString(),
        prefix: m['prefix'].toString(),
        count: (m['count'] as num?)?.toInt() ?? defaultCount,
        line: m['line'].toString(),
      );
    }
    return RevisitConfig(
      fps: (json['fps'] as num?)?.toDouble() ?? defaultFps,
      shakeMs: (json['shake_ms'] as num?)?.toInt() ?? 450,
      soundOne: sounds['one']?.toString() ?? '',
      soundAll: sounds['all']?.toString() ?? '',
      keepers: keepers,
      lineAll: json['line_all']?.toString() ?? 'revisit_all',
    );
  }
}
