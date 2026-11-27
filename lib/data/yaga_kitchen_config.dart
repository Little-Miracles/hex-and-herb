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
    pointsYarn: json['pointsYarn'] is int ? json['pointsYarn'] as int : 0,
    pointsGift: json['pointsGift'] is int ? json['pointsGift'] as int : 1,
    texts: texts,
    swayHerbIds: {
      for (final e in sway.entries)
        e.key: _str(e.value, 'hunt.swayHerbIds.${e.key}'),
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
    flyToSlotMs:
        _int(json['flyToSlotMs'], 'hunt.flyToSlotMs', lo: 400, hi: 800),
    // Pouring and the pouch's flight together stay within 2 seconds.
    pourMs: _int(json['pourMs'], 'hunt.pourMs', lo: 1, hi: 1000),
    pouchFlyMs: _int(json['pouchFlyMs'], 'hunt.pouchFlyMs', lo: 1, hi: 1000),
  );
}

/// `tableBook.rect` is [x, y, width, height] in picture pixels.
Rect _tableBook(dynamic v, Size picture) {
  final l = _list(_map(v, 'tableBook')['rect'], 'tableBook.rect');
  if (l.length != 4) _bad('tableBook.rect');
  final r = Rect.fromLTWH(
    _num(l[0], 'tableBook.rect[0]', hi: picture.width),
    _num(l[1], 'tableBook.rect[1]', hi: picture.height),
    _num(l[2], 'tableBook.rect[2]', lo: 1, hi: picture.width),
    _num(l[3], 'tableBook.rect[3]', lo: 1, hi: picture.height),
  );
  if (r.right > picture.width || r.bottom > picture.height) {
    _bad('tableBook.rect');
  }
  return r;
}

EntranceCfg _entrance(dynamic v) {
  final m = _map(v, 'entrance');
  return EntranceCfg(
    startMs: _int(m['startMs'], 'entrance.startMs'),
    flashMs: _int(m['flashMs'], 'entrance.flashMs', lo: 1),
    walkMs: _int(m['walkMs'], 'entrance.walkMs', lo: 1),
    handsSlideMs: _int(m['handsSlideMs'], 'entrance.handsSlideMs', lo: 1),
    handsHeight: _num(m['handsHeight'], 'entrance.handsHeight', lo: 0.1, hi: 1),
    bookMarginPx: _num(m['bookMarginPx'], 'entrance.bookMarginPx', hi: 100),
    minScale: _num(m['minScale'], 'entrance.minScale', lo: 0.2, hi: 1),
    viewSteps: _int(m['viewSteps'], 'entrance.viewSteps', lo: 1, hi: 400),
  );
}

TaskNoteCfg _task(dynamic v) {
  final m = _map(v, 'task');
  return TaskNoteCfg(
    width: _num(m['width'], 'task.width', lo: 100, hi: 600),
    foldedSize: _num(m['foldedSize'], 'task.foldedSize', lo: 44, hi: 120),
    margin: _num(m['margin'], 'task.margin', hi: 100),
    gap: _num(m['gap'], 'task.gap', hi: 200),
    phoneBottomGap: _num(m['phoneBottomGap'], 'task.phoneBottomGap', hi: 200),
    slotSize: _num(m['slotSize'], 'task.slotSize', lo: 20, hi: 100),
    hintMs: _int(m['hintMs'], 'task.hintMs', lo: 1),
    startBottom: m['startBottom'] == true,
  );
}

/// A hanging herb bundle in the picture (`drawn` names a code-drawn bundle).
class HerbSpot {
  const HerbSpot(this.id, this.rect, {this.drawn});
  final String id;

  /// Picture pixels.
  final Rect rect;

  /// Name of the code-drawn bundle (`dill`, `hops`) when the picture has no
  /// bundle there; null for the picture's own bundles.
  final String? drawn;
}

/// One picture of Baba Yaga the guide.
class GuidePoseCfg {
  const GuidePoseCfg(this.image, this.size, this.face, this.faceSize,
      {this.frames = const [],
      this.fps = 15,
      this.tip,
      this.mirrorSide,
      this.anchorX = 0.5});
  final String image;

  /// Frames of a short move played once, the last one stays (19 Nov: she
  /// raises her arm to the door). Empty for a still picture.
  final List<String> frames;
  final double fps;

  /// Her fingertip in the LAST frame (fractions of the sprite), when she
  /// points to the left. Null when the pose does not point.
  final Offset? tip;

  /// The edge at which the picture is mirrored, so she turns into the room
  /// ('left' for pointing to the left, 'right' for sitting down to the
  /// right). Null: never mirrored.
  final String? mirrorSide;

  /// Where her body stands in the FIRST frame (fraction of the sprite
  /// width): this x is put at her place, so a move does not jump.
  final double anchorX;

  bool mirroredAt(String side) => mirrorSide != null && side == mirrorSide;

  /// [anchorX] as it stands on screen at [side].
  double anchorAt(String side) => mirroredAt(side) ? 1 - anchorX : anchorX;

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
      this.rightX, this.point, this.herbs,
      {this.angry, this.pointLeft, this.sit});
  final int idleSec;

  /// Her height as a fraction of the PICTURE height (not the screen).
  final double heightFraction;

  /// Where her feet stand on the floor, and the picture x of her centre at
  /// the left and at the right edge; all in picture pixels.
  final double feetY;
  final double leftX;
  final double rightX;

  final GuidePoseCfg point;
  final GuidePoseCfg herbs;

  /// Cross, with the spoon (a wrong bundle, too fast at the mortar, back in
  /// a finished hut; 19 Nov). Null when the data has none: [point] is used.
  final GuidePoseCfg? angry;

  /// She raises her arm and points to the door (the hut is done; 19 Nov).
  final GuidePoseCfg? pointLeft;

  /// She sits down on an upturned mortar while the apprentice looks for the
  /// herbs (19 Nov).
  final GuidePoseCfg? sit;

  /// The same guide at [k] times her size (the entrance on a narrow screen).
  GuideCfg scaled(double k) =>
      GuideCfg(idleSec, heightFraction * k, feetY, leftX, rightX, point, herbs,
          angry: angry, pointLeft: pointLeft, sit: sit);
}

class SwayCfg {
  const SwayCfg(this.minSec, this.maxSec, this.degrees);
  final double minSec;
  final double maxSec;
  final double degrees;
}

class PeekCfg {
  const PeekCfg(
      this.id, this.image, this.edgeX, this.feetY, this.height, this.dir);
  final String id;
  final String image;
  final double edgeX;
  final double feetY;
  final double height;

  /// -1: the skeleton comes out to the left of the edge, 1: to the right.
  final int dir;
}

class WalkCfg {
  const WalkCfg(
      this.image, this.feetY, this.height, this.fromX, this.toX, this.seconds);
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

/// The first visit: the empty hut, the creak, Baba Yaga's walk and the
/// apprentice's hands (times in ms; [handsHeight] is a fraction of the
/// screen height).
class EntranceCfg {
  const EntranceCfg({
    this.startMs = 1000,
    this.flashMs = 600,
    this.walkMs = 1600,
    this.handsSlideMs = 500,
    this.handsHeight = 0.5,
    this.bookMarginPx = 4,
    this.minScale = 0.5,
    this.viewSteps = 50,
  });
  final int startMs, flashMs, walkMs, handsSlideMs;
  final double handsHeight;

  /// Free space kept between Baba Yaga and the book on the table.
  final double bookMarginPx;

  /// She may shrink to this fraction of her size to fit beside the book.
  final double minScale;

  /// Views tried (0..1 across the picture) when looking for her place.
  final int viewSteps;
}

/// The task note (logical pixels, ms).
class TaskNoteCfg {
  const TaskNoteCfg({
    this.width = 280,
    this.foldedSize = 48,
    this.margin = 8,
    this.gap = 12,
    this.phoneBottomGap = 16,
    this.slotSize = 40,
    this.hintMs = 4500,
    this.startBottom = false,
  });
  final double width, foldedSize, margin, gap, phoneBottomGap, slotSize;
  final int hintMs;

  /// The note first opens near the bottom on every screen, not only on a
  /// phone (18 Nov: at the top it covered the cat and Baba Yaga's head).
  final bool startBottom;
}

class KitchenTimings {
  const KitchenTimings(this.m);
  final Map<String, int> m;

  int ms(String k) => m[k]!;
  Duration d(String k) => Duration(milliseconds: m[k]!);
}

const List<String> kTimingKeys = [
  'peekMinSec',
  'peekMaxSec',
  'peekSlideMs',
  'peekStayMs',
  'walkMinSec',
  'walkMaxSec',
  'spiderPeriodSec',
];

/// Texts the file must have.
const List<String> kKitchenTextKeys = [
  'exit_question',
  'exit_yes',
  'exit_stay',
  'back_from_yaga_base',
];

/// `assets/data/yaga_kitchen.json`: everything Baba Yaga's kitchen needs.
class YagaKitchenConfig {
  const YagaKitchenConfig({
    required this.picture,
    required this.herbs,
    required this.door,
    required this.guide,
    required this.sway,
    required this.spider,
    required this.peeks,
    required this.walk,
    required this.sounds,
    required this.timings,
    required this.texts,
    required this.hunt,
    this.tableBook = const Rect.fromLTWH(610, 354, 132, 70),
    this.entrance = const EntranceCfg(),
    this.task = const TaskNoteCfg(),
    this.herbariumPictures = const {},
    this.aloe,
    this.gifts = const {},
    this.idleMs = 20000,
    this.revisit = const {},
  });

  static const String assetPath = 'assets/data/yaga_kitchen.json';

  /// The last config that parsed; a failed parse never replaces it.
  static YagaKitchenConfig? lastGood;

  final Size picture;
  final List<HerbSpot> herbs;

  /// The hut door in picture pixels.
  final Rect door;
  final GuideCfg guide;
  final SwayCfg sway;
  final SpiderCfg spider;
  final List<PeekCfg> peeks;
  final WalkCfg walk;
  final Map<String, String> sounds;
  final KitchenTimings timings;
  final Map<String, String> texts;

  /// The herb hunt rules, with the journal texts from [texts].
  final HuntConfig hunt;

  /// The open book on the table (picture pixels).
  final Rect tableBook;
  final EntranceCfg entrance;
  final TaskNoteCfg task;

  /// Herbarium: a real picture of each herb (18 Nov), herb id to asset path.
  /// A missing one keeps the bundle cut from the hut picture.
  final Map<String, String> herbariumPictures;

  /// The aloe pot on the table, [x, y, width, height] in picture pixels.
  final Rect? aloe;

  /// Ginger and turmeric on the table: id to [x, y, width, height] in
  /// picture pixels (the aloe is [aloe]).
  final Map<String, Rect> gifts;

  /// Baba Yaga repeats a hint after this long without input (18 Nov: 6 s
  /// made her talk all the time).
  final int idleMs;

  /// Baba Yaga's lines for a later visit (`revisit_progress`, `revisit_done`).
  /// A missing list is empty: she says nothing.
  final Map<String, List<String>> revisit;

  String text(String key) {
    final t = texts[key];
    return (t == null || t.trim().isEmpty) ? kMissingText : t;
  }

  /// A wrong bundle's line: its own, or the common `decoy_other`.
  String decoyText(String id) =>
      texts.containsKey('decoy_$id') ? text('decoy_$id') : text('decoy_other');

  HerbSpot? herb(String id) {
    for (final h in herbs) {
      if (h.id == id) return h;
    }
    return null;
  }

  factory YagaKitchenConfig.fromJson(Map<String, dynamic> json) {
    final pic = _list(json['picture'], 'picture', min: 2);
    final picture = Size(
        _num(pic[0], 'picture[0]', lo: 1), _num(pic[1], 'picture[1]', lo: 1));
    final spider = _map(json['spider'], 'spider');
    final walk = _map(json['walk'], 'walk');

    final herbs = <HerbSpot>[];
    final herbRows = _list(json['herbs'], 'herbs', min: 1);
    for (var i = 0; i < herbRows.length; i++) {
      final f = 'herbs[$i]';
      final h = _map(herbRows[i], f);
      herbs.add(HerbSpot(
        _str(h['id'], '$f.id'),
        _rect(h['rect'], '$f.rect', picture),
        drawn: h['drawn'] == null ? null : _str(h['drawn'], '$f.drawn'),
      ));
    }
    final door =
        _rect(_map(json['door'], 'door')['rect'], 'door.rect', picture);
    final sw = _map(json['sway'], 'sway');
    final sway = SwayCfg(
        _num(sw['minSec'], 'sway.minSec', lo: 0.5, hi: 30),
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
      final frames = <String>[];
      var fps = 15.0;
      if (m['frames'] is Map) {
        final fr = _map(m['frames'], '$f.frames');
        final dir = _str(fr['dir'], '$f.frames.dir');
        final prefix = _str(fr['prefix'], '$f.frames.prefix');
        final count = _int(fr['count'], '$f.frames.count', lo: 1, hi: 200);
        fps = _num(fr['fps'], '$f.frames.fps', lo: 1, hi: 60);
        for (var i = 1; i <= count; i++) {
          frames.add('$dir/${prefix}_${i.toString().padLeft(2, '0')}.webp');
        }
      }
      Offset? tip;
      if (m['tip'] != null) {
        final t = _list(m['tip'], '$f.tip', min: 2);
        tip = Offset(_num(t[0], '$f.tip[0]', hi: 1), _num(t[1], '$f.tip[1]', hi: 1));
      }
      return GuidePoseCfg(
          _str(m['image'], '$f.image'),
          Size(_num(sz[0], '$f.size[0]', lo: 1),
              _num(sz[1], '$f.size[1]', lo: 1)),
          Offset(_num(face[0], '$f.face[0]', hi: 1),
              _num(face[1], '$f.face[1]', hi: 1)),
          Offset(_num(fs[0], '$f.faceSize[0]', hi: 1),
              _num(fs[1], '$f.faceSize[1]', hi: 1)),
          frames: frames,
          fps: fps,
          tip: tip,
          mirrorSide: m['mirrorSide'] is String
              ? m['mirrorSide'] as String
              : (tip != null ? 'left' : null),
          anchorX: m['anchorX'] == null
              ? 0.5
              : _num(m['anchorX'], '$f.anchorX', hi: 1));
    }

    final guide = GuideCfg(
        _int(gd['idleSec'], 'guide.idleSec', lo: 1, hi: 120),
        _num(gd['heightFraction'], 'guide.heightFraction', lo: 0.2, hi: 0.95),
        _num(gd['feetY'], 'guide.feetY', hi: picture.height),
        _num(gd['leftX'], 'guide.leftX', hi: picture.width),
        _num(gd['rightX'], 'guide.rightX', hi: picture.width),
        pose('point'),
        pose('herbs'),
        angry: poses.containsKey('angry') ? pose('angry') : null,
        pointLeft: poses.containsKey('point_left') ? pose('point_left') : null,
        sit: poses.containsKey('sit') ? pose('sit') : null);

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

    final textsMap = <String, String>{
      for (final e in _map(json['texts'], 'texts').entries)
        e.key: _str(e.value, 'texts.${e.key}'),
    };
    final cfg = YagaKitchenConfig(
      picture: picture,
      herbs: herbs,
      door: door,
      guide: guide,
      sway: sway,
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
      sounds: {
        for (final e in _map(json['sounds'], 'sounds').entries)
          e.key: _str(e.value, 'sounds.${e.key}'),
      },
      timings: KitchenTimings(timings),
      texts: textsMap,
      hunt: huntFromJson(_map(json['hunt'], 'hunt'), picture, textsMap),
      tableBook: _tableBook(json['tableBook'], picture),
      entrance: _entrance(json['entrance']),
      task: _task(json['task']),
      aloe: json['aloe'] is Map && (json['aloe'] as Map)['rect'] is List
          ? (() {
              final r = ((json['aloe'] as Map)['rect'] as List)
                  .map((e) => (e as num).toDouble())
                  .toList();
              return Rect.fromLTWH(r[0], r[1], r[2], r[3]);
            })()
          : null,
      gifts: {
        for (final e in ((json['gifts'] as Map?) ?? const {}).entries)
          if (e.value is List && (e.value as List).length == 4)
            e.key as String: Rect.fromLTWH(
                ((e.value as List)[0] as num).toDouble(),
                ((e.value as List)[1] as num).toDouble(),
                ((e.value as List)[2] as num).toDouble(),
                ((e.value as List)[3] as num).toDouble()),
      },
      idleMs: json['idleMs'] is int ? json['idleMs'] as int : 20000,
      revisit: {
        for (final k in const ['revisit_progress', 'revisit_done'])
          k: [
            for (final v in (json[k] is List ? json[k] as List : const []))
              if (v is String && v.trim().isNotEmpty) v
          ],
      },
      herbariumPictures: {
        for (final e
            in ((json['herbariumPictures'] as Map?) ?? const {}).entries)
          if (e.key is String && e.value is String && e.key != 'note')
            e.key as String: e.value as String,
      },
    );
    for (final k in kKitchenTextKeys) {
      if (!cfg.texts.containsKey(k)) _bad('texts.$k');
    }
    // The door never sits on a herb bundle.
    for (final h in herbs) {
      if (door.overlaps(h.rect)) _bad('door.rect');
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
