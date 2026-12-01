import 'dart:convert';
import 'package:flutter/services.dart';

import '../game/academy_cards.dart';
import 'story_data.dart' show SpeakerAnchor;
import 'yaga_kitchen_config.dart' show kMissingText;

/// One empty place on the hanging shelves: centre and size as fractions of
/// the square backdrop picture.
class ShelfPlaceDef {
  const ShelfPlaceDef({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.bobSeconds = 6,
    this.phase = 0,
  });

  final double x, y, w, h;
  final double bobSeconds;
  final double phase;
}

/// `assets/data/academy_return.json`: the texts, the shelf places, the card
/// prices and every position of the Academy after the quest.
class AcademyReturnConfig {
  AcademyReturnConfig._(this._json);

  static const String assetPath = 'assets/data/academy_return.json';

  static AcademyReturnConfig? _loaded;

  /// The last config that loaded (null before the first load).
  static AcademyReturnConfig? get lastGood => _loaded;

  final Map<String, dynamic> _json;

  static Future<AcademyReturnConfig> load({bool reload = false}) async {
    if (_loaded != null && !reload) return _loaded!;
    final raw = await rootBundle.loadString(assetPath);
    return _loaded = AcademyReturnConfig.parse(raw);
  }

  factory AcademyReturnConfig.parse(String source) =>
      AcademyReturnConfig._(jsonDecode(source) as Map<String, dynamic>);

  Map<String, dynamic> _map(String key) =>
      (_json[key] as Map?)?.cast<String, dynamic>() ?? const {};

  double _d(Map<String, dynamic> m, String key, double fallback) =>
      (m[key] as num?)?.toDouble() ?? fallback;

  // ── Texts ──────────────────────────────────────────────────────────────

  /// A text by key; `{n}` is replaced by [n]. A missing key shows the author
  /// marker, never an invented line.
  String text(String key, {int? n}) {
    final t = _map('texts')[key]?.toString() ?? kMissingText;
    return n == null ? t : t.replaceAll('{n}', '$n');
  }

  // ── The clip ───────────────────────────────────────────────────────────

  int get clipFrames => ((_map('clip')['frames'] as num?) ?? 60).toInt();
  double get clipFps => _d(_map('clip'), 'fps', 12);

  // ── The ghosts ─────────────────────────────────────────────────────────

  /// Where a ghost's bubble is anchored: fractions of the backdrop picture.
  SpeakerAnchor ghost(String id) {
    final g = (_map('ghosts')[id] as Map?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};
    final colorText = g['color']?.toString() ?? '0xFF7FE9E0';
    return SpeakerAnchor(
      onImage: true,
      x: _d(g, 'x', 0.5),
      y: _d(g, 'y', 0.3),
      side: g['side']?.toString() ?? 'right',
      color: Color(int.tryParse(colorText) ?? 0xFF7FE9E0),
      faceW: _d(g, 'faceW', 0),
      faceH: _d(g, 'faceH', 0),
    );
  }

  // ── The shelf game ─────────────────────────────────────────────────────

  Map<String, dynamic> get _shelf => _map('shelf');

  List<ShelfPlaceDef> get places => [
        for (final p in (_shelf['places'] as List? ?? const [])
            .cast<Map<String, dynamic>>())
          ShelfPlaceDef(
            x: _d(p, 'x', 0.2),
            y: _d(p, 'y', 0.5),
            w: _d(p, 'w', 0.036),
            h: _d(p, 'h', 0.07),
            bobSeconds: _d(p, 'bobSeconds', 6),
            phase: _d(p, 'phase', 0),
          ),
      ];

  double get plateW => _d(_plate, 'w', 0.05);
  double get plateH => _d(_plate, 'h', 0.024);
  double get plateGap => _d(_plate, 'gap', 0.004);
  Map<String, dynamic> get _plate =>
      (_shelf['plate'] as Map?)?.cast<String, dynamic>() ?? const {};

  /// Where the view stands during the shelf game on a narrow screen:
  /// 0 = the left edge of the picture (the shelves), 1 = the right edge.
  double get shelfView => _d(_shelf, 'shelfView', 0);

  /// Bob amplitude as a fraction of the screen height.
  double get bobAmp => _d(_shelf, 'bobAmp', 0.015);

  /// How far outside a place a drop still counts, as a fraction of the side.
  double get hitSlop => _d(_shelf, 'hitSlop', 0.012);

  int get leafPoints => ((_shelf['leafPoints'] as num?) ?? 10).toInt();
  int get wrongPenalty => ((_shelf['wrongPenalty'] as num?) ?? 10).toInt();
  int get returnMs => ((_shelf['returnMs'] as num?) ?? 450).toInt();
  int get settleMs => ((_shelf['settleMs'] as num?) ?? 260).toInt();

  Map<String, dynamic> get _book =>
      (_shelf['book'] as Map?)?.cast<String, dynamic>() ?? const {};

  /// Where the book waits on a landscape screen: fractions of the screen.
  Offset get bookStart => Offset(_d(_book, 'x', 0.5), _d(_book, 'y', 0.62));

  /// Where the book lies on a portrait screen: on the left end of the desk,
  /// as fractions of the square picture (glued to it, it pans with it), clear
  /// of the places on the shelves.
  Offset get bookOnPicture =>
      Offset(_d(_book, 'picX', 0.38), _d(_book, 'picY', 0.68));

  /// Book height on a portrait screen, as a fraction of the picture side.
  double get bookPicHeight => _d(_book, 'picHeight', 0.18);

  /// Book height as a fraction of the screen height.
  double get bookHeight => _d(_book, 'height', 0.30);

  // ── The cards ──────────────────────────────────────────────────────────

  Map<String, dynamic> get _cards => _map('cards');

  List<AcademyCardDef> get cards => [
        for (final c in (_cards['list'] as List? ?? const [])
            .cast<Map<String, dynamic>>())
          AcademyCardDef(
            id: c['id'].toString(),
            image: c['image'].toString(),
            price: ((c['price'] as num?) ?? 0).toInt(),
          ),
      ];

  String get cardBack =>
      _cards['back']?.toString() ??
      'assets/images/academy/cards/card_back.webp';

  Offset get deck {
    final d = (_cards['deck'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Offset(_d(d, 'x', 0.5), _d(d, 'y', 0.8));
  }

  /// Where the view glides to for the cards (the desk): 0.5 = the middle.
  double get deskView => _d(_cards, 'deskView', 0.5);

  /// Card height as a fraction of the screen height.
  double get cardHeight => _d(_cards, 'cardHeight', 0.30);

  /// "Print" and "Save" under the recipe and under "My cards". Off since
  /// 27 Nov: the treasures plate at the end does both, once (the author).
  bool get deskButtons => (_cards['deskButtons'] as bool?) ?? false;

  /// The same config with the desk buttons on or off (tests).
  AcademyReturnConfig withDeskButtons(bool on) {
    final copy = jsonDecode(jsonEncode(_json)) as Map<String, dynamic>;
    ((copy['cards'] ??= <String, dynamic>{}) as Map)['deskButtons'] = on;
    return AcademyReturnConfig._(copy);
  }

  /// "Play again" on the treasures plate. Off since 1 Dec: the game is a
  /// demo, one run is the whole story; the plate then asks [endQuestion]
  /// and shows only "Finish" (the code is kept).
  bool get playAgain =>
      ((_json['plate'] as Map?)?['playAgain'] as bool?) ?? false;

  /// The same config with "Play again" on or off (tests).
  AcademyReturnConfig withPlayAgain(bool on) {
    final copy = jsonDecode(jsonEncode(_json)) as Map<String, dynamic>;
    ((copy['plate'] ??= <String, dynamic>{}) as Map)['playAgain'] = on;
    return AcademyReturnConfig._(copy);
  }

  int get debugStars => ((_json['debugStars'] as num?) ?? 300).toInt();
}
