import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'scene_data.dart';
import 'yaga_kitchen_config.dart' show kMissingText;

// Tolerant parsing: a missing or wrong value falls back to a safe default.
// Loaders return null when a whole file cannot be read.

Map<String, dynamic> _m(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

double _d(Object? v, double dflt) =>
    v is num && v.isFinite ? v.toDouble() : dflt;

int _i(Object? v, int dflt) => v is num && v.isFinite ? v.toInt() : dflt;

String _s(Object? v, [String dflt = '']) => v is String ? v : dflt;

List<String> _strings(Object? v) =>
    v is List ? v.whereType<String>().toList() : <String>[];

Rect _r(Object? v) {
  if (v is List && v.length == 4 && v.every((e) => e is num)) {
    final n = v.map((e) => (e as num).toDouble()).toList();
    return Rect.fromLTRB(n[0], n[1], n[2], n[3]);
  }
  return Rect.zero;
}

Future<Map<String, dynamic>?> _loadJson(String path, String? source) async {
  try {
    final text = source ?? await rootBundle.loadString(path);
    final raw = jsonDecode(text);
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  } catch (e) {
    debugPrint('$path could not be read: $e');
    return null;
  }
}

// ── Laboratory ──────────────────────────────────────────────────────────────

class LabItemDef {
  const LabItemDef({
    required this.id,
    required this.name,
    required this.correct,
    required this.draw,
    this.lineKey,
    this.spot = Rect.zero,
    this.trap = false,
    this.penalty,
    this.group = '',
    this.image = '',
  });
  final String id, name, draw;

  /// Its own picture (24 Nov: things drawn in the room's style). It is drawn
  /// to fill [spot] exactly, standing on the spot's bottom edge.
  final String image;

  /// The look-alike group the item stands in (fruit, honey, oil; 23 Nov).
  final String group;
  final bool correct;
  final String? lineKey;

  /// Where the item lies in pixels of the lab picture (left, top, right, bottom).
  final Rect spot;

  /// A trap item: taking it the first time makes the explosion.
  final bool trap;

  /// Points taken for a wrong item; null means the lab's `points_wrong`.
  final int? penalty;

  factory LabItemDef.fromJson(Map<String, dynamic> j) => LabItemDef(
        id: _s(j['id']),
        name: _s(j['name']),
        correct: j['correct'] == true,
        draw: _s(j['draw'], 'picture'),
        lineKey: j['line_key'] is String ? j['line_key'] as String : null,
        spot: _r(j['spot']),
        trap: j['trap'] == true,
        penalty: j['penalty'] is num ? (j['penalty'] as num).toInt() : null,
        group: _s(j['group']),
        image: _s(j['image']),
      );
}

/// A picture in the room that is not a thing to find (the fruit bowl, 24
/// Nov). It is drawn right after the item [after] (or under all items when
/// [after] is empty) and takes no taps.
class LabProp {
  const LabProp({required this.image, required this.spot, this.after = ''});
  final String image, after;
  final Rect spot;

  factory LabProp.fromJson(Map<String, dynamic> j) => LabProp(
        image: _s(j['image']),
        spot: _r(j['spot']),
        after: _s(j['after']),
      );
}

/// Rules of the timed telescope (`telescope.rules` block).
class TelescopeRules {
  const TelescopeRules({
    this.timeMs = 45000,
    this.fastMs = 20000,
    this.fastBonus = 5,
    this.latePenalty = 2,
    this.wrongDeg = 60,
    this.wrongGapMs = 5000,
    this.arrowMs = 3000,
    this.arrowFromTimeUp = 2,
    this.restarts = const [
      [-95.0, 120.0],
      [130.0, -70.0],
      [-80.0, -150.0],
    ],
  });

  final int timeMs, fastMs, fastBonus, latePenalty, wrongGapMs, arrowMs;

  /// The arrow hint shows from this time-up on.
  final int arrowFromTimeUp;

  /// Error growth (degrees) that earns a Wizard line.
  final double wrongDeg;

  /// Start angles [inner, outer] the rings jump to after a time-up, in turn.
  final List<List<double>> restarts;

  factory TelescopeRules.fromJson(Object? v) {
    final j = _m(v);
    final restarts = <List<double>>[
      for (final e
          in (j['restarts'] is List ? j['restarts'] as List : const []))
        if (e is List && e.length == 2 && e.every((x) => x is num))
          [(e[0] as num).toDouble(), (e[1] as num).toDouble()],
    ];
    const d = TelescopeRules();
    return TelescopeRules(
      timeMs: _i(j['time_ms'], d.timeMs),
      fastMs: _i(j['fast_ms'], d.fastMs),
      fastBonus: _i(j['fast_bonus'], d.fastBonus),
      latePenalty: _i(j['late_penalty'], d.latePenalty),
      wrongDeg: _d(j['wrong_deg'], d.wrongDeg),
      wrongGapMs: _i(j['wrong_gap_ms'], d.wrongGapMs),
      arrowMs: _i(j['arrow_ms'], d.arrowMs),
      arrowFromTimeUp: _i(j['arrow_from_time_up'], d.arrowFromTimeUp),
      restarts: restarts.isEmpty ? d.restarts : restarts,
    );
  }
}

/// The close-up table of the laboratory (`table` block).
class LabTableCfg {
  const LabTableCfg({
    this.order = const [],
    this.glideMs = 1500,
    this.toTelescopeMs = 1500,
    this.minItemPx = 44,
    this.flyMs = 800,
    this.tableX = 0.35,
    this.telescopeX = 0.28,
  });

  /// Item ids in the order they stand in the row.
  final List<String> order;
  final int glideMs, toTelescopeMs, flyMs;
  final double minItemPx;

  /// Where the view centres for the table and the telescope, as fractions of
  /// the width of the lab picture.
  final double tableX, telescopeX;

  factory LabTableCfg.fromJson(Object? v) {
    final j = _m(v);
    return LabTableCfg(
      order: _strings(j['order']),
      glideMs: _i(j['glideMs'], 1500),
      toTelescopeMs: _i(j['toTelescopeMs'], 1500),
      minItemPx: _d(j['minItemPx'], 44),
      flyMs: _i(j['flyMs'], 800),
      tableX: _d(j['tableX'], 0.35),
      telescopeX: _d(j['telescopeX'], 0.28),
    );
  }
}

class LabConfig {
  const LabConfig({
    this.table = const LabTableCfg(),
    required this.guest,
    required this.foundPrefix,
    required this.wrongPrefix,
    required this.pointsRight,
    required this.pointsWrong,
    required this.wrongBubbleMs,
    this.ringTapDeg = 30,
    this.vialFlyMs = 1200,
    required this.required,
    required this.items,
    required this.picture,
    required this.telescopeRect,
    required this.telescopeGlow,
    required this.telescopeStart,
    required this.stars,
    required this.doorRect,
    required this.texts,
    this.revisit = const {},
    this.tableBook = Rect.zero,
    this.groups = const {},
    this.props = const [],
    this.explosion = const [],
    this.telescopeWrong = const [],
    this.rules = const TelescopeRules(),
    this.wizardSooty = '',
    this.hintAfterMs = 30000,
  });

  static const String assetPath = 'assets/data/finale_lab.json';

  /// The book on the Wizard's desk (pixels of the picture): it glows and
  /// opens the page with what to find (23 Nov, as in Baba Yaga's hut).
  final Rect tableBook;

  /// Where each look-alike group stands: the camera target, as a fraction
  /// of the picture width.
  final Map<String, double> groups;

  /// Pictures around the things that take no taps (the fruit bowl).
  final List<LabProp> props;

  /// The Wizard's lines after the explosion, one per explosion, in order.
  final List<String> explosion;

  /// The Wizard's lines for wrong ring turns, in order.
  final List<String> telescopeWrong;
  final TelescopeRules rules;

  /// Picture of the sooty Wizard (same foot point and height as the normal one).
  final String wizardSooty;

  /// Play time without a right item before one of them twinkles.
  final int hintAfterMs;

  final LabTableCfg table;
  final String guest, foundPrefix, wrongPrefix;
  final int pointsRight, pointsWrong, wrongBubbleMs;

  /// One tap on a telescope ring turns it this far towards the top.
  final double ringTapDeg;

  /// How long the full vial flies to the satchel (at most 2 s).
  final int vialFlyMs;
  final List<String> required;
  final List<LabItemDef> items;

  /// Pixel size of the lab picture the rectangles refer to.
  final Size picture;
  final Rect telescopeRect, telescopeGlow, doorRect;
  final List<double> telescopeStart;
  final List<Offset> stars;
  final Map<String, String> texts;

  /// The Magician's lines for a later visit (`revisit_done`,
  /// `revisit_progress`). A missing list is empty: he says nothing.
  final Map<String, List<String>> revisit;

  /// A text by key; a missing key shows the author placeholder.
  String text(String key) => texts[key] ?? kMissingText;

  LabItemDef? item(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  factory LabConfig.fromJson(Map<String, dynamic> j) {
    final pic = _m(j['picture']);
    final tel = _m(j['telescope']);
    final start = tel['start'] is List
        ? (tel['start'] as List)
            .whereType<num>()
            .map((e) => e.toDouble())
            .toList()
        : <double>[];
    final stars = <Offset>[];
    if (tel['stars'] is List) {
      for (final p in tel['stars'] as List) {
        if (p is List && p.length == 2 && p.every((e) => e is num)) {
          stars.add(Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()));
        }
      }
    }
    return LabConfig(
      table: LabTableCfg.fromJson(j['table']),
      guest: _s(j['guest'], 'vodyanoy'),
      foundPrefix: _s(j['found_prefix'], 'Found: '),
      wrongPrefix: _s(j['wrong_prefix'], 'Not this one: '),
      pointsRight: _i(j['points_right'], 5),
      pointsWrong: _i(j['points_wrong'], 1),
      wrongBubbleMs: _i(j['wrong_bubble_ms'], 2000),
      ringTapDeg: _d(tel['ring_tap_deg'], 30),
      vialFlyMs: _i(_m(j['vial'])['fly_ms'], 1200).clamp(1, 2000),
      required: _strings(j['required']),
      items: j['items'] is List
          ? (j['items'] as List)
              .whereType<Map>()
              .map((e) => LabItemDef.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : <LabItemDef>[],
      picture: Size(_d(pic['width'], 1694), _d(pic['height'], 719)),
      telescopeRect: _r(tel['rect']),
      telescopeGlow: _r(tel['glow']),
      telescopeStart: start.length == 2 ? start : const [70.0, -110.0],
      stars: stars,
      doorRect: _r(_m(j['door'])['rect']),
      texts: _m(j['texts']).map((k, v) => MapEntry(k, _s(v))),
      explosion: _strings(j['explosion']),
      telescopeWrong: _strings(j['telescope_wrong']),
      rules: TelescopeRules.fromJson(tel['rules']),
      wizardSooty: _s(j['wizard_sooty']),
      hintAfterMs: _i(j['hint_after_ms'], 30000),
      tableBook: _r(j['table_book']),
      props: j['props'] is List
          ? (j['props'] as List)
              .whereType<Map>()
              .map((e) => LabProp.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const <LabProp>[],
      groups: {
        for (final e in _m(j['groups']).entries)
          if (e.value is num) e.key: (e.value as num).toDouble(),
      },
      revisit: {
        for (final k in const ['revisit_done', 'revisit_progress'])
          k: [
            for (final v in (j[k] is List ? j[k] as List : const []))
              if (v is String && v.trim().isNotEmpty) v
          ],
      },
    );
  }

  static Future<LabConfig?> load({String? source}) async {
    final j = await _loadJson(assetPath, source);
    return j == null ? null : LabConfig.fromJson(j);
  }
}

// ── Brew ────────────────────────────────────────────────────────────────────

class GaugeCfg {
  const GaugeCfg({
    required this.max,
    required this.greenLo,
    required this.greenHi,
    required this.redLo,
    required this.redHi,
    required this.risePerSec,
    required this.fallPerSec,
    required this.resetTo,
    required this.steamMs,
  });
  final double max, greenLo, greenHi, redLo, redHi;
  final double risePerSec, fallPerSec, resetTo;
  final int steamMs;

  factory GaugeCfg.fromJson(Map<String, dynamic> j) {
    List<double> pair(Object? v, double a, double b) {
      if (v is List && v.length == 2 && v.every((e) => e is num)) {
        return [(v[0] as num).toDouble(), (v[1] as num).toDouble()];
      }
      return [a, b];
    }

    final g = pair(j['green'], 40, 60);
    final r = pair(j['red'], 85, 100);
    return GaugeCfg(
      max: _d(j['max'], 100),
      greenLo: g[0],
      greenHi: g[1],
      redLo: r[0],
      redHi: r[1],
      risePerSec: _d(j['rise_per_sec'], 25),
      fallPerSec: _d(j['fall_per_sec'], 10),
      resetTo: _d(j['reset_to'], 50),
      steamMs: _i(j['steam_ms'], 1000),
    );
  }
}

/// The Dragon's rhythm (25 Nov): the patterns ('.' dot, '-' dash), the
/// press length from which a beat is a dash, and the demo times.
class RhythmCfg {
  const RhythmCfg({
    this.patterns = const ['...', '---', '...---...'],
    this.longMs = 300,
    this.dotMs = 220,
    this.dashMs = 650,
    this.gapMs = 260,
  });
  final List<String> patterns;
  final int longMs, dotMs, dashMs, gapMs;

  factory RhythmCfg.fromJson(Map<String, dynamic> j) {
    final p = j['patterns'];
    final list = p is List
        ? [for (final e in p) e.toString()].where((e) => e.isNotEmpty).toList()
        : const <String>[];
    return RhythmCfg(
      patterns: list.isEmpty ? const ['...', '---', '...---...'] : list,
      longMs: _i(j['long_ms'], 300),
      dotMs: _i(j['dot_ms'], 220),
      dashMs: _i(j['dash_ms'], 650),
      gapMs: _i(j['gap_ms'], 260),
    );
  }
}

/// Anchor (fractions of the backdrop) and size of one brew object.
class BrewSpot {
  const BrewSpot(this.x, this.y, this.size);
  final double x, y, size;
  factory BrewSpot.fromJson(Object? v) {
    final j = _m(v);
    return BrewSpot(_d(j['x'], 0.5), _d(j['y'], 0.66), _d(j['size'], 0.2));
  }
}

class BrewLayout {
  const BrewLayout(this.cauldron, this.gauge, this.stripSide);
  final BrewSpot cauldron, gauge;
  final String stripSide;
}

class BrewConfig {
  const BrewConfig({
    required this.gauge,
    this.rhythm = const RhythmCfg(),
    required this.stirsNeeded,
    required this.minStirDegrees,
    required this.centreFraction,
    required this.pointsWarm,
    this.points = const {},
    required this.pointsElixir,
    required this.liquid,
    required this.gaugeZones,
    required this.layouts,
    required this.texts,
    required this.give,
    this.giveSpots = const <String, BrewSpot>{},
  });

  static const String assetPath = 'assets/data/finale_brew.json';

  final GaugeCfg gauge;
  final RhythmCfg rhythm;
  final int stirsNeeded, pointsWarm, pointsElixir;

  /// Every score of the brew by name (`points` in the file), for the steps
  /// added on 25 Nov: water, herbs, rhythm round, pouch item, glass, pepper,
  /// and `miss` (taken away for a mistake).
  final Map<String, int> points;

  /// The points for [key], or [fallback] when the file has none.
  int pointsFor(String key, int fallback) => points[key] ?? fallback;
  final double minStirDegrees, centreFraction;

  /// Fractions of the slot box: x, y, w, h.
  final Rect liquid, gaugeZones;
  final Map<SceneLayout, BrewLayout> layouts;
  final Map<String, String> texts, give;

  /// Where the spoon and the glass stand in the give step: x, y are fractions
  /// of Vodyanoy's rectangle in the window, size a fraction of the window
  /// height.
  final Map<String, BrewSpot> giveSpots;

  String text(String key) => texts[key] ?? kMissingText;
  String giveText(String key) => give[key] ?? kMissingText;

  static Rect _box(Object? v, Rect dflt) {
    final j = _m(v);
    if (j.isEmpty) return dflt;
    return Rect.fromLTWH(
        _d(j['x'], 0), _d(j['y'], 0), _d(j['w'], 1), _d(j['h'], 1));
  }

  factory BrewConfig.fromJson(Map<String, dynamic> j) {
    final stir = _m(j['stir']);
    final pts = _m(j['points']);
    final layouts = <SceneLayout, BrewLayout>{};
    final raw = _m(j['layouts']);
    for (final l in SceneLayout.values) {
      final e = _m(raw[l.name]);
      layouts[l] = BrewLayout(
        BrewSpot.fromJson(e['cauldron']),
        BrewSpot.fromJson(e['gauge']),
        _s(_m(e['strip'])['side'], 'bottom'),
      );
    }
    Map<String, String> strings(Object? v) =>
        _m(v).map((k, x) => MapEntry(k, _s(x)));
    return BrewConfig(
      gauge: GaugeCfg.fromJson(_m(j['gauge'])),
      rhythm: RhythmCfg.fromJson(_m(j['rhythm'])),
      stirsNeeded: _i(stir['needed'], 3),
      minStirDegrees: _d(stir['min_degrees'], 330),
      centreFraction: _d(_m(j['drop'])['centre_fraction'], 0.5),
      pointsWarm: _i(pts['warm'], 10),
      points: {
        for (final e in pts.entries)
          if (e.value is num) e.key: (e.value as num).toInt(),
      },
      pointsElixir: _i(pts['elixir'], 10),
      liquid: _box(
          j['cauldron_liquid'], const Rect.fromLTWH(0.18, 0.26, 0.64, 0.14)),
      gaugeZones:
          _box(j['gauge_zones'], const Rect.fromLTWH(0.3, 0.06, 0.4, 0.88)),
      layouts: layouts,
      texts: strings(j['texts']),
      give: strings(j['give']),
      giveSpots: {
        for (final e in _m(j['give_layout']).entries)
          if (e.value is Map) e.key: BrewSpot.fromJson(e.value),
      },
    );
  }

  /// Reads the block of one guest (`vodyanoy`) from `finale_brew.json`.
  static Future<BrewConfig?> load(String guest, {String? source}) async {
    final j = await _loadJson(assetPath, source);
    if (j == null || j[guest] is! Map) return null;
    return BrewConfig.fromJson(_m(j[guest]));
  }
}

// ── Quest chain ─────────────────────────────────────────────────────────────

class QuestNeed {
  const QuestNeed(this.id, this.task, this.from);
  final String id, task, from;
}

class QuestDef {
  const QuestDef({
    required this.id,
    required this.recipe,
    required this.task,
    required this.needs,
    required this.brew,
    required this.lab,
    required this.firstGive,
    required this.thenGive,
    required this.texts,
  });

  static const String assetPath = 'assets/data/finale_quest.json';

  final String id, recipe, task, brew, lab, firstGive, thenGive;
  final List<QuestNeed> needs;
  final Map<String, String> texts;

  String text(String key) => texts[key] ?? kMissingText;

  factory QuestDef.fromJson(String id, Map<String, dynamic> j) {
    final give = _m(j['give']);
    return QuestDef(
      id: id,
      recipe: _s(j['recipe']),
      task: _s(j['task']),
      brew: _s(j['brew']),
      lab: _s(j['lab']),
      firstGive: _s(give['first']),
      thenGive: _s(give['then']),
      needs: j['needs'] is List
          ? (j['needs'] as List).whereType<Map>().map((e) {
              final n = Map<String, dynamic>.from(e);
              return QuestNeed(_s(n['id']), _s(n['task']), _s(n['from']));
            }).toList()
          : <QuestNeed>[],
      texts: _m(j['texts']).map((k, v) => MapEntry(k, _s(v))),
    );
  }

  /// The quest of one guest id, or null when the file or entry is missing.
  static Future<QuestDef?> load(String guest, {String? source}) async {
    final j = await _loadJson(assetPath, source);
    final quests = _m(j?['quests']);
    if (quests[guest] is! Map) return null;
    return QuestDef.fromJson(guest, _m(quests[guest]));
  }
}
