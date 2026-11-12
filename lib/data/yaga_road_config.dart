import 'dart:convert';

import 'package:flutter/services.dart';

import 'balcony_bats_cfg.dart';

/// Why a field of `yaga_road.json` was rejected.
enum YagaRoadErrorKind { missing, invalid }

/// Thrown by [YagaRoadConfig.fromJson]; names the offending field.
class YagaRoadConfigError implements Exception {
  const YagaRoadConfigError(this.field, this.kind);

  /// Dotted path, e.g. `ropes.ropes[1].length`.
  final String field;
  final YagaRoadErrorKind kind;

  String get message => 'field "$field": ${kind.name}';

  @override
  String toString() => 'YagaRoadConfigError($message)';
}

const List<String> kRoadLayouts = [
  'phonePortrait',
  'tabletPortrait',
  'landscape',
  'phoneLandscape',
];

/// Sound names the scene needs a duration for.
const List<String> kRoadSoundNames = [
  'footsteps',
  'candle_out',
  'creak',
  'wind_howl',
  'apprentice_oh',
  'apprentice_hm',
  'creature_squeak',
  'rope_climb',
  'drop_ripple',
  'laugh_witch_cackle',
  'hut_stomp',
  'spell_wrong',
  'wrong_path_laugh',
  'thunder',
  'ghost_whoosh',
  'laugh_ghost_echo',
];

/// Text keys the scene needs.
const List<String> kRoadTextKeys = [
  'apprentice_dark',
  'creature_pull',
  'apprentice_hut',
  'apprentice_wrong_1',
  'apprentice_wrong_2',
  'apprentice_wrong_3',
  'rope_hint',
  'spell',
  'spell_wrong_front',
  'spell_wrong_moon',
  'spell_wrong_hop',
  'apprentice_inside',
  'hut_drag_hint',
  'apprentice_wizard',
  'btn_go_on',
  'btn_crossroads',
  'btn_back_yaga',
  'wizard_angry',
  'dragon_anger',
  'keeper_anger',
];

// ---------------------------------------------------------------------------
// Reading helpers
// ---------------------------------------------------------------------------

Never _bad(String field) =>
    throw YagaRoadConfigError(field, YagaRoadErrorKind.invalid);

double _num(dynamic v, String f,
    {double lo = double.negativeInfinity,
    double hi = double.infinity,
    bool openLo = false}) {
  if (v is! num) _bad(f);
  final d = v.toDouble();
  if (d.isNaN || d < lo || d > hi || (openLo && d <= lo)) _bad(f);
  return d;
}

int _int(dynamic v, String f, {int lo = 0, int hi = 1 << 30}) {
  if (v is! num || v != v.truncate()) _bad(f);
  final i = v.toInt();
  if (i < lo || i > hi) _bad(f);
  return i;
}

String _str(dynamic v, String f) {
  if (v is! String || v.trim().isEmpty) _bad(f);
  return v;
}

/// A position as image fractions (x, y).
class Pt {
  const Pt(this.x, this.y);
  final double x;
  final double y;

  List<double> toJson() => [x, y];

  @override
  bool operator ==(Object other) =>
      other is Pt && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

Pt _pt(dynamic v, String f) {
  if (v is! List || v.length != 2) _bad(f);
  return Pt(_num(v[0], '$f[0]', lo: 0, hi: 1), _num(v[1], '$f[1]', lo: 0, hi: 1));
}

/// One JSON object plus its dotted path, for precise error messages.
class _R {
  _R(this.m, this.path);
  final Map<String, dynamic> m;
  final String path;

  String f(String k) => path.isEmpty ? k : '$path.$k';

  dynamic raw(String k) {
    final v = m[k];
    if (v == null) {
      throw YagaRoadConfigError(f(k), YagaRoadErrorKind.missing);
    }
    return v;
  }

  Never invalid(String k) => _bad(f(k));

  _R obj(String k) {
    final v = raw(k);
    if (v is! Map) invalid(k);
    return _R(Map<String, dynamic>.from(v), f(k));
  }

  List<_R> objs(String k, {int min = 1}) {
    final v = raw(k);
    if (v is! List || v.length < min) invalid(k);
    return [
      for (var i = 0; i < v.length; i++)
        if (v[i] is Map)
          _R(Map<String, dynamic>.from(v[i] as Map), '${f(k)}[$i]')
        else
          _bad('${f(k)}[$i]'),
    ];
  }

  double frac(String k) => _num(raw(k), f(k), lo: 0, hi: 1);
  double pos(String k) => _num(raw(k), f(k), lo: 0, openLo: true);
  double between(String k, double lo, double hi) =>
      _num(raw(k), f(k), lo: lo, hi: hi);
  int ms(String k) => _int(raw(k), f(k), lo: 1);
  int whole(String k, {int lo = 0, int hi = 1 << 30}) =>
      _int(raw(k), f(k), lo: lo, hi: hi);
  String str(String k) => _str(raw(k), f(k));
  Pt pt(String k) => _pt(raw(k), f(k));

  bool flag(String k) {
    final v = raw(k);
    if (v is! bool) invalid(k);
    return v;
  }

  List<Pt> pts(String k) {
    final v = raw(k);
    if (v is! List || v.isEmpty) invalid(k);
    return [for (var i = 0; i < v.length; i++) _pt(v[i], '${f(k)}[$i]')];
  }

  /// Four layout entries, each parsed by [one].
  Map<String, T> layouts<T>(String k, T Function(dynamic v, String f) one) {
    final o = obj(k);
    return {for (final l in kRoadLayouts) l: one(o.raw(l), o.f(l))};
  }
}

/// Equality by JSON content keeps the many small classes short.
abstract class _Node {
  const _Node();
  Object toJson();

  @override
  bool operator ==(Object other) =>
      other is _Node &&
      other.runtimeType == runtimeType &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

// ---------------------------------------------------------------------------
// road
// ---------------------------------------------------------------------------

class FogLayerCfg extends _Node {
  const FogLayerCfg(
      this.speed, this.sway, this.opacity, this.billows, this.size);
  final double speed;
  final double sway;
  final double opacity;

  /// How many billows this layer draws (a fixed number, so it stays light).
  final int billows;

  /// Radius of one billow as a fraction of the screen width.
  final double size;

  @override
  Map<String, dynamic> toJson() => {
        'speed': speed,
        'sway': sway,
        'opacity': opacity,
        'billows': billows,
        'size': size,
      };
}

/// Thick night fog: the start strength can be full (1.0), and the fog is
/// 3 to 4 layers of billows.
const double kFogStartMin = 0.8;
const double kFogStartMax = 1.0;
const double kFogReduceMin = 0.1;
const double kFogReduceMax = 0.3;
const int kFogLayersMin = 3;
const int kFogLayersMax = 4;

class FogCfg extends _Node {
  const FogCfg(
      this.coverTop, this.startOpacity, this.reducePerStep, this.layers);
  final double coverTop;
  final double startOpacity;
  final double reducePerStep;
  final List<FogLayerCfg> layers;

  factory FogCfg._from(_R r) {
    final layers = [
      for (final l in r.objs('layers', min: kFogLayersMin))
        FogLayerCfg(
          l.pos('speed'),
          l.frac('sway'),
          l.frac('opacity'),
          l.whole('billows', lo: 3, hi: 10),
          l.between('size', 0.1, 0.5),
        ),
    ];
    if (layers.length > kFogLayersMax) r.invalid('layers');
    return FogCfg(
      r.frac('coverTop'),
      r.between('startOpacity', kFogStartMin, kFogStartMax),
      r.between('reducePerStep', kFogReduceMin, kFogReduceMax),
      layers,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'coverTop': coverTop,
        'startOpacity': startOpacity,
        'reducePerStep': reducePerStep,
        'layers': [for (final l in layers) l.toJson()],
      };
}

class StepsCfg extends _Node {
  const StepsCfg(this.count, this.timesMs, this.footstepsLeadMs,
      this.footstepsStopMs, this.cameraMs, this.cameraRise, this.cameraZoom);
  final int count;
  final List<int> timesMs;

  /// The footsteps clip starts this long before each step (its first
  /// footfall is about 200 ms into the recording).
  final int footstepsLeadMs;

  /// The clip is cut this long after it started.
  final int footstepsStopMs;
  final int cameraMs;
  final double cameraRise;
  final double cameraZoom;

  factory StepsCfg._from(_R r) {
    final count = r.whole('count', lo: 1);
    final raw = r.raw('timesMs');
    if (raw is! List || raw.length != count) r.invalid('timesMs');
    return StepsCfg(
      count,
      [
        for (var i = 0; i < raw.length; i++)
          _int(raw[i], '${r.f('timesMs')}[$i]', lo: 1),
      ],
      r.whole('footstepsLeadMs'),
      r.ms('footstepsStopMs'),
      r.ms('cameraMs'),
      r.frac('cameraRise'),
      r.frac('cameraZoom'),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'count': count,
        'timesMs': timesMs,
        'footstepsLeadMs': footstepsLeadMs,
        'footstepsStopMs': footstepsStopMs,
        'cameraMs': cameraMs,
        'cameraRise': cameraRise,
        'cameraZoom': cameraZoom,
      };
}

class RoadSectionCfg extends _Node {
  const RoadSectionCfg(this.backdrop, this.fadeInSec, this.focus, this.fog,
      this.steps, this.footprints);
  final String backdrop;
  final double fadeInSec;
  final Map<String, Pt> focus;
  final FogCfg fog;
  final StepsCfg steps;
  final List<Pt> footprints;

  factory RoadSectionCfg._from(_R r) => RoadSectionCfg(
        r.str('backdrop'),
        r.pos('fadeInSec'),
        r.layouts('focus', _pt),
        FogCfg._from(r.obj('fog')),
        StepsCfg._from(r.obj('steps')),
        r.pts('footprints'),
      );

  @override
  Map<String, dynamic> toJson() => {
        'backdrop': backdrop,
        'fadeInSec': fadeInSec,
        'focus': {for (final e in focus.entries) e.key: e.value.toJson()},
        'fog': fog.toJson(),
        'steps': steps.toJson(),
        'footprints': [for (final p in footprints) p.toJson()],
      };
}

// ---------------------------------------------------------------------------
// dark
// ---------------------------------------------------------------------------

class HandPrintsCfg extends _Node {
  const HandPrintsCfg(this.min, this.max, this.gapMinMs, this.gapMaxMs,
      this.left, this.right);
  final int min;
  final int max;
  final int gapMinMs;
  final int gapMaxMs;
  final List<Pt> left;
  final List<Pt> right;

  factory HandPrintsCfg._from(_R r) {
    final min = r.whole('min', lo: 4, hi: 6);
    final max = r.whole('max', lo: 4, hi: 6);
    if (min > max) r.invalid('max');
    final gapMin = r.ms('gapMinMs');
    final gapMax = r.ms('gapMaxMs');
    if (gapMin > gapMax) r.invalid('gapMaxMs');
    return HandPrintsCfg(min, max, gapMin, gapMax, r.pts('left'), r.pts('right'));
  }

  @override
  Map<String, dynamic> toJson() => {
        'min': min,
        'max': max,
        'gapMinMs': gapMinMs,
        'gapMaxMs': gapMaxMs,
        'left': [for (final p in left) p.toJson()],
        'right': [for (final p in right) p.toJson()],
      };
}

class GhostCfg extends _Node {
  const GhostCfg(this.seconds, this.fps, this.height, this.y);
  final double seconds;
  final int fps;
  final double height;
  final double y;

  factory GhostCfg._from(_R r) => GhostCfg(
        r.between('seconds', 2, 4),
        r.whole('fps', lo: 1, hi: 60),
        r.frac('height'),
        r.frac('y'),
      );

  @override
  Map<String, dynamic> toJson() =>
      {'seconds': seconds, 'fps': fps, 'height': height, 'y': y};
}

/// Code-drawn life in the dark: eyes that open and close, fireflies and
/// barely visible tree silhouettes at the edges.
class DarkLifeCfg extends _Node {
  const DarkLifeCfg({
    required this.eyeNewMinMs,
    required this.eyeNewMaxMs,
    required this.eyeLifeMs,
    required this.eyeSize,
    required this.fireflies,
    required this.treeOpacity,
    required this.treeWidth,
    required this.ropesStrength,
  });

  /// A new pair of eyes opens somewhere else every [min, max] ms.
  final int eyeNewMinMs;
  final int eyeNewMaxMs;

  /// How long a pair stays (open, blink, close). At most 3 pairs at once.
  final int eyeLifeMs;

  /// Distance between the two eyes, as a fraction of the screen height.
  final double eyeSize;
  final int fireflies;
  final double treeOpacity;

  /// Width of each tree silhouette, as a fraction of the screen width.
  final double treeWidth;

  /// How strong the life is while the ropes are active (dark stage = 1).
  final double ropesStrength;

  factory DarkLifeCfg._from(_R r) {
    final lo = r.ms('eyeNewMinMs');
    final hi = r.ms('eyeNewMaxMs');
    if (lo > hi) r.invalid('eyeNewMaxMs');
    final life = r.ms('eyeLifeMs');
    // Never more than 3 pairs at the same time.
    if (life > lo * 3) r.invalid('eyeLifeMs');
    return DarkLifeCfg(
      eyeNewMinMs: lo,
      eyeNewMaxMs: hi,
      eyeLifeMs: life,
      eyeSize: r.between('eyeSize', 0.001, 0.1),
      fireflies: r.whole('fireflies', hi: 12),
      treeOpacity: r.between('treeOpacity', 0, 0.4),
      treeWidth: r.between('treeWidth', 0.02, 0.4),
      ropesStrength: r.between('ropesStrength', 0, 1),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'eyeNewMinMs': eyeNewMinMs,
        'eyeNewMaxMs': eyeNewMaxMs,
        'eyeLifeMs': eyeLifeMs,
        'eyeSize': eyeSize,
        'fireflies': fireflies,
        'treeOpacity': treeOpacity,
        'treeWidth': treeWidth,
        'ropesStrength': ropesStrength,
      };
}

class DarkCfg extends _Node {
  const DarkCfg(this.candleOutSec, this.windLeadMs, this.apprenticeAtMs,
      this.handPrintsAtMs, this.afterPrintsMs, this.handPrints, this.ghost,
      this.life);
  final double candleOutSec;
  final int windLeadMs;

  /// The timeline starts when the light dies (the ghost flies at 0).
  final int apprenticeAtMs;
  final int handPrintsAtMs;

  /// Pause between the last hand print and the ropes.
  final int afterPrintsMs;
  final HandPrintsCfg handPrints;
  final GhostCfg ghost;
  final DarkLifeCfg life;

  factory DarkCfg._from(_R r) => DarkCfg(
        r.pos('candleOutSec'),
        r.ms('windLeadMs'),
        r.whole('apprenticeAtMs'),
        r.whole('handPrintsAtMs'),
        r.whole('afterPrintsMs'),
        HandPrintsCfg._from(r.obj('handPrints')),
        GhostCfg._from(r.obj('ghost')),
        DarkLifeCfg._from(r.obj('life')),
      );

  @override
  Map<String, dynamic> toJson() => {
        'candleOutSec': candleOutSec,
        'windLeadMs': windLeadMs,
        'apprenticeAtMs': apprenticeAtMs,
        'handPrintsAtMs': handPrintsAtMs,
        'afterPrintsMs': afterPrintsMs,
        'handPrints': handPrints.toJson(),
        'ghost': ghost.toJson(),
        'life': life.toJson(),
      };
}

// ---------------------------------------------------------------------------
// ropes
// ---------------------------------------------------------------------------

class RopeCfg extends _Node {
  const RopeCfg(this.x, this.length);
  final double x;
  final double length;

  @override
  Map<String, dynamic> toJson() => {'x': x, 'length': length};
}

/// The standing candle under the hint text (top centre).
class CandleCfg extends _Node {
  const CandleCfg(this.heightPx, this.gapPx);

  /// Height of the candle picture in logical pixels.
  final double heightPx;

  /// Space between the hint text and the candle.
  final double gapPx;

  @override
  Map<String, dynamic> toJson() => {'heightPx': heightPx, 'gapPx': gapPx};
}

/// The whisper above the ropes and the one-time hand gesture.
class HintCfg extends _Node {
  const HintCfg(this.breathSec, this.handMs);

  /// One breath (glow up and down) of the hint text.
  final double breathSec;

  /// Length of the hand gesture: fade in, slide down, fade out.
  final int handMs;

  @override
  Map<String, dynamic> toJson() => {'breathSec': breathSec, 'handMs': handMs};
}

/// Help after several wrong pulls in a row: the right creature gets a soft
/// hint, and a stronger one after more misses.
class AssistCfg extends _Node {
  const AssistCfg({
    required this.softAfter,
    required this.strongAfter,
    required this.softGlow,
    required this.strongGlow,
    required this.pulseSec,
    required this.wiggleMs,
    required this.wiggleDeg,
  });

  /// Wrong pulls in a row before the soft hint shows.
  final int softAfter;

  /// Wrong pulls in a row before the strong (pulsing) hint shows.
  final int strongAfter;

  /// Opacity of the warm glow, soft and strong (at its brightest).
  final double softGlow;
  final double strongGlow;

  /// One pulse of the strong glow.
  final double pulseSec;

  /// The one extra wiggle when the creature appears.
  final int wiggleMs;
  final double wiggleDeg;

  factory AssistCfg._from(_R r) {
    final soft = r.whole('softAfter', lo: 1, hi: 20);
    final strong = r.whole('strongAfter', lo: 1, hi: 40);
    if (strong < soft) r.invalid('strongAfter');
    final softGlow = r.frac('softGlow');
    final strongGlow = r.frac('strongGlow');
    if (strongGlow < softGlow) r.invalid('strongGlow');
    return AssistCfg(
      softAfter: soft,
      strongAfter: strong,
      softGlow: softGlow,
      strongGlow: strongGlow,
      pulseSec: r.pos('pulseSec'),
      wiggleMs: r.ms('wiggleMs'),
      wiggleDeg: r.between('wiggleDeg', 0, 30),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'softAfter': softAfter,
        'strongAfter': strongAfter,
        'softGlow': softGlow,
        'strongGlow': strongGlow,
        'pulseSec': pulseSec,
        'wiggleMs': wiggleMs,
        'wiggleDeg': wiggleDeg,
      };
}

class RopesCfg extends _Node {
  const RopesCfg({
    required this.timerSeconds,
    required this.ropes,
    required this.pullDistance,
    required this.tapTolerance,
    required this.climbStartSpeed,
    required this.climbSpeed,
    required this.climbRampSec,
    required this.minY,
    required this.lowerSec,
    required this.appearDelaySec,
    required this.scrambleSec,
    required this.restartPauseSec,
    required this.creatureHeight,
    required this.bubbleSpeakerColor,
    required this.candle,
    required this.pullBubbleMs,
    required this.hint,
    required this.assist,
  });

  final double timerSeconds;
  final List<RopeCfg> ropes;
  final double pullDistance;
  final double tapTolerance;
  final double climbStartSpeed;
  final double climbSpeed;
  final double climbRampSec;
  final double minY;
  final double lowerSec;
  final double appearDelaySec;
  final double scrambleSec;
  final double restartPauseSec;
  final double creatureHeight;
  final String bubbleSpeakerColor;
  final CandleCfg candle;

  /// How long each "Pull me!" bubble stays; they show one after another.
  final int pullBubbleMs;
  final HintCfg hint;
  final AssistCfg assist;

  factory RopesCfg._from(_R r) {
    final pull = r.frac('pullDistance');
    if (pull <= 0) r.invalid('pullDistance');
    final minY = r.frac('minY');
    final startSpeed = r.pos('climbStartSpeed');
    final speed = r.pos('climbSpeed');
    if (startSpeed >= speed) r.invalid('climbStartSpeed');

    final ropeRows = r.objs('ropes', min: 3);
    if (ropeRows.length != 3) r.invalid('ropes');
    final ropes = <RopeCfg>[];
    for (final row in ropeRows) {
      final len = row.frac('length');
      // A full pull must still end at or below the highest resting point.
      if (len - pull < minY) row.invalid('length');
      for (final other in ropes) {
        if (other.length == len) row.invalid('length');
      }
      ropes.add(RopeCfg(row.frac('x'), len));
    }

    final color = r.str('bubbleSpeakerColor');
    if (int.tryParse(color) == null) r.invalid('bubbleSpeakerColor');

    final c = r.obj('candle');
    final h = r.obj('hint');
    return RopesCfg(
      timerSeconds: r.pos('timerSeconds'),
      ropes: ropes,
      pullDistance: pull,
      tapTolerance: r.frac('tapTolerance'),
      climbStartSpeed: startSpeed,
      climbSpeed: speed,
      climbRampSec: r.pos('climbRampSec'),
      minY: minY,
      lowerSec: r.pos('lowerSec'),
      appearDelaySec: r.pos('appearDelaySec'),
      scrambleSec: r.pos('scrambleSec'),
      restartPauseSec: r.pos('restartPauseSec'),
      creatureHeight: r.frac('creatureHeight'),
      bubbleSpeakerColor: color,
      candle: CandleCfg(c.between('heightPx', 8, 200), c.between('gapPx', 0, 100)),
      pullBubbleMs: r.ms('pullBubbleMs'),
      hint: HintCfg(h.pos('breathSec'), h.ms('handMs')),
      assist: AssistCfg._from(r.obj('assist')),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'timerSeconds': timerSeconds,
        'ropes': [for (final r in ropes) r.toJson()],
        'pullDistance': pullDistance,
        'tapTolerance': tapTolerance,
        'climbStartSpeed': climbStartSpeed,
        'climbSpeed': climbSpeed,
        'climbRampSec': climbRampSec,
        'minY': minY,
        'lowerSec': lowerSec,
        'appearDelaySec': appearDelaySec,
        'scrambleSec': scrambleSec,
        'restartPauseSec': restartPauseSec,
        'creatureHeight': creatureHeight,
        'bubbleSpeakerColor': bubbleSpeakerColor,
        'candle': candle.toJson(),
        'pullBubbleMs': pullBubbleMs,
        'hint': hint.toJson(),
        'assist': assist.toJson(),
      };
}

// ---------------------------------------------------------------------------
// glade
// ---------------------------------------------------------------------------

class ClipCfg extends _Node {
  const ClipCfg(this.dir, this.prefix, this.count, this.fps);
  final String dir;
  final String prefix;
  final int count;
  final int fps;

  factory ClipCfg._from(_R r) => ClipCfg(
        r.str('dir'),
        r.str('prefix'),
        r.whole('count', lo: 1),
        r.whole('fps', lo: 1, hi: 60),
      );

  @override
  Map<String, dynamic> toJson() =>
      {'dir': dir, 'prefix': prefix, 'count': count, 'fps': fps};
}

class DoorCfg extends _Node {
  const DoorCfg(this.x, this.y, this.size, this.pulseSec);
  final double x;
  final double y;
  final double size;
  final double pulseSec;

  @override
  Map<String, dynamic> toJson() =>
      {'x': x, 'y': y, 'size': size, 'pulseSec': pulseSec};
}

/// The four spell cards: gold glow, fading, and the wobble of the hut.
class SpellCardsCfg extends _Node {
  const SpellCardsCfg(this.glowMs, this.fadeMs, this.wobbleMs, this.wobblePx);

  /// The right card glows gold this long before the hut turns.
  final int glowMs;
  final int fadeMs;
  final int wobbleMs;
  final double wobblePx;

  @override
  Map<String, dynamic> toJson() => {
        'glowMs': glowMs,
        'fadeMs': fadeMs,
        'wobbleMs': wobbleMs,
        'wobblePx': wobblePx,
      };
}

class GladeCfg extends _Node {
  const GladeCfg(this.ringsSec, this.crossfadeMs, this.wait, this.turn,
      this.door, this.imageCacheMiB, this.turnWaitMaxMs, this.spellCards);
  final double ringsSec;
  final int crossfadeMs;
  final ClipCfg wait;
  final ClipCfg turn;
  final DoorCfg door;
  final int imageCacheMiB;

  /// The hut starts turning at the latest this long after the right spell,
  /// even when some turn frames are still not decoded.
  final int turnWaitMaxMs;
  final SpellCardsCfg spellCards;

  factory GladeCfg._from(_R r) {
    final d = r.obj('door');
    final c = r.obj('spellCards');
    return GladeCfg(
      r.pos('ringsSec'),
      r.whole('crossfadeMs', lo: 300, hi: 300),
      ClipCfg._from(r.obj('wait')),
      ClipCfg._from(r.obj('turn')),
      DoorCfg(d.frac('x'), d.frac('y'), d.frac('size'), d.pos('pulseSec')),
      r.whole('imageCacheMiB', lo: 1),
      r.ms('turnWaitMaxMs'),
      SpellCardsCfg(c.ms('glowMs'), c.ms('fadeMs'), c.ms('wobbleMs'),
          c.between('wobblePx', 0, 24)),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'ringsSec': ringsSec,
        'crossfadeMs': crossfadeMs,
        'wait': wait.toJson(),
        'turn': turn.toJson(),
        'door': door.toJson(),
        'imageCacheMiB': imageCacheMiB,
        'turnWaitMaxMs': turnWaitMaxMs,
        'spellCards': spellCards.toJson(),
      };
}

// ---------------------------------------------------------------------------
// wrong, wizardRoad, hut
// ---------------------------------------------------------------------------

class WrongCfg extends _Node {
  const WrongCfg(this.flashMs, this.afterFlashMs, this.fadeBackMs, this.lines);
  final int flashMs;
  final int afterFlashMs;
  final int fadeBackMs;

  /// Three helper lines, or empty when the file is unreadable (fallback).
  final List<String> lines;

  factory WrongCfg._from(_R r) {
    final raw = r.raw('lines');
    if (raw is! List || (raw.isNotEmpty && raw.length != 3)) r.invalid('lines');
    return WrongCfg(
      r.ms('flashMs'),
      r.ms('afterFlashMs'),
      r.ms('fadeBackMs'),
      [
        for (var i = 0; i < raw.length; i++)
          _str(raw[i], '${r.f('lines')}[$i]'),
      ],
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'flashMs': flashMs,
        'afterFlashMs': afterFlashMs,
        'fadeBackMs': fadeBackMs,
        'lines': lines,
      };
}

/// A lightning flash is short and never a white sheet.
const int kMaxFlashMs = 150;
const double kMaxFlashOpacity = 0.6;

class LightningCfg extends _Node {
  const LightningCfg({
    required this.min,
    required this.max,
    required this.flashMinMs,
    required this.flashMaxMs,
    required this.gapMinMs,
    required this.gapMaxMs,
    required this.shakeMinMs,
    required this.shakeMaxMs,
    required this.shakePx,
    required this.darken,
    required this.flashOpacity,
  });
  final int min;
  final int max;
  final int flashMinMs;
  final int flashMaxMs;
  final int gapMinMs;
  final int gapMaxMs;
  final int shakeMinMs;
  final int shakeMaxMs;
  final double shakePx;
  final double darken;

  /// Strongest white of a flash (never above [kMaxFlashOpacity]).
  final double flashOpacity;

  factory LightningCfg._from(_R r) {
    final min = r.whole('min', lo: 2, hi: 3);
    final max = r.whole('max', lo: 2, hi: 3);
    if (min > max) r.invalid('max');
    int upper(String lo, String hi) {
      final a = r.ms(lo);
      final b = r.ms(hi);
      if (a > b) r.invalid(hi);
      return b;
    }

    final flashMin = r.ms('flashMinMs');
    final gapMin = r.ms('gapMinMs');
    final shakeMin = r.ms('shakeMinMs');
    return LightningCfg(
      min: min,
      max: max,
      flashMinMs: flashMin,
      flashMaxMs: _flashMax(r, upper('flashMinMs', 'flashMaxMs')),
      gapMinMs: gapMin,
      gapMaxMs: upper('gapMinMs', 'gapMaxMs'),
      shakeMinMs: shakeMin,
      shakeMaxMs: upper('shakeMinMs', 'shakeMaxMs'),
      shakePx: r.between('shakePx', 0, 12),
      darken: r.frac('darken'),
      flashOpacity: r.between('flashOpacity', 0, kMaxFlashOpacity),
    );
  }

  static int _flashMax(_R r, int v) {
    if (v > kMaxFlashMs) r.invalid('flashMaxMs');
    return v;
  }

  @override
  Map<String, dynamic> toJson() => {
        'min': min,
        'max': max,
        'flashMinMs': flashMinMs,
        'flashMaxMs': flashMaxMs,
        'gapMinMs': gapMinMs,
        'gapMaxMs': gapMaxMs,
        'shakeMinMs': shakeMinMs,
        'shakeMaxMs': shakeMaxMs,
        'shakePx': shakePx,
        'darken': darken,
        'flashOpacity': flashOpacity,
      };
}

BalconyBatsCfg _balconyBats(_R b) => BalconyBatsCfg(
      image: b.str('image'),
      count: b.whole('count', lo: 1, hi: 4),
      height: b.between('height', 0.005, 0.2),
      flapHz: b.between('flapHz', 1, 12),
      flapMin: b.between('flapMin', 0.5, 1),
      centerDx: b.between('centerDx', -0.3, 0.3),
      centerDy: b.between('centerDy', -0.3, 0.3),
      radiusX: b.between('radiusX', 0.01, 0.3),
      radiusY: b.between('radiusY', 0.005, 0.2),
      radiusStep: b.between('radiusStep', 0, 0.1),
    );

class WizardRoadCfg extends _Node {
  const WizardRoadCfg(this.backdrop, this.fadeMs, this.balcony, this.clouds,
      this.lightning, this.whirlMs, this.fadeToCrossroadsMs, this.bats);
  final String backdrop;
  final int fadeMs;
  final Pt balcony;
  final Pt clouds;
  final LightningCfg lightning;
  final int whirlMs;
  final int fadeToCrossroadsMs;

  /// The bats that circle near the top of the tower.
  final BalconyBatsCfg bats;

  factory WizardRoadCfg._from(_R r) => WizardRoadCfg(
        r.str('backdrop'),
        r.whole('fadeMs', lo: 300, hi: 800),
        r.pt('balcony'),
        r.pt('clouds'),
        LightningCfg._from(r.obj('lightning')),
        r.ms('whirlMs'),
        r.ms('fadeToCrossroadsMs'),
        _balconyBats(r.obj('bats')),
      );

  @override
  Map<String, dynamic> toJson() => {
        'backdrop': backdrop,
        'fadeMs': fadeMs,
        'balcony': balcony.toJson(),
        'clouds': clouds.toJson(),
        'lightning': lightning.toJson(),
        'whirlMs': whirlMs,
        'fadeToCrossroadsMs': fadeToCrossroadsMs,
        'bats': bats.toJson(),
      };
}

class PanCfg extends _Node {
  const PanCfg(this.enabled, this.windowX, this.fireX, this.periodSec);
  final bool enabled;
  final double windowX;
  final double fireX;
  final double periodSec;

  @override
  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'windowX': windowX,
        'fireX': fireX,
        'periodSec': periodSec,
      };
}

class HutCfg extends _Node {
  const HutCfg({
    required this.backdrop,
    required this.openFadeMs,
    required this.focusX,
    required this.pan,
    required this.fire,
    required this.cauldron,
    required this.lantern,
    required this.fireParticles,
    required this.steamParticles,
    required this.lanternGlowSec,
    required this.glideMs,
    required this.hintMs,
  });
  final String backdrop;
  final int openFadeMs;
  final Map<String, double> focusX;
  final PanCfg pan;
  final Pt fire;
  final Pt cauldron;
  final Pt lantern;
  final int fireParticles;
  final int steamParticles;
  final double lanternGlowSec;

  /// On a narrow screen the view glides from the left edge to the centre.
  final int glideMs;

  /// How long the "drag to look around" hint stays after the glide.
  final int hintMs;

  factory HutCfg._from(_R r) {
    final fireN = r.whole('fireParticles');
    final steamN = r.whole('steamParticles');
    // One extra particle is reserved for the lantern glow.
    if (fireN + steamN + 1 > 30) r.invalid('steamParticles');
    final p = r.obj('pan');
    return HutCfg(
      backdrop: r.str('backdrop'),
      openFadeMs: r.whole('openFadeMs', lo: 500, hi: 1000),
      focusX: r.layouts('focusX', (v, f) => _num(v, f, lo: 0, hi: 1)),
      pan: PanCfg(
          p.flag('enabled'), p.frac('windowX'), p.frac('fireX'), p.pos('periodSec')),
      fire: r.pt('fire'),
      cauldron: r.pt('cauldron'),
      lantern: r.pt('lantern'),
      fireParticles: fireN,
      steamParticles: steamN,
      lanternGlowSec: r.pos('lanternGlowSec'),
      glideMs: r.ms('glideMs'),
      hintMs: r.ms('hintMs'),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'backdrop': backdrop,
        'openFadeMs': openFadeMs,
        'focusX': focusX,
        'pan': pan.toJson(),
        'fire': fire.toJson(),
        'cauldron': cauldron.toJson(),
        'lantern': lantern.toJson(),
        'fireParticles': fireParticles,
        'steamParticles': steamParticles,
        'lanternGlowSec': lanternGlowSec,
        'glideMs': glideMs,
        'hintMs': hintMs,
      };
}

// ---------------------------------------------------------------------------
// Whole config
// ---------------------------------------------------------------------------

class YagaRoadConfig extends _Node {
  const YagaRoadConfig({
    required this.scene,
    required this.note,
    required this.road,
    required this.dark,
    required this.ropes,
    required this.glade,
    required this.wrong,
    required this.wizardRoad,
    required this.hut,
    required this.sounds,
    required this.texts,
  });

  final String scene;
  final String note;
  final RoadSectionCfg road;
  final DarkCfg dark;
  final RopesCfg ropes;
  final GladeCfg glade;
  final WrongCfg wrong;
  final WizardRoadCfg wizardRoad;
  final HutCfg hut;

  /// Sound name -> length in seconds.
  final Map<String, double> sounds;

  /// Text key -> exact author text.
  final Map<String, String> texts;

  /// The last config that parsed; never replaced by a failed parse.
  static YagaRoadConfig? lastGood;

  static const String assetPath = 'assets/data/scenes/yaga_road.json';

  factory YagaRoadConfig.fromJson(Map<String, dynamic> json) {
    final r = _R(json, '');
    final soundsRow = r.obj('sounds');
    final textsRow = r.obj('texts');
    return YagaRoadConfig(
      scene: r.str('scene'),
      note: r.str('note'),
      road: RoadSectionCfg._from(r.obj('road')),
      dark: DarkCfg._from(r.obj('dark')),
      ropes: RopesCfg._from(r.obj('ropes')),
      glade: GladeCfg._from(r.obj('glade')),
      wrong: WrongCfg._from(r.obj('wrong')),
      wizardRoad: WizardRoadCfg._from(r.obj('wizardRoad')),
      hut: HutCfg._from(r.obj('hut')),
      sounds: {
        for (final k in kRoadSoundNames) k: soundsRow.pos(k),
        for (final k in soundsRow.m.keys)
          if (!kRoadSoundNames.contains(k)) k: soundsRow.pos(k),
      },
      texts: {
        for (final k in kRoadTextKeys) k: textsRow.str(k),
        for (final k in textsRow.m.keys)
          if (!kRoadTextKeys.contains(k)) k: textsRow.str(k),
      },
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'scene': scene,
        'note': note,
        'road': road.toJson(),
        'dark': dark.toJson(),
        'ropes': ropes.toJson(),
        'glade': glade.toJson(),
        'wrong': wrong.toJson(),
        'wizardRoad': wizardRoad.toJson(),
        'hut': hut.toJson(),
        'sounds': sounds,
        'texts': texts,
      };

  /// Reads the asset once and keeps it in [lastGood].
  ///
  /// A later call returns [lastGood] unless [reload] is true. When parsing
  /// fails this throws [YagaRoadConfigError] and leaves [lastGood] alone.
  /// [source] replaces the asset text (for tests).
  static Future<YagaRoadConfig> load({bool reload = false, String? source}) async {
    final cached = lastGood;
    if (cached != null && !reload && source == null) return cached;
    final text = source ?? await rootBundle.loadString(assetPath);
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const YagaRoadConfigError('root', YagaRoadErrorKind.invalid);
    }
    if (decoded is! Map) {
      throw const YagaRoadConfigError('root', YagaRoadErrorKind.invalid);
    }
    final parsed = YagaRoadConfig.fromJson(Map<String, dynamic>.from(decoded));
    lastGood = parsed;
    return parsed;
  }
}
