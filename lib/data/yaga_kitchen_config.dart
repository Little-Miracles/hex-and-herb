import 'dart:convert';
import 'package:flutter/services.dart';

import '../game/hunt_zones.dart' show HuntZone;
import '../game/hut_steps.dart' show CatEyesCfg, HuntConfig;

/// Thrown by [YagaKitchenConfig.fromJson]; names the offending field.
class KitchenConfigError implements Exception {
  const KitchenConfigError(this.field);
  final String field;

  @override
  String toString() => 'KitchenConfigError(field "$field")';
}

/// Visible marker for a text the author has not given yet.
const String kMissingText = 'TODO: text from author';

Never _bad(String f) => throw KitchenConfigError(f);

Map<String, dynamic> _map(dynamic v, String f) {
  if (v is! Map) _bad(f);
  return Map<String, dynamic>.from(v);
}

List<dynamic> _list(dynamic v, String f, {int min = 0}) {
  if (v is! List || v.length < min) _bad(f);
  return v;
}

String _str(dynamic v, String f) {
  if (v is! String || v.trim().isEmpty) _bad(f);
  return v;
}

double _num(dynamic v, String f, {double lo = 0, double hi = 1e9}) {
  if (v is! num || v.isNaN || v < lo || v > hi) _bad(f);
  return v.toDouble();
}

int _int(dynamic v, String f, {int lo = 0, int hi = 1 << 30}) {
  if (v is! num || v != v.truncate() || v < lo || v > hi) _bad(f);
  return v.toInt();
}

bool _bool(dynamic v, String f) {
  if (v is! bool) _bad(f);
  return v;
}

/// A text that may be absent for a right item; a wrong item without a line
/// shows [kMissingText].
String? _line(dynamic v, String f, {required bool needed}) {
  if (v == null) return needed ? kMissingText : null;
  return _str(v, f);
}

Rect _rect(dynamic v, String f, Size picture) {
  final l = _list(v, f);
  if (l.length != 4) _bad(f);
  final r = Rect.fromLTRB(
    _num(l[0], '$f[0]', hi: picture.width),
    _num(l[1], '$f[1]', hi: picture.height),
    _num(l[2], '$f[2]', hi: picture.width),
    _num(l[3], '$f[3]', hi: picture.height),
  );
  if (r.width <= 0 || r.height <= 0) _bad(f);
  return r;
}

/// Builds the herb hunt rules from the `hunt` block; [texts] is the file's
/// `texts` map (the ledger texts come from it).
HuntConfig huntFromJson(
    Map<String, dynamic> json, Size picture, Map<String, String> texts) {
  final zoneRows = _list(json['zones'], 'hunt.zones', min: 1);
  final zones = <HuntZone>[];
  for (var i = 0; i < zoneRows.length; i++) {
    final f = 'hunt.zones[$i]';
    final z = _map(zoneRows[i], f);
    zones.add(HuntZone(_str(z['id'], '$f.id'), _bool(z['right'], '$f.right'),
        _rect(z['rect'], '$f.rect', picture)));
  }
  if (zones.map((z) => z.id).toSet().length != zones.length) {
    _bad('hunt.zones');
  }
  final sway = _map(json['swayHerbIds'], 'hunt.swayHerbIds');
  final eyes = _map(json['catEyes'], 'hunt.catEyes');
  return HuntConfig(
    zones: zones,
    grindSteps: _int(json['grindSteps'], 'hunt.grindSteps', lo: 1, hi: 100),
    pointsHerb: _int(json['pointsHerb'], 'hunt.pointsHerb'),
    pointsDecoy: _int(json['pointsDecoy'], 'hunt.pointsDecoy'),
    pointsDone: _int(json['pointsDone'], 'hunt.pointsDone'),
    pointsBase: _int(json['pointsBase'], 'hunt.pointsBase'),
    texts: texts,
    swayHerbIds: {
      for (final e in sway.entries) e.key: _str(e.value, 'hunt.swayHerbIds.${e.key}'),
    },
    catEyes: CatEyesCfg(
      x: _num(eyes['x'], 'hunt.catEyes.x', hi: picture.width),
      y: _num(eyes['y'], 'hunt.catEyes.y', hi: picture.height),
      gap: _num(eyes['gap'], 'hunt.catEyes.gap', hi: 100),
      radius: _num(eyes['radius'], 'hunt.catEyes.radius', lo: 0.5, hi: 50),
      imageW: _num(eyes['imageW'], 'hunt.catEyes.imageW', lo: 1),
      imageH: _num(eyes['imageH'], 'hunt.catEyes.imageH', lo: 1),
    ),
    tableViewX: _num(json['tableViewX'], 'hunt.tableViewX', hi: 1),
    mortarGlideMs: _int(json['mortarGlideMs'], 'hunt.mortarGlideMs', lo: 1),
    circleDeg: _num(json['circleDeg'], 'hunt.circleDeg', lo: 1, hi: 360),
    tapMaxMs: _int(json['tapMaxMs'], 'hunt.tapMaxMs', lo: 1),
    tapMaxMovePx: _num(json['tapMaxMovePx'], 'hunt.tapMaxMovePx', lo: 1),
    maxLeafBits: _int(json['maxLeafBits'], 'hunt.maxLeafBits', lo: 1, hi: 30),
    leafLifeMs: _int(json['leafLifeMs'], 'hunt.leafLifeMs', lo: 1),
    minHitPx: _num(json['minHitPx'], 'hunt.minHitPx', lo: 1),
    decoyBubbleMs: _int(json['decoyBubbleMs'], 'hunt.decoyBubbleMs', lo: 1),
    flyToSlotMs: _int(json['flyToSlotMs'], 'hunt.flyToSlotMs', lo: 400, hi: 800),
  );
}

/// A hanging herb bundle in the picture.
class HerbSpot {
  const HerbSpot(this.id, this.item, this.name, this.correct, this.rect,
      this.line,
      {this.drawn});
  final String id;
  final String item;
  final String name;
  final bool correct;

  /// Picture pixels.
  final Rect rect;

  /// Shown after a wrong tap; null for a right bundle.
  final String? line;

  /// Name of the code-drawn bundle (`mint`, `dill` ...) when the picture has
  /// no bundle there; null for the picture's own bundles.
  final String? drawn;
}

class ShelfSpot {
  const ShelfSpot(this.id, this.rect);
  final String id;
  final Rect rect;
}

class JarDef {
  const JarDef(this.item, this.name, this.correct, this.line);
  final String item;
  final String name;
  final bool correct;
  final String? line;

  /// Hit id and journal id part of the jar.
  String get id => 'jar_$item';
}

/// What a jar spot looks like (all drawn in code).
enum SpotKind { jar, pot, sack }

/// A place in the hut where a jar, pot or sack stands (not the cupboard).
class JarSpotDef {
  const JarSpotDef(this.id, this.kind, this.shape, this.foot, this.height);
  final String id;
  final SpotKind kind;

  /// `JarShape` name for a jar; free text for the others.
  final String shape;

  /// Bottom centre in picture pixels: the surface the thing stands on.
  final Offset foot;
  final double height;

  double get width => height * (kind == SpotKind.jar ? 0.8 : 1.0);

  /// Where it is in the picture.
  Rect get rect =>
      Rect.fromLTWH(foot.dx - width / 2, foot.dy - height, width, height);

  /// A little bigger than the thing, for fingers.
  Rect get hitRect => rect.inflate(6);

  /// Hit id.
  String get hitId => 'spot_$id';
}

/// The wooden bucket with the rubbish, a real picture.
class BucketCfg {
  const BucketCfg(this.id, this.image, this.foot, this.height);
  final String id;
  final String image;
  final Offset foot;
  final double height;

  Rect get rect =>
      Rect.fromLTWH(foot.dx - height / 2, foot.dy - height, height, height);

  /// The picture has empty margins; the tap area is the bucket itself.
  Rect get hitRect => Rect.fromLTRB(
      foot.dx - height * 0.25, foot.dy - height * 0.9, foot.dx + height * 0.25,
      foot.dy - height * 0.05);
  String get hitId => 'spot_$id';
}

/// One picture of Baba Yaga the guide.
class GuidePoseCfg {
  const GuidePoseCfg(this.image, this.size, this.face, this.faceSize);
  final String image;

  /// Picture pixels (width, height).
  final Size size;

  /// Centre of the face, fractions of the sprite (x of width, y of height).
  final Offset face;

  /// Face width and height, fractions of the sprite width and height.
  final Offset faceSize;

  double get aspect => size.width / size.height;
}

class GuideCfg {
  const GuideCfg(this.idleSec, this.heightFraction, this.feetY, this.leftX,
      this.rightX, this.list, this.point, this.herbs);
  final int idleSec;

  /// Her height as a fraction of the PICTURE height (not the screen).
  final double heightFraction;

  /// Where her feet stand on the floor, and the picture x of her centre at
  /// the left and at the right edge; all in picture pixels.
  final double feetY;
  final double leftX;
  final double rightX;

  /// The six ingredients of the little list, in order.
  final List<String> list;
  final GuidePoseCfg point;
  final GuidePoseCfg herbs;
}

class SwayCfg {
  const SwayCfg(this.minSec, this.maxSec, this.degrees);
  final double minSec;
  final double maxSec;
  final double degrees;
}

class AloeCfg {
  const AloeCfg(this.item, this.name, this.center, this.width, this.hitPad,
      this.table);
  final String item;
  final String name;
  final Offset center;
  final double width;
  final double hitPad;
  final Rect table;

  /// The leaf picture is 600 x 156.
  Rect get leafRect => Rect.fromCenter(
      center: center, width: width, height: width * 156 / 600);
  Rect get hitRect => leafRect.inflate(hitPad);
}

class VesselDef {
  const VesselDef(this.id, this.name, this.correct);
  final String id;
  final String name;
  final bool correct;
}

class PeekCfg {
  const PeekCfg(this.id, this.image, this.edgeX, this.feetY, this.height,
      this.dir);
  final String id;
  final String image;
  final double edgeX;
  final double feetY;
  final double height;

  /// -1: the skeleton comes out to the left of the edge, 1: to the right.
  final int dir;
}

class WalkCfg {
  const WalkCfg(this.image, this.feetY, this.height, this.fromX, this.toX,
      this.seconds);
  final String image;
  final double feetY;
  final double height;
  final double fromX;
  final double toX;
  final double seconds;
}

class SpiderCfg {
  const SpiderCfg(this.rect, this.x, this.restY, this.dropY, this.size);
  final Rect rect;
  final double x;
  final double restY;
  final double dropY;
  final double size;
}

class KitchenTimings {
  const KitchenTimings(this.m);
  final Map<String, int> m;

  int ms(String k) => m[k]!;
  Duration d(String k) => Duration(milliseconds: m[k]!);
}

const List<String> kTimingKeys = [
  'glowMs',
  'nameMs',
  'flyMs',
  'swayMs',
  'popMs',
  'popDelayMs',
  'popAfterLaughMs',
  'rattleMs',
  'jarFlyMs',
  'borschtMs',
  'baseMs',
  'jumpMs',
  'peekMinSec',
  'peekMaxSec',
  'peekSlideMs',
  'peekStayMs',
  'walkMinSec',
  'walkMaxSec',
  'spiderPeriodSec',
  'zoomMs',
  'zoomHoldMs',
  'vesselSlideMs',
  'vesselGapMs',
];

/// Texts the file must have.
const List<String> kKitchenTextKeys = [
  'base',
  'borscht',
  'step1',
  'step2',
  'step3',
  'step4',
  'step5',
  'step1_again',
  'step2_again',
  'step3_again',
  'step4_again',
  'step5_again',
  'exit_question',
  'exit_yes',
  'exit_stay',
  'back_from_yaga_base',
];

/// `assets/data/yaga_kitchen.json`: everything Baba Yaga's kitchen needs.
class YagaKitchenConfig {
  const YagaKitchenConfig({
    required this.picture,
    required this.required,
    required this.pointsRight,
    required this.pointsWrong,
    required this.pointsBase,
    required this.herbs,
    required this.shelves,
    required this.jars,
    required this.rubbish,
    required this.jarSpots,
    required this.beam,
    required this.bucket,
    required this.door,
    required this.guide,
    required this.sway,
    required this.aloe,
    required this.vessels,
    required this.borschtName,
    required this.strokes,
    required this.minSwipePx,
    required this.spider,
    required this.peeks,
    required this.walk,
    required this.popImage,
    required this.popHeight,
    required this.sounds,
    required this.timings,
    required this.texts,
    required this.hunt,
  });

  static const String assetPath = 'assets/data/yaga_kitchen.json';

  /// The last config that parsed; a failed parse never replaces it.
  static YagaKitchenConfig? lastGood;

  final Size picture;
  final List<String> required;
  final int pointsRight;
  final int pointsWrong;
  final int pointsBase;
  final List<HerbSpot> herbs;
  final List<ShelfSpot> shelves;
  final List<JarDef> jars;

  /// What the bucket holds; always wrong.
  final JarDef rubbish;
  final List<JarSpotDef> jarSpots;

  /// The ceiling beam the code-drawn bundles hang from, a line in picture
  /// pixels (left to right).
  final List<Offset> beam;

  /// Height of the beam at picture x [x] (the line is flat beyond its ends).
  double beamY(double x) {
    if (x <= beam.first.dx) return beam.first.dy;
    for (var i = 1; i < beam.length; i++) {
      if (x <= beam[i].dx) {
        final a = beam[i - 1], b = beam[i];
        return a.dy + (b.dy - a.dy) * (x - a.dx) / (b.dx - a.dx);
      }
    }
    return beam.last.dy;
  }
  final BucketCfg bucket;

  /// The hut door in picture pixels.
  final Rect door;
  final GuideCfg guide;
  final SwayCfg sway;
  final AloeCfg aloe;
  final List<VesselDef> vessels;
  final String borschtName;
  final int strokes;
  final double minSwipePx;
  final SpiderCfg spider;
  final List<PeekCfg> peeks;
  final WalkCfg walk;
  final String popImage;
  final double popHeight;
  final Map<String, String> sounds;
  final KitchenTimings timings;
  final Map<String, String> texts;

  /// The herb hunt rules, with the journal texts from [texts].
  final HuntConfig hunt;

  String text(String key) {
    final t = texts[key];
    return (t == null || t.trim().isEmpty) ? kMissingText : t;
  }

  HerbSpot? herb(String id) {
    for (final h in herbs) {
      if (h.id == id) return h;
    }
    return null;
  }

  JarDef? jar(String id) {
    for (final j in jars) {
      if (j.id == id) return j;
    }
    return id == rubbish.id ? rubbish : null;
  }

  /// The jars that are never right (they fill the spots and the cupboard).
  List<JarDef> get decoyJars => [for (final j in jars) if (!j.correct) j];

  /// The jars that are right (ginger, turmeric).
  List<JarDef> get rightJars => [for (final j in jars) if (j.correct) j];

  VesselDef? vessel(String id) {
    for (final v in vessels) {
      if (v.id == id) return v;
    }
    return null;
  }

  /// The display name of an ingredient id (for journal lines).
  String nameOf(String item) {
    if (item == aloe.item) return aloe.name;
    for (final h in herbs) {
      if (h.item == item) return h.name;
    }
    for (final j in jars) {
      if (j.item == item) return j.name;
    }
    return item;
  }

  factory YagaKitchenConfig.fromJson(Map<String, dynamic> json) {
    final pic = _list(json['picture'], 'picture', min: 2);
    final picture = Size(_num(pic[0], 'picture[0]', lo: 1),
        _num(pic[1], 'picture[1]', lo: 1));
    final points = _map(json['points'], 'points');
    final chop = _map(json['chop'], 'chop');
    final spider = _map(json['spider'], 'spider');
    final walk = _map(json['walk'], 'walk');
    final pop = _map(json['pop'], 'pop');
    final aloe = _map(json['aloe'], 'aloe');
    final center = _list(aloe['center'], 'aloe.center', min: 2);

    final herbs = <HerbSpot>[];
    final herbRows = _list(json['herbs'], 'herbs', min: 1);
    for (var i = 0; i < herbRows.length; i++) {
      final f = 'herbs[$i]';
      final h = _map(herbRows[i], f);
      final ok = _bool(h['correct'], '$f.correct');
      herbs.add(HerbSpot(
        _str(h['id'], '$f.id'),
        _str(h['item'], '$f.item'),
        _str(h['name'], '$f.name'),
        ok,
        _rect(h['rect'], '$f.rect', picture),
        _line(h['line'], '$f.line', needed: !ok),
        drawn: h['drawn'] == null ? null : _str(h['drawn'], '$f.drawn'),
      ));
    }
    final shelves = <ShelfSpot>[];
    final shelfRows = _list(json['shelves'], 'shelves', min: 1);
    for (var i = 0; i < shelfRows.length; i++) {
      final s = _map(shelfRows[i], 'shelves[$i]');
      shelves.add(ShelfSpot(_str(s['id'], 'shelves[$i].id'),
          _rect(s['rect'], 'shelves[$i].rect', picture)));
    }
    final jars = <JarDef>[];
    final jarRows = _list(json['jars'], 'jars', min: 1);
    for (var i = 0; i < jarRows.length; i++) {
      final f = 'jars[$i]';
      final j = _map(jarRows[i], f);
      final ok = _bool(j['correct'], '$f.correct');
      jars.add(JarDef(_str(j['item'], '$f.item'), _str(j['name'], '$f.name'),
          ok, _line(j['line'], '$f.line', needed: !ok)));
    }
    final rub = _map(json['rubbish'], 'rubbish');
    final rubbish = JarDef(_str(rub['item'], 'rubbish.item'),
        _str(rub['name'], 'rubbish.name'), false,
        _line(rub['line'], 'rubbish.line', needed: true));
    final spotRows = _list(json['jarSpots'], 'jarSpots', min: 1);
    final spots = <JarSpotDef>[];
    for (var i = 0; i < spotRows.length; i++) {
      final f = 'jarSpots[$i]';
      final r = _map(spotRows[i], f);
      final foot = _list(r['foot'], '$f.foot', min: 2);
      final kindName = _str(r['kind'], '$f.kind');
      final kind = SpotKind.values.where((k) => k.name == kindName);
      if (kind.isEmpty) _bad('$f.kind');
      spots.add(JarSpotDef(
          _str(r['id'], '$f.id'),
          kind.first,
          _str(r['shape'], '$f.shape'),
          Offset(_num(foot[0], '$f.foot[0]', hi: picture.width),
              _num(foot[1], '$f.foot[1]', hi: picture.height)),
          _num(r['height'], '$f.height', lo: 10, hi: 400)));
    }
    final bk = _map(json['bucket'], 'bucket');
    final bkFoot = _list(bk['foot'], 'bucket.foot', min: 2);
    final bucket = BucketCfg(
        _str(bk['id'], 'bucket.id'),
        _str(bk['image'], 'bucket.image'),
        Offset(_num(bkFoot[0], 'bucket.foot[0]', hi: picture.width),
            _num(bkFoot[1], 'bucket.foot[1]', hi: picture.height)),
        _num(bk['height'], 'bucket.height', lo: 10, hi: 400));
    final door =
        _rect(_map(json['door'], 'door')['rect'], 'door.rect', picture);
    final sw = _map(json['sway'], 'sway');
    final sway = SwayCfg(_num(sw['minSec'], 'sway.minSec', lo: 0.5, hi: 30),
        _num(sw['maxSec'], 'sway.maxSec', lo: 0.5, hi: 30),
        _num(sw['degrees'], 'sway.degrees', lo: 0, hi: 15));
    if (sway.minSec > sway.maxSec) _bad('sway.maxSec');
    final gd = _map(json['guide'], 'guide');
    final poses = _map(gd['poses'], 'guide.poses');
    GuidePoseCfg pose(String k) {
      final f = 'guide.poses.$k';
      final m = _map(poses[k], f);
      final sz = _list(m['size'], '$f.size', min: 2);
      final face = _list(m['face'], '$f.face', min: 2);
      final fs = _list(m['faceSize'], '$f.faceSize', min: 2);
      return GuidePoseCfg(
          _str(m['image'], '$f.image'),
          Size(_num(sz[0], '$f.size[0]', lo: 1), _num(sz[1], '$f.size[1]', lo: 1)),
          Offset(_num(face[0], '$f.face[0]', hi: 1), _num(face[1], '$f.face[1]', hi: 1)),
          Offset(_num(fs[0], '$f.faceSize[0]', hi: 1),
              _num(fs[1], '$f.faceSize[1]', hi: 1)));
    }
    final guide = GuideCfg(
        _int(gd['idleSec'], 'guide.idleSec', lo: 1, hi: 120),
        _num(gd['heightFraction'], 'guide.heightFraction', lo: 0.2, hi: 0.95),
        _num(gd['feetY'], 'guide.feetY', hi: picture.height),
        _num(gd['leftX'], 'guide.leftX', hi: picture.width),
        _num(gd['rightX'], 'guide.rightX', hi: picture.width),
        [for (final i in _list(gd['list'], 'guide.list', min: 1)) _str(i, 'guide.list')],
        pose('point'),
        pose('herbs'));

    final vessels = <VesselDef>[];
    final vesselRows = _list(json['vessels'], 'vessels', min: 1);
    for (var i = 0; i < vesselRows.length; i++) {
      final v = _map(vesselRows[i], 'vessels[$i]');
      vessels.add(VesselDef(
          _str(v['id'], 'vessels[$i].id'),
          _str(v['name'], 'vessels[$i].name'),
          _bool(v['correct'], 'vessels[$i].correct')));
    }
    if (vessels.where((v) => v.correct).length != 1) _bad('vessels');

    final peeks = <PeekCfg>[];
    final peekRows = _list(json['peeks'], 'peeks', min: 1);
    for (var i = 0; i < peekRows.length; i++) {
      final f = 'peeks[$i]';
      final p = _map(peekRows[i], f);
      final dir = _int(p['dir'], '$f.dir', lo: -1, hi: 1);
      if (dir == 0) _bad('$f.dir');
      peeks.add(PeekCfg(
          _str(p['id'], '$f.id'),
          _str(p['image'], '$f.image'),
          _num(p['edgeX'], '$f.edgeX', hi: picture.width),
          _num(p['feetY'], '$f.feetY', hi: picture.height),
          _num(p['height'], '$f.height', lo: 1),
          dir));
    }

    final t = _map(json['timings'], 'timings');
    final timings = <String, int>{
      for (final k in kTimingKeys) k: _int(t[k], 'timings.$k', lo: 1),
    };
    if (timings['peekMinSec']! > timings['peekMaxSec']!) {
      _bad('timings.peekMaxSec');
    }
    if (timings['walkMinSec']! > timings['walkMaxSec']!) {
      _bad('timings.walkMaxSec');
    }

    final required = [
      for (final r in _list(json['required'], 'required', min: 1))
        _str(r, 'required'),
    ];

    final textsMap = <String, String>{
      for (final e in _map(json['texts'], 'texts').entries)
        e.key: _str(e.value, 'texts.${e.key}'),
    };
    final cfg = YagaKitchenConfig(
      picture: picture,
      required: required,
      pointsRight: _int(points['right'], 'points.right'),
      pointsWrong: _int(points['wrong'], 'points.wrong'),
      pointsBase: _int(points['base'], 'points.base'),
      herbs: herbs,
      shelves: shelves,
      jars: jars,
      rubbish: rubbish,
      jarSpots: spots,
      beam: [
        for (final p in _list(json['beam'], 'beam', min: 2))
          Offset(_num(_list(p, 'beam', min: 2)[0], 'beam.x', hi: picture.width),
              _num(_list(p, 'beam', min: 2)[1], 'beam.y', hi: picture.height)),
      ],
      bucket: bucket,
      door: door,
      guide: guide,
      sway: sway,
      aloe: AloeCfg(
        _str(aloe['item'], 'aloe.item'),
        _str(aloe['name'], 'aloe.name'),
        Offset(_num(center[0], 'aloe.center[0]', hi: picture.width),
            _num(center[1], 'aloe.center[1]', hi: picture.height)),
        _num(aloe['width'], 'aloe.width', lo: 1),
        _num(aloe['hitPad'], 'aloe.hitPad'),
        _rect(aloe['table'], 'aloe.table', picture),
      ),
      vessels: vessels,
      borschtName: _str(json['borschtName'], 'borschtName'),
      strokes: _int(chop['strokes'], 'chop.strokes', lo: 1, hi: 12),
      minSwipePx: _num(chop['minSwipePx'], 'chop.minSwipePx'),
      spider: SpiderCfg(
        _rect(spider['rect'], 'spider.rect', picture),
        _num(spider['x'], 'spider.x', hi: picture.width),
        _num(spider['restY'], 'spider.restY', hi: picture.height),
        _num(spider['dropY'], 'spider.dropY', hi: picture.height),
        _num(spider['size'], 'spider.size', lo: 1),
      ),
      peeks: peeks,
      walk: WalkCfg(
        _str(walk['image'], 'walk.image'),
        _num(walk['feetY'], 'walk.feetY', hi: picture.height),
        _num(walk['height'], 'walk.height', lo: 1),
        _num(walk['fromX'], 'walk.fromX', lo: -1e5),
        _num(walk['toX'], 'walk.toX', lo: -1e5),
        _num(walk['seconds'], 'walk.seconds', lo: 1),
      ),
      popImage: _str(pop['image'], 'pop.image'),
      popHeight: _num(pop['heightFraction'], 'pop.heightFraction', lo: 0.05, hi: 1),
      sounds: {
        for (final e in _map(json['sounds'], 'sounds').entries)
          e.key: _str(e.value, 'sounds.${e.key}'),
      },
      timings: KitchenTimings(timings),
      texts: textsMap,
      hunt: huntFromJson(_map(json['hunt'], 'hunt'), picture, textsMap),
    );
    for (final k in kKitchenTextKeys) {
      if (!cfg.texts.containsKey(k)) _bad('texts.$k');
    }
    // The six little icons are the six required ingredients.
    if (guide.list.toSet().length != required.length ||
        !guide.list.every(required.contains)) {
      _bad('guide.list');
    }
    // Enough decoys for every spot and the cupboard (eight jars).
    if (cfg.decoyJars.length < spots.length + 8) _bad('jars');
    // A jar, the bucket or the door never sits on a herb bundle.
    for (final sp in spots) {
      for (final h in herbs) {
        if (sp.hitRect.overlaps(h.rect)) _bad('jarSpots.${sp.id}');
      }
    }
    for (final h in herbs) {
      if (bucket.hitRect.overlaps(h.rect)) _bad('bucket');
    }
    for (final h in herbs) {
      if (door.overlaps(h.rect)) _bad('door.rect');
    }
    // Every required ingredient has exactly one right source.
    for (final r in required) {
      final n = (r == cfg.aloe.item ? 1 : 0) +
          herbs.where((h) => h.correct && h.item == r).length +
          jars.where((j) => j.correct && j.item == r).length;
      if (n != 1) _bad('required.$r');
    }
    return cfg;
  }

  /// Reads the asset once; keeps it in [lastGood]. [source] is for tests.
  static Future<YagaKitchenConfig> load({String? source}) async {
    final cached = lastGood;
    if (cached != null && source == null) return cached;
    final text = source ?? await rootBundle.loadString(assetPath);
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw const KitchenConfigError('root');
    }
    if (decoded is! Map) throw const KitchenConfigError('root');
    final parsed =
        YagaKitchenConfig.fromJson(Map<String, dynamic>.from(decoded));
    lastGood = parsed;
    return parsed;
  }
}
