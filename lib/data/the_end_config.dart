import 'dart:convert';

import 'package:flutter/services.dart';

import 'yaga_kitchen_config.dart' show kMissingText;

/// `assets/data/the_end.json`: the quill clip, the manuscript, the timings of
/// the last scene and its few texts.
class TheEndConfig {
  TheEndConfig._(this._json);

  static const String assetPath = 'assets/data/the_end.json';

  static TheEndConfig? _loaded;

  final Map<String, dynamic> _json;

  static Future<TheEndConfig> load({bool reload = false}) async {
    if (_loaded != null && !reload) return _loaded!;
    final raw = await rootBundle.loadString(assetPath);
    return _loaded = TheEndConfig.parse(raw);
  }

  factory TheEndConfig.parse(String source) =>
      TheEndConfig._(jsonDecode(source) as Map<String, dynamic>);

  Map<String, dynamic> _map(Map<String, dynamic> from, String key) =>
      (from[key] as Map?)?.cast<String, dynamic>() ?? const {};

  double _d(Map<String, dynamic> m, String key, double fallback) =>
      (m[key] as num?)?.toDouble() ?? fallback;

  int _i(Map<String, dynamic> m, String key, int fallback) =>
      (m[key] as num?)?.toInt() ?? fallback;

  Map<String, dynamic> get _clip => _map(_json, 'clip');
  Map<String, dynamic> get _parchment => _map(_json, 'parchment');
  Map<String, dynamic> get _timings => _map(_json, 'timings');

  // ── The clip ───────────────────────────────────────────────────────────

  String get clipDir => _clip['dir']?.toString() ?? 'assets/images/the_end';
  String get clipPrefix => _clip['prefix']?.toString() ?? 'pen_write';
  int get clipFrames => _i(_clip, 'frames', 54);
  double get clipFps => _d(_clip, 'fps', 12);

  /// How long the clip must have played before a tap may skip it.
  Duration get skipAfter => Duration(milliseconds: _i(_clip, 'skipAfterMs', 2000));

  /// The longest wait for the frames to decode.
  Duration get preloadMax =>
      Duration(milliseconds: _i(_clip, 'preloadMaxMs', 5000));

  // ── The parchment ──────────────────────────────────────────────────────

  String get parchmentImage =>
      _parchment['image']?.toString() ??
      'assets/images/the_end/parchment_scroll.webp';

  Duration get parchmentFade =>
      Duration(milliseconds: _i(_parchment, 'fadeMs', 800));

  /// The open part of the scroll, as fractions of the square picture.
  Rect get textArea {
    final a = _map(_parchment, 'area');
    return Rect.fromLTRB(_d(a, 'x0', 0.27), _d(a, 'y0', 0.20),
        _d(a, 'x1', 0.73), _d(a, 'y1', 0.72));
  }

  /// Gap kept inside the visible part of the area, as a fraction of the
  /// shorter screen side.
  double get paddingFraction => _d(_parchment, 'paddingFraction', 0.02);

  /// Font size as a fraction of the text box width.
  double get fontFraction => _d(_parchment, 'fontFraction', 0.055);

  List<String> get lines =>
      [for (final l in (_json['lines'] as List? ?? const [])) l.toString()];

  // ── The timings ────────────────────────────────────────────────────────

  Duration _ms(String key, int fallback) =>
      Duration(milliseconds: _i(_timings, key, fallback));

  /// The typewriter: one word every [word], a short pause between lines.
  Duration get word => _ms('wordMs', 200);
  Duration get linePause => _ms('linePauseMs', 450);
  Duration get hold => _ms('holdMs', 3000);
  Duration get collapse => _ms('collapseMs', 1600);
  double get collapseTurns => _d(_timings, 'collapseTurns', 1.5);
  Duration get blink => _ms('blinkMs', 1000);
  int get blinks => _i(_timings, 'blinks', 2);
  Duration get toBeFade => _ms('toBeFadeMs', 900);
  Duration get dot => _ms('dotMs', 400);
  int get dots => _i(_timings, 'dots', 3);
  Duration get buttonsDelay => _ms('buttonsDelayMs', 3000);
  Duration get buttonsFade => _ms('buttonsFadeMs', 600);

  /// The ends of the words of [line]: index just after each word, so the
  /// text shown so far keeps the line's own spaces and punctuation.
  static List<int> wordEnds(String line) => [
        for (final m in RegExp(r'\S+').allMatches(line)) m.end,
      ];

  /// When line [i] of [shown] is fully typed, in ms from the first word.
  /// A line's first word shows at once, then one word every [word]; the
  /// next line starts [linePause] + one word later.
  int lineEndMs(List<String> shown, int i) {
    var ms = 0;
    for (var k = 0; k <= i; k++) {
      final n = wordEnds(shown[k]).length;
      ms += (n > 0 ? n - 1 : 0) * word.inMilliseconds;
      if (k < i) ms += word.inMilliseconds + linePause.inMilliseconds;
    }
    return ms;
  }

  /// The whole typing of [shown] (the lines in the player's language).
  Duration writingFor(List<String> shown) => Duration(
      milliseconds: shown.isEmpty ? 1 : lineEndMs(shown, shown.length - 1));

  // ── The buttons ────────────────────────────────────────────────────────

  /// "Play again" on the last screen. Off since 1 Dec: the game is a demo,
  /// one run is the whole story ("Back to title" stays; the code is kept).
  bool get playAgain =>
      (_map(_json, 'buttons')['playAgain'] as bool?) ?? false;

  /// A copy with "Play again" switched on or off (for tests).
  TheEndConfig withPlayAgain(bool on) {
    final copy = jsonDecode(jsonEncode(_json)) as Map<String, dynamic>;
    ((copy['buttons'] ??= <String, dynamic>{}) as Map)['playAgain'] = on;
    return TheEndConfig._(copy);
  }

  // ── The texts ──────────────────────────────────────────────────────────

  String text(String key) =>
      _map(_json, 'texts')[key]?.toString() ?? kMissingText;
}
