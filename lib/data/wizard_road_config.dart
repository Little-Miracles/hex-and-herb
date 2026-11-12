import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../game/round_logic.dart' show Gate, GateDestination, isValidGateMap;
import 'balcony_bats_cfg.dart';
import 'yaga_road_config.dart' show Pt, kRoadLayouts;

export 'balcony_bats_cfg.dart' show BalconyBatsCfg;
export 'yaga_road_config.dart' show Pt;

/// Shown in place of a text that is missing in the file. Never invent text.
const String kWizardTextMissing = 'TODO: text from author';

/// Every player-facing text key of the Wizard's road.
const List<String> kWizardTextKeys = [
  'wizard_greeting',
  'spell_right',
  'spell_wrong_1',
  'spell_wrong_2',
  'spell_wrong_3',
  'gate_moon',
  'gate_star',
  'gate_comet',
  'star_hint',
  'gates_clue',
  'hold_hint',
  'drag_hint',
  'exit_question',
  'exit_yes',
  'exit_stay',
  'lab_wizard',
  'lab_apprentice',
  'kick_baba',
  'bonk',
];

/// Sounds the scene needs a duration for (seconds).
const List<String> kWizardSoundNames = [
  'veil_shimmer',
  'academy_chimes',
  'voice_wizard',
  'creak',
  'laugh_witch_cackle',
  'spell_wrong',
  'wind_howl',
  'footsteps',
  'apprentice_oh',
  'hut_stomp',
  'bam',
];

/// Why a field of `wizard_road.json` was rejected.
enum ConfigIssueKind { missing, invalid, notJson }

/// One problem found while reading the file.
class ConfigIssue {
  const ConfigIssue(this.field, this.kind);

  /// Dotted path, e.g. `starSpace.layouts.landscape.xs`.
  final String field;
  final ConfigIssueKind kind;

  @override
  bool operator ==(Object other) =>
      other is ConfigIssue && other.field == field && other.kind == kind;

  @override
  int get hashCode => Object.hash(field, kind);

  @override
  String toString() => '$field: ${kind.name}';
}

/// Result of a parse: a config or a list of issues, never both.
class WizardRoadParseResult {
  const WizardRoadParseResult(this.config, this.issues);

  final WizardRoadConfig? config;
  final List<ConfigIssue> issues;

  bool get ok => config != null;
}

// ---------------------------------------------------------------------------
// Field rules (one table, also used by the test generator)
// ---------------------------------------------------------------------------

/// What one field of the file may hold.
abstract class WizardRule {
  const WizardRule({this.optional = false});

  /// An optional field may be missing without an issue.
  final bool optional;

  bool accepts(Object value);
}

bool _isFrac(Object? v) => v is num && v.isFinite && v >= 0 && v <= 1;

class NumRule extends WizardRule {
  const NumRule(this.lo, this.hi, {this.openLo = false});
  final double lo;
  final double hi;
  final bool openLo;

  @override
  bool accepts(Object value) =>
      value is num &&
      value.isFinite &&
      value >= lo &&
      value <= hi &&
      !(openLo && value <= lo);
}

class IntRule extends WizardRule {
  const IntRule(this.lo, this.hi, {this.divides100 = false});
  final int lo;
  final int hi;

  /// The value must divide 100 (percent steps).
  final bool divides100;

  @override
  bool accepts(Object value) {
    if (value is! num || !value.isFinite || value != value.truncate()) {
      return false;
    }
    final i = value.toInt();
    return i >= lo && i <= hi && (!divides100 || (i > 0 && 100 % i == 0));
  }
}

class StrRule extends WizardRule {
  const StrRule({this.allowEmpty = false, super.optional});
  final bool allowEmpty;

  @override
  bool accepts(Object value) =>
      value is String && (allowEmpty || value.trim().isNotEmpty);
}

class ColorRule extends WizardRule {
  const ColorRule();

  @override
  bool accepts(Object value) =>
      value is String && RegExp(r'^0x[0-9A-Fa-f]{8}$').hasMatch(value);
}

class BoolRule extends WizardRule {
  const BoolRule();

  @override
  bool accepts(Object value) => value is bool;
}

class EnumRule extends WizardRule {
  const EnumRule(this.values);
  final List<String> values;

  @override
  bool accepts(Object value) => value is String && values.contains(value);
}

class PtRule extends WizardRule {
  const PtRule();

  @override
  bool accepts(Object value) =>
      value is List && value.length == 2 && value.every(_isFrac);
}

class PtListRule extends WizardRule {
  const PtListRule(this.minLen, {this.maxLen});
  final int minLen;

  /// Null: no upper limit.
  final int? maxLen;

  @override
  bool accepts(Object value) =>
      value is List &&
      value.length >= minLen &&
      (maxLen == null || value.length <= maxLen!) &&
      value.every((e) => e != null && const PtRule().accepts(e));
}

class PtListListRule extends WizardRule {
  const PtListListRule(this.minLen, this.innerMin);
  final int minLen;
  final int innerMin;

  @override
  bool accepts(Object value) =>
      value is List &&
      value.length >= minLen &&
      value.every((e) => e != null && PtListRule(innerMin).accepts(e));
}

class FracListRule extends WizardRule {
  const FracListRule(this.length);
  final int length;

  @override
  bool accepts(Object value) =>
      value is List && value.length == length && value.every(_isFrac);
}

/// Two positive whole numbers (picture width and height).
class IntPairRule extends WizardRule {
  const IntPairRule();

  @override
  bool accepts(Object value) =>
      value is List &&
      value.length == 2 &&
      value.every((e) => e != null && const IntRule(1, 20000).accepts(e));
}

const List<String> kBubbleSides = ['left', 'right', 'above'];

/// Names of the places a gate may lead to (`GateDestination.name`).
const List<String> kGateDestinations = ['yaga', 'crossroads', 'wizard'];

/// Field path -> rule. `[]` after a name means "every item of this list".
final Map<String, WizardRule> kWizardRules = _buildRules();

Map<String, WizardRule> _buildRules() {
  final r = <String, WizardRule>{};
  const frac = NumRule(0, 1);
  const size = NumRule(0, 1, openLo: true);
  const side = EnumRule(kBubbleSides);

  r['scene'] = const StrRule();
  r['note'] = const StrRule(allowEmpty: true, optional: true);

  // tower
  r['tower.backdrop'] = const StrRule();
  r['tower.backdropEmpty'] = const StrRule(optional: true);
  r['tower.fadeInMs'] = const IntRule(100, 5000);
  r['tower.balcony'] = const PtRule();
  r['tower.bubbleSide'] = side;
  r['tower.cardsDelayMs'] = const IntRule(0, 500);
  r['tower.wobbleMs'] = const IntRule(600, 600);
  r['tower.wobblePx'] = const NumRule(1, 40);
  r['tower.window.anchor'] = const PtRule();
  r['tower.window.size'] = size;
  r['tower.window.flashMs'] = const IntRule(400, 700);
  // The veil that hides the castle until the right gate (an ellipse).
  r['tower.veil.anchor'] = const PtRule();
  r['tower.veil.width'] = size;
  r['tower.veil.height'] = size;
  r['tower.veil.swirlSec'] = const NumRule(1, 60);
  r['tower.veil.sparkles'] = const IntRule(0, 80);
  // The Wizard's face on the balcony, fractions of the picture side. The
  // bubble tail stops at its edge.
  r['tower.face'] = const PtRule();
  // The castle door that blinks after the right words.
  r['tower.door.x'] = frac;
  r['tower.door.y'] = frac;
  r['tower.door.size'] = size;
  r['tower.door.pulseSec'] = const NumRule(0.4, 10);
  r['tower.footprints.intervalMs'] = const IntRule(50, 2000);
  r['tower.footprints.heightFraction'] = size;
  for (final l in kRoadLayouts) {
    r['tower.footprints.points.$l'] = const PtListRule(2);
  }
  // The veil pulls the player into the star space; the veil blows away.
  r['tower.pullMs'] = const IntRule(100, 3000);
  r['tower.revealMs'] = const IntRule(100, 3000);
  // Bats circling near the top of the tower.
  r['tower.bats.image'] = const StrRule();
  r['tower.bats.count'] = const IntRule(1, 4);
  r['tower.bats.height'] = const NumRule(0.005, 0.2);
  r['tower.bats.flapHz'] = const NumRule(1, 12);
  r['tower.bats.flapMin'] = const NumRule(0.5, 1);
  r['tower.bats.centerDx'] = const NumRule(-0.3, 0.3);
  r['tower.bats.centerDy'] = const NumRule(-0.3, 0.3);
  r['tower.bats.radiusX'] = const NumRule(0.01, 0.3);
  r['tower.bats.radiusY'] = const NumRule(0.005, 0.2);
  r['tower.bats.radiusStep'] = const NumRule(0, 0.1);

  // starSpace
  r['starSpace.sky.top'] = const ColorRule();
  r['starSpace.sky.bottom'] = const ColorRule();
  r['starSpace.sky.stars'] = const IntRule(5, 200);
  r['starSpace.sky.twinkleMinSec'] = const NumRule(0.2, 10);
  r['starSpace.sky.twinkleMaxSec'] = const NumRule(0.2, 10);
  r['starSpace.sky.driftSecPerLoop'] = const NumRule(10, 600);
  r['starSpace.sky.seed'] = const IntRule(0, 1 << 30);
  r['starSpace.sky.constellations'] = const PtListListRule(1, 2);
  r['starSpace.chimesPlayMs'] = const IntRule(500, 34000);
  r['starSpace.appear.gapMs'] = const IntRule(100, 300);
  r['starSpace.appear.fadeMs'] = const IntRule(100, 400);
  r['starSpace.flickerOutMs'] = const IntRule(100, 3000);
  r['starSpace.reshuffleGapMs'] = const IntRule(0, 2000);
  r['starSpace.hintTop'] = const NumRule(0.5, 0.95);
  // After this many wrong gates on the trip the Star gate is marked.
  r['starSpace.hintAfterMisses'] = const IntRule(1, 10);
  r['starSpace.candleSeconds'] = const IntRule(1, 60);
  r['starSpace.candle.heightPx'] = const IntRule(20, 120);
  r['starSpace.candle.gapPx'] = const IntRule(0, 40);
  r['starSpace.gates[].word'] = const StrRule();
  r['starSpace.gates[].color'] = const ColorRule();
  for (final l in kRoadLayouts) {
    r['starSpace.layouts.$l.xs'] = const FracListRule(3);
    r['starSpace.layouts.$l.y'] = frac;
    r['starSpace.layouts.$l.heightFraction'] = const NumRule(0.05, 0.6);
    r['starSpace.layouts.$l.aspect'] = const NumRule(0.3, 1.5);
    r['starSpace.layouts.$l.margin'] = const NumRule(0, 0.2);
  }

  // Where each gate leads (a permutation of the three places).
  const dest = EnumRule(kGateDestinations);
  r['gates.moon'] = dest;
  r['gates.comet'] = dest;
  r['gates.star'] = dest;

  // hold, open, wrong
  r['hold.holdTimeSec'] = const NumRule(0.5, 5);
  r['hold.percentStep'] = const IntRule(1, 50, divides100: true);
  r['hold.brightnessBase'] = frac;
  r['hold.brightnessPeak'] = frac;
  r['hold.glowMinRadius'] = frac;
  r['hold.glowMaxRadius'] = frac;
  r['hold.glowFadeOutMs'] = const IntRule(0, 500);
  r['hold.hintBubbleColor'] = const ColorRule();
  r['hold.hintBubbleSide'] = side;
  // The light inside the chosen gate swells in its own colour (glowMs), then
  // the laboratory fades in through it (fadeMs). Never white, never grey.
  r['open.glowMs'] = const IntRule(300, 800);
  r['open.fadeMs'] = const IntRule(400, 1000);
  r['open.glowPeak'] = const NumRule(0.2, 0.7);
  r['open.glowSoftEdge'] = const NumRule(0.1, 0.6);
  r['open.glowSparkles'] = const IntRule(0, 30);
  r['open.openWideMs'] = const IntRule(50, 1000);
  r['open.preloadMaxMs'] = const IntRule(500, 10000);
  r['wrong.crackMs'] = const IntRule(600, 600);
  r['wrong.darkMs'] = const IntRule(100, 2000);
  r['wrong.blackFlashMs'] = const IntRule(300, 300);
  r['wrong.outcomeFadeMs'] = const IntRule(100, 1000);

  // lab
  r['lab.backdrop'] = const StrRule();
  r['lab.imageSize'] = const IntPairRule();
  r['lab.openFadeMs'] = const IntRule(0, 3000);
  r['lab.hintMs'] = const IntRule(500, 10000);
  r['lab.pan.startX'] = frac;
  r['lab.pan.windowX'] = frac;
  r['lab.pan.cauldronX'] = frac;
  r['lab.pan.speedPerSec'] = const NumRule(0, 2, openLo: true);
  r['lab.pan.pauseMs'] = const IntRule(0, 10000);
  r['lab.pan.startAfterGreeting'] = const BoolRule();
  r['lab.intro.mistInMs'] = const IntRule(1, 500);
  r['lab.intro.wizardFadeMs'] = const IntRule(800, 1200);
  r['lab.intro.mistThinMs'] = const IntRule(1000, 2000);
  r['lab.mist.anchor'] = const PtRule();
  r['lab.mist.size'] = size;
  r['lab.wizard.image'] = const StrRule();
  r['lab.wizard.anchor'] = const PtRule();
  r['lab.wizard.heightFraction'] = size;
  // Width / height of the Wizard picture (keeps the pumpkins out of his area).
  r['lab.wizard.aspect'] = const NumRule(0.1, 1.5);
  for (final l in kRoadLayouts) {
    r['lab.wizard.bubbleSide.$l'] = side;
  }
  r['lab.life.candles'] = const PtListRule(1);
  r['lab.life.flameCycleMinSec'] = const NumRule(0.5, 2);
  r['lab.life.flameCycleMaxSec'] = const NumRule(0.5, 2);
  r['lab.life.cauldron'] = const PtRule();
  r['lab.life.blueFlames'] = const IntRule(1, 10);
  r['lab.life.steamPuffs'] = const IntRule(1, 20);
  r['lab.life.steamRiseMinSec'] = const NumRule(3, 6);
  r['lab.life.steamRiseMaxSec'] = const NumRule(3, 6);
  r['lab.life.beam.anchor'] = const PtRule();
  r['lab.life.beam.sparkles'] = const IntRule(5, 12);
  r['lab.life.pumpkins'] = const PtListRule(1);
  r['lab.life.pumpkinCycleMinSec'] = const NumRule(2, 4);
  r['lab.life.pumpkinCycleMaxSec'] = const NumRule(2, 4);
  r['lab.life.ghosts.count'] = const IntRule(2, 3);
  r['lab.life.ghosts.height'] = size;
  r['lab.life.ghosts.pauseMinSec'] = const NumRule(2, 10);
  r['lab.life.ghosts.pauseMaxSec'] = const NumRule(2, 10);
  r['lab.life.ghosts.crossMinSec'] = const NumRule(8, 20);
  r['lab.life.ghosts.crossMaxSec'] = const NumRule(8, 20);
  r['lab.life.bat.hangImage'] = const StrRule();
  r['lab.life.bat.flyImage'] = const StrRule();
  r['lab.life.bat.flySideImage'] = const StrRule();
  // Heights are fractions of the picture height: hanging, and flying.
  r['lab.life.bat.height'] = size;
  r['lab.life.bat.flyHeight'] = size;
  // Wing flap: times per second, and the smallest wing height (1 = open).
  r['lab.life.bat.flapHz'] = const NumRule(1, 12);
  r['lab.life.bat.flapMin'] = const NumRule(0.5, 1);
  // Part of the flight spent hanging at both ends (drop and landing).
  r['lab.life.bat.dropAt'] = const NumRule(0, 0.3);
  r['lab.life.bat.landAt'] = const NumRule(0.7, 1);
  // Below this share of the top sideways speed the bat faces the viewer.
  r['lab.life.bat.frontBelow'] = frac;
  // Where the two bats hang (top of the bat, feet on the beam).
  r['lab.life.bat.anchors'] = const PtListRule(2, maxLen: 2);
  r['lab.life.bat.swayDeg'] = const NumRule(0, 15);
  r['lab.life.bat.swaySec'] = const NumRule(1, 10);
  r['lab.life.bat.everyMinSec'] = const NumRule(8, 15);
  r['lab.life.bat.everyMaxSec'] = const NumRule(8, 15);
  r['lab.life.bat.crossMinSec'] = const NumRule(3, 6);
  r['lab.life.bat.crossMaxSec'] = const NumRule(3, 6);
  r['lab.life.bat.loop.dx'] = const NumRule(0, 0.2);
  r['lab.life.bat.loop.dy'] = const NumRule(0, 0.1);
  r['lab.life.bat.loop.rx'] = const NumRule(0, 0.1);
  r['lab.life.bat.loop.ry'] = const NumRule(0, 0.06);
  r['lab.life.hoppers.height'] = size;
  r['lab.life.hoppers.aspect'] = const NumRule(0.5, 3);
  r['lab.life.hoppers.spots'] = const PtListRule(2, maxLen: 3);
  r['lab.life.hoppers.frames.dir'] = const StrRule();
  r['lab.life.hoppers.frames.prefix'] = const StrRule();
  r['lab.life.hoppers.frames.count'] = const IntRule(2, 200);
  r['lab.life.hoppers.frames.fps'] = const IntRule(1, 60);
  r['lab.life.hoppers.glowRadius'] = const NumRule(0.01, 0.3);
  r['lab.life.hoppers.keepOutMargin'] = const NumRule(0, 0.2);
  r['lab.life.hoppers.hopHeight'] = const NumRule(0, 0.2);
  r['lab.life.hoppers.hopMinMs'] = const IntRule(400, 800);
  r['lab.life.hoppers.hopMaxMs'] = const IntRule(400, 800);
  r['lab.life.hoppers.pauseMinSec'] = const NumRule(2, 6);
  r['lab.life.hoppers.pauseMaxSec'] = const NumRule(2, 6);
  r['lab.life.airSparkles.count'] = const IntRule(10, 20);
  r['lab.life.airSparkles.driftMinSec'] = const NumRule(3, 8);
  r['lab.life.airSparkles.driftMaxSec'] = const NumRule(3, 8);

  // yagaKick
  r['yagaKick.backdrop'] = const StrRule();
  r['yagaKick.imageSize'] = const IntPairRule();
  r['yagaKick.fadeMs'] = const IntRule(300, 1000);
  r['yagaKick.baba.frames.dir'] = const StrRule();
  r['yagaKick.baba.frames.prefix'] = const StrRule();
  r['yagaKick.baba.frames.count'] = const IntRule(2, 200);
  r['yagaKick.baba.frames.fps'] = const IntRule(1, 60);
  r['yagaKick.baba.frameSize'] = const IntPairRule();
  r['yagaKick.baba.heightFraction'] = size;
  r['yagaKick.baba.startX'] = const NumRule(-0.5, 1);
  r['yagaKick.baba.stopX'] = frac;
  r['yagaKick.baba.y'] = frac;
  // Feet line inside the frame (fraction of the frame height from the top).
  r['yagaKick.baba.footY'] = frac;
  r['yagaKick.baba.slideMs'] = const IntRule(100, 1000);
  r['yagaKick.baba.faceAnchor'] = const PtRule();
  r['yagaKick.baba.bamAnchor'] = const PtRule();
  r['yagaKick.baba.bubbleSide'] = side;
  r['yagaKick.baba.bubbleColor'] = const ColorRule();
  r['yagaKick.joltMs'] = const IntRule(100, 400);
  r['yagaKick.joltPx'] = const NumRule(1, 40);
  r['yagaKick.bamMs'] = const IntRule(400, 900);
  r['yagaKick.popMs'] = const IntRule(150, 350);
  r['yagaKick.flashes'] = const IntRule(3, 4);
  r['yagaKick.flashMs'] = const IntRule(30, 100);
  r['yagaKick.rays'] = const IntRule(10, 24);
  r['yagaKick.sparks'] = const IntRule(6, 30);
  r['yagaKick.burstSize'] = const NumRule(0.1, 0.8);
  r['yagaKick.tumbleMs'] = const IntRule(400, 1000);

  // helper lines (the lists may be empty or absent)
  r['helperLines.wrongGate[]'] = const StrRule(optional: true);
  r['helperLines.yagaKick[]'] = const StrRule(optional: true);

  for (final s in kWizardSoundNames) {
    r['sounds.$s'] = const NumRule(0, 600, openLo: true);
  }
  return r;
}

/// Pairs `[min, max]` that must satisfy `min <= max`.
const List<List<String>> kWizardRangePairs = [
  ['starSpace.sky.twinkleMinSec', 'starSpace.sky.twinkleMaxSec'],
  ['hold.glowMinRadius', 'hold.glowMaxRadius'],
  ['lab.life.flameCycleMinSec', 'lab.life.flameCycleMaxSec'],
  ['lab.life.steamRiseMinSec', 'lab.life.steamRiseMaxSec'],
  ['lab.life.pumpkinCycleMinSec', 'lab.life.pumpkinCycleMaxSec'],
  ['lab.life.ghosts.pauseMinSec', 'lab.life.ghosts.pauseMaxSec'],
  ['lab.life.ghosts.crossMinSec', 'lab.life.ghosts.crossMaxSec'],
  ['lab.life.bat.everyMinSec', 'lab.life.bat.everyMaxSec'],
  ['lab.life.bat.crossMinSec', 'lab.life.bat.crossMaxSec'],
  ['lab.life.hoppers.hopMinMs', 'lab.life.hoppers.hopMaxMs'],
  ['lab.life.hoppers.pauseMinSec', 'lab.life.hoppers.pauseMaxSec'],
  ['lab.life.airSparkles.driftMinSec', 'lab.life.airSparkles.driftMaxSec'],
];

// ---------------------------------------------------------------------------
// Reading helpers
// ---------------------------------------------------------------------------

Object? _at(Object? node, String path) {
  var cur = node;
  for (final seg in path.split('.')) {
    if (cur is Map) {
      cur = cur[seg];
    } else {
      return null;
    }
  }
  return cur;
}

void _walk(Object? node, List<String> segs, int i, String path,
    WizardRule rule, List<ConfigIssue> out) {
  void add(ConfigIssueKind kind, String field) {
    final issue = ConfigIssue(field, kind);
    if (!out.contains(issue)) out.add(issue);
  }

  if (i == segs.length) {
    if (node == null) {
      if (!rule.optional) add(ConfigIssueKind.missing, path);
    } else if (!rule.accepts(node)) {
      add(ConfigIssueKind.invalid, path);
    }
    return;
  }
  var seg = segs[i];
  final isList = seg.endsWith('[]');
  if (isList) seg = seg.substring(0, seg.length - 2);
  if (node is! Map) {
    add(node == null ? ConfigIssueKind.missing : ConfigIssueKind.invalid, path);
    return;
  }
  final childPath = path.isEmpty ? seg : '$path.$seg';
  final child = node[seg];
  if (!isList) {
    _walk(child, segs, i + 1, childPath, rule, out);
    return;
  }
  if (child == null) {
    if (!rule.optional) add(ConfigIssueKind.missing, childPath);
    return;
  }
  if (child is! List) {
    add(ConfigIssueKind.invalid, childPath);
    return;
  }
  for (var k = 0; k < child.length; k++) {
    _walk(child[k], segs, i + 1, '$childPath[$k]', rule, out);
  }
}

double _num(Object? data, String path) => (_at(data, path) as num).toDouble();

// ---------------------------------------------------------------------------
// Typed views over the checked data
// ---------------------------------------------------------------------------

class _V {
  const _V(this.m);
  final Map<String, dynamic> m;

  double _d(String k) => (m[k] as num).toDouble();
  int _i(String k) => (m[k] as num).toInt();
  String _s(String k) => m[k] as String;
  bool _b(String k) => m[k] as bool;
  int _c(String k) => int.parse(m[k] as String);
  Pt _p(String k) => _pt(m[k] as List);
  Map<String, dynamic> _m(String k) => m[k] as Map<String, dynamic>;
  List<Pt> _pl(String k) => _pts(m[k] as List);
}

Pt _pt(List l) => Pt((l[0] as num).toDouble(), (l[1] as num).toDouble());
List<Pt> _pts(List l) => [for (final p in l) _pt(p as List)];

class WindowCfg extends _V {
  const WindowCfg(super.m);
  Pt get anchor => _p('anchor');
  double get size => _d('size');
  int get flashMs => _i('flashMs');
}

class VeilCfg extends _V {
  const VeilCfg(super.m);
  Pt get anchor => _p('anchor');

  /// Width and height of the ellipse, fractions of the picture side.
  double get width => _d('width');
  double get height => _d('height');
  double get swirlSec => _d('swirlSec');
  int get sparkles => _i('sparkles');
}

class CastleDoorCfg extends _V {
  const CastleDoorCfg(super.m);
  double get x => _d('x');
  double get y => _d('y');
  double get size => _d('size');
  double get pulseSec => _d('pulseSec');
}

class FootprintsCfg extends _V {
  const FootprintsCfg(super.m);
  int get intervalMs => _i('intervalMs');
  double get heightFraction => _d('heightFraction');

  /// Screen fractions for one of [kRoadLayouts].
  List<Pt> pointsFor(String layout) => _pts(_m('points')[layout] as List);
}

class TowerCfg extends _V {
  const TowerCfg(super.m);
  String get backdrop => _s('backdrop');

  /// The same tower with the balcony empty: shown under the puff when the
  /// Wizard hides. Empty string = no such picture, the puff alone hides him.
  String get backdropEmpty => (m['backdropEmpty'] as String?) ?? '';
  int get fadeInMs => _i('fadeInMs');
  Pt get balcony => _p('balcony');
  String get bubbleSide => _s('bubbleSide');
  int get cardsDelayMs => _i('cardsDelayMs');
  int get wobbleMs => _i('wobbleMs');
  double get wobblePx => _d('wobblePx');
  WindowCfg get window => WindowCfg(_m('window'));
  VeilCfg get veil => VeilCfg(_m('veil'));
  CastleDoorCfg get door => CastleDoorCfg(_m('door'));

  /// The Wizard's face (width, height) as fractions of the picture side.
  Pt get face => _p('face');
  FootprintsCfg get footprints => FootprintsCfg(_m('footprints'));
  int get pullMs => _i('pullMs');
  int get revealMs => _i('revealMs');
  BalconyBatsCfg get bats => BalconyBatsCfg.fromMap(_m('bats'));
}

class SkyCfg extends _V {
  const SkyCfg(super.m);
  int get top => _c('top');
  int get bottom => _c('bottom');
  int get stars => _i('stars');
  double get twinkleMinSec => _d('twinkleMinSec');
  double get twinkleMaxSec => _d('twinkleMaxSec');
  double get driftSecPerLoop => _d('driftSecPerLoop');
  int get seed => _i('seed');
  List<List<Pt>> get constellations =>
      [for (final c in m['constellations'] as List) _pts(c as List)];
}

class GateCfg extends _V {
  const GateCfg(super.m);

  /// Text key of the word under the gate.
  String get word => _s('word');
  int get color => _c('color');
}

/// Gate positions and sizes for one screen layout.
class StarLayoutCfg extends _V {
  const StarLayoutCfg(super.m);
  List<double> get xs => [for (final x in m['xs'] as List) (x as num).toDouble()];
  double get y => _d('y');
  double get heightFraction => _d('heightFraction');
  double get aspect => _d('aspect');
  double get margin => _d('margin');
}

class StarSpaceCfg extends _V {
  const StarSpaceCfg(super.m);
  SkyCfg get sky => SkyCfg(_m('sky'));
  int get chimesPlayMs => _i('chimesPlayMs');
  int get appearGapMs => (_m('appear')['gapMs'] as num).toInt();
  int get appearFadeMs => (_m('appear')['fadeMs'] as num).toInt();
  int get flickerOutMs => _i('flickerOutMs');
  int get reshuffleGapMs => _i('reshuffleGapMs');
  double get hintTop => _d('hintTop');
  int get hintAfterMisses => _i('hintAfterMisses');
  int get candleSeconds => _i('candleSeconds');
  int get candleHeightPx => (_m('candle')['heightPx'] as num).toInt();
  int get candleGapPx => (_m('candle')['gapPx'] as num).toInt();
  List<GateCfg> get gates => [
        for (final g in m['gates'] as List)
          GateCfg(Map<String, dynamic>.from(g as Map)),
      ];

  /// Gate layout for one of [kRoadLayouts].
  StarLayoutCfg layout(String name) =>
      StarLayoutCfg(Map<String, dynamic>.from(_m('layouts')[name] as Map));
}

class HoldCfg extends _V {
  const HoldCfg(super.m);
  double get holdTimeSec => _d('holdTimeSec');
  int get holdTimeMs => (holdTimeSec * 1000).round();
  int get percentStep => _i('percentStep');
  double get brightnessBase => _d('brightnessBase');
  double get brightnessPeak => _d('brightnessPeak');
  double get glowMinRadius => _d('glowMinRadius');
  double get glowMaxRadius => _d('glowMaxRadius');
  int get glowFadeOutMs => _i('glowFadeOutMs');
  int get hintBubbleColor => _c('hintBubbleColor');
  String get hintBubbleSide => _s('hintBubbleSide');
}

class OpenCfg extends _V {
  const OpenCfg(super.m);
  int get glowMs => _i('glowMs');
  int get fadeMs => _i('fadeMs');

  /// Strongest opacity of the coloured light (never above 0.7).
  double get glowPeak => _d('glowPeak');

  /// Share of the radius where the glow fades out softly.
  double get glowSoftEdge => _d('glowSoftEdge');
  int get glowSparkles => _i('glowSparkles');
  int get openWideMs => _i('openWideMs');
  int get preloadMaxMs => _i('preloadMaxMs');
}

class WrongCfg extends _V {
  const WrongCfg(super.m);
  int get crackMs => _i('crackMs');
  int get darkMs => _i('darkMs');
  int get blackFlashMs => _i('blackFlashMs');
  int get outcomeFadeMs => _i('outcomeFadeMs');
}

class LabPanCfg extends _V {
  const LabPanCfg(super.m);
  double get startX => _d('startX');
  double get windowX => _d('windowX');
  double get cauldronX => _d('cauldronX');
  double get speedPerSec => _d('speedPerSec');
  int get pauseMs => _i('pauseMs');
  bool get startAfterGreeting => _b('startAfterGreeting');
}

class LabIntroCfg extends _V {
  const LabIntroCfg(super.m);
  int get mistInMs => _i('mistInMs');
  int get wizardFadeMs => _i('wizardFadeMs');
  int get mistThinMs => _i('mistThinMs');
}

class LabMistCfg extends _V {
  const LabMistCfg(super.m);
  Pt get anchor => _p('anchor');
  double get size => _d('size');
}

class LabWizardCfg extends _V {
  const LabWizardCfg(super.m);
  String get image => _s('image');
  Pt get anchor => _p('anchor');
  double get heightFraction => _d('heightFraction');

  /// Width / height of the picture.
  double get aspect => _d('aspect');
  String bubbleSideFor(String layout) => _m('bubbleSide')[layout] as String;
}

/// Min and max of a range in the file.
class RangeCfg {
  const RangeCfg(this.min, this.max);
  final double min;
  final double max;
}

class LabLifeCfg extends _V {
  const LabLifeCfg(super.m);

  List<Pt> get candles => _pl('candles');
  RangeCfg get flameCycleSec =>
      RangeCfg(_d('flameCycleMinSec'), _d('flameCycleMaxSec'));
  Pt get cauldron => _p('cauldron');
  int get blueFlames => _i('blueFlames');
  int get steamPuffs => _i('steamPuffs');
  RangeCfg get steamRiseSec =>
      RangeCfg(_d('steamRiseMinSec'), _d('steamRiseMaxSec'));
  Pt get beamAnchor => _pt(_m('beam')['anchor'] as List);
  int get beamSparkles => (_m('beam')['sparkles'] as num).toInt();
  List<Pt> get pumpkins => _pl('pumpkins');
  RangeCfg get pumpkinCycleSec =>
      RangeCfg(_d('pumpkinCycleMinSec'), _d('pumpkinCycleMaxSec'));

  Map<String, dynamic> get _ghosts => _m('ghosts');
  int get ghostCount => (_ghosts['count'] as num).toInt();
  double get ghostHeight => (_ghosts['height'] as num).toDouble();
  RangeCfg get ghostPauseSec => RangeCfg((_ghosts['pauseMinSec'] as num).toDouble(),
      (_ghosts['pauseMaxSec'] as num).toDouble());
  RangeCfg get ghostCrossSec => RangeCfg((_ghosts['crossMinSec'] as num).toDouble(),
      (_ghosts['crossMaxSec'] as num).toDouble());

  Map<String, dynamic> get _bat => _m('bat');
  String get batHangImage => _bat['hangImage'] as String;
  String get batFlyImage => _bat['flyImage'] as String;
  String get batFlySideImage => _bat['flySideImage'] as String;

  /// Height of the hanging bat (fraction of the picture height).
  double get batHeight => (_bat['height'] as num).toDouble();
  double get batFlyHeight => (_bat['flyHeight'] as num).toDouble();
  double get batFlapHz => (_bat['flapHz'] as num).toDouble();
  double get batFlapMin => (_bat['flapMin'] as num).toDouble();
  double get batDropAt => (_bat['dropAt'] as num).toDouble();
  double get batLandAt => (_bat['landAt'] as num).toDouble();
  double get batFrontBelow => (_bat['frontBelow'] as num).toDouble();

  /// Where the bats hang (the top of the bat), one point each.
  List<Pt> get batAnchors => _pts(_bat['anchors'] as List);
  double get batSwayDeg => (_bat['swayDeg'] as num).toDouble();
  double get batSwaySec => (_bat['swaySec'] as num).toDouble();
  RangeCfg get batEverySec => RangeCfg((_bat['everyMinSec'] as num).toDouble(),
      (_bat['everyMaxSec'] as num).toDouble());

  /// How long one flight lasts.
  RangeCfg get batCrossSec => RangeCfg((_bat['crossMinSec'] as num).toDouble(),
      (_bat['crossMaxSec'] as num).toDouble());
  Map<String, dynamic> get batLoop => _bat['loop'] as Map<String, dynamic>;

  Map<String, dynamic> get _hop => _m('hoppers');
  int get hopperCount => spots.length;
  double get hopperHeight => (_hop['height'] as num).toDouble();

  /// Width / height of one jack-o'-lantern frame.
  double get hopperAspect => (_hop['aspect'] as num).toDouble();

  /// Where the pumpkins stand (feet), fractions of the picture.
  List<Pt> get spots => _pts(_hop['spots'] as List);
  String get jackDir => (_hop['frames'] as Map)['dir'] as String;
  String get jackPrefix => (_hop['frames'] as Map)['prefix'] as String;
  int get jackCount => ((_hop['frames'] as Map)['count'] as num).toInt();
  int get jackFps => ((_hop['frames'] as Map)['fps'] as num).toInt();
  double get jackGlowRadius => (_hop['glowRadius'] as num).toDouble();
  double get keepOutMargin => (_hop['keepOutMargin'] as num).toDouble();
  double get hopHeight => (_hop['hopHeight'] as num).toDouble();
  RangeCfg get hopMs => RangeCfg((_hop['hopMinMs'] as num).toDouble(),
      (_hop['hopMaxMs'] as num).toDouble());
  RangeCfg get hopPauseSec => RangeCfg((_hop['pauseMinSec'] as num).toDouble(),
      (_hop['pauseMaxSec'] as num).toDouble());

  Map<String, dynamic> get _air => _m('airSparkles');
  int get airSparkleCount => (_air['count'] as num).toInt();
  RangeCfg get airDriftSec => RangeCfg((_air['driftMinSec'] as num).toDouble(),
      (_air['driftMaxSec'] as num).toDouble());

  /// Everything that animates at once (candles and pumpkins count once each,
  /// as their flame or glow; the bat counts as one).
  int get animatedItems =>
      candles.length +
      pumpkins.length +
      blueFlames +
      steamPuffs +
      beamSparkles +
      ghostCount +
      batAnchors.length +
      hopperCount +
      airSparkleCount;
}

class LabCfg extends _V {
  const LabCfg(super.m);
  String get backdrop => _s('backdrop');
  List<int> get imageSize =>
      [for (final v in m['imageSize'] as List) (v as num).toInt()];
  double get imageAspect => imageSize[0] / imageSize[1];
  int get openFadeMs => _i('openFadeMs');
  int get hintMs => _i('hintMs');
  LabPanCfg get pan => LabPanCfg(_m('pan'));
  LabIntroCfg get intro => LabIntroCfg(_m('intro'));
  LabMistCfg get mist => LabMistCfg(_m('mist'));
  LabWizardCfg get wizard => LabWizardCfg(_m('wizard'));
  LabLifeCfg get life => LabLifeCfg(_m('life'));

  /// The Wizard's area (feet, body and a margin around him) as fractions of
  /// the picture: x of the width, y of the height.
  Rect get wizardArea {
    final ratio = imageSize[1] / imageSize[0];
    final h = wizard.heightFraction;
    final w = h * wizard.aspect * ratio;
    final m = life.keepOutMargin;
    final a = wizard.anchor;
    return Rect.fromLTRB(a.x - w / 2 - m * ratio, a.y - h - m,
        a.x + w / 2 + m * ratio, a.y + m);
  }

  /// The box a pumpkin standing at [spot] can fill, hop included.
  Rect jackBox(Pt spot) {
    final ratio = imageSize[1] / imageSize[0];
    final h = life.hopperHeight;
    final w = h * life.hopperAspect * ratio;
    return Rect.fromLTRB(
        spot.x - w / 2, spot.y - h - life.hopHeight, spot.x + w / 2, spot.y);
  }

  /// True when a pumpkin at [spot] stays out of the Wizard's area.
  bool jackKeepsOut(Pt spot) => !wizardArea.overlaps(jackBox(spot));
}

class BabaCfg extends _V {
  const BabaCfg(super.m);

  /// The swing frames: `<dir>/<prefix>_01.webp` ... `_<count>.webp`.
  String get framesDir => (m['frames'] as Map)['dir'] as String;
  String get framesPrefix => (m['frames'] as Map)['prefix'] as String;
  int get frameCount => ((m['frames'] as Map)['count'] as num).toInt();
  int get fps => ((m['frames'] as Map)['fps'] as num).toInt();

  /// Width and height of one frame in pixels.
  List<int> get frameSize =>
      [for (final v in m['frameSize'] as List) (v as num).toInt()];
  double get frameAspect => frameSize[0] / frameSize[1];
  double get heightFraction => _d('heightFraction');
  double get startX => _d('startX');
  double get stopX => _d('stopX');
  double get y => _d('y');

  /// Where her feet are inside the frame (fraction of the frame height).
  double get footY => _d('footY');
  int get slideMs => _i('slideMs');

  /// Beside her face, in fractions of the frame (for the speech bubble).
  Pt get faceAnchor => _p('faceAnchor');

  /// The spoon head in the last frame, in fractions of the frame.
  Pt get bamAnchor => _p('bamAnchor');

  /// Side of Baba Yaga's speech bubble and its rim colour.
  String get bubbleSide => _s('bubbleSide');
  int get bubbleColor => _c('bubbleColor');
}

class YagaKickCfg extends _V {
  const YagaKickCfg(super.m);
  String get backdrop => _s('backdrop');
  List<int> get imageSize =>
      [for (final v in m['imageSize'] as List) (v as num).toInt()];
  double get imageAspect => imageSize[0] / imageSize[1];
  int get fadeMs => _i('fadeMs');
  BabaCfg get baba => BabaCfg(_m('baba'));
  int get joltMs => _i('joltMs');
  double get joltPx => _d('joltPx');

  /// The BAM burst: how long it stays lively, how long the pop-in takes.
  int get bamMs => _i('bamMs');
  int get popMs => _i('popMs');
  int get flashes => _i('flashes');
  int get flashMs => _i('flashMs');
  int get rays => _i('rays');
  int get sparks => _i('sparks');

  /// Burst radius as a fraction of the picture height.
  double get burstSize => _d('burstSize');
  int get tumbleMs => _i('tumbleMs');
}

// ---------------------------------------------------------------------------
// The config
// ---------------------------------------------------------------------------

/// Everything about the Wizard's road, read from `wizard_road.json`.
///
/// Immutable. Build one with [parse] or [fromJson]; both collect every
/// problem instead of stopping at the first.
class WizardRoadConfig {
  WizardRoadConfig._(this._data);

  final Map<String, dynamic> _data;

  /// The last config that parsed; never replaced by a failed parse.
  static WizardRoadConfig? lastGood;

  static const String assetPath = 'assets/data/scenes/wizard_road.json';

  TowerCfg get tower => TowerCfg(_sub('tower'));
  StarSpaceCfg get starSpace => StarSpaceCfg(_sub('starSpace'));
  HoldCfg get hold => HoldCfg(_sub('hold'));

  /// Where each gate always leads.
  Map<Gate, GateDestination> get gateMap {
    final g = _sub('gates');
    return {
      for (final gate in Gate.values)
        gate: GateDestination.values.byName(g[gate.name] as String),
    };
  }
  OpenCfg get open => OpenCfg(_sub('open'));
  WrongCfg get wrong => WrongCfg(_sub('wrong'));
  LabCfg get lab => LabCfg(_sub('lab'));
  YagaKickCfg get yagaKick => YagaKickCfg(_sub('yagaKick'));

  /// Helper lines after a wrong gate (may be empty).
  List<String> get wrongGateLines => _lines('wrongGate');

  /// Helper lines after the Yaga kick (may be empty).
  List<String> get yagaKickLines => _lines('yagaKick');

  /// Duration in seconds of each sound.
  Map<String, double> get sounds => {
        for (final e in _sub('sounds').entries)
          e.key: (e.value as num).toDouble(),
      };

  /// Player-facing texts, exactly as stored.
  Map<String, String> get texts => {
        for (final e in _sub('texts').entries) e.key: e.value as String,
      };

  Map<String, dynamic> _sub(String k) => _data[k] as Map<String, dynamic>;

  List<String> _lines(String k) {
    final v = (_data['helperLines'] as Map?)?[k];
    return v is List ? [for (final s in v) s as String] : const [];
  }

  /// A deep copy of the file content, ready to print.
  Map<String, dynamic> toJson() =>
      jsonDecode(jsonEncode(_data)) as Map<String, dynamic>;

  String toJsonString() => jsonEncode(_data);

  @override
  bool operator ==(Object other) =>
      other is WizardRoadConfig && other.toJsonString() == toJsonString();

  @override
  int get hashCode => toJsonString().hashCode;

  /// Reads [source] as JSON text. Never throws.
  static WizardRoadParseResult parse(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      return const WizardRoadParseResult(
          null, [ConfigIssue('<root>', ConfigIssueKind.notJson)]);
    }
    return fromJson(decoded);
  }

  /// Checks an already decoded JSON value. Never throws.
  static WizardRoadParseResult fromJson(Object? json) {
    if (json is! Map) {
      return const WizardRoadParseResult(
          null, [ConfigIssue('<root>', ConfigIssueKind.invalid)]);
    }
    final Map<String, dynamic> data;
    try {
      data = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
    } catch (_) {
      return const WizardRoadParseResult(
          null, [ConfigIssue('<root>', ConfigIssueKind.invalid)]);
    }

    final issues = <ConfigIssue>[];
    kWizardRules.forEach((path, rule) {
      _walk(data, path.split('.'), 0, '', rule, issues);
    });
    _checkTexts(data, issues);
    if (issues.isEmpty) _crossChecks(data, issues);
    if (issues.isNotEmpty) return WizardRoadParseResult(null, issues);

    final texts = Map<String, dynamic>.from(data['texts'] as Map? ?? {});
    for (final k in kWizardTextKeys) {
      texts.putIfAbsent(k, () => kWizardTextMissing);
    }
    data['texts'] = texts;

    final config = WizardRoadConfig._(data);
    lastGood = config;
    return WizardRoadParseResult(config, const []);
  }

  static void _checkTexts(Map<String, dynamic> data, List<ConfigIssue> out) {
    final t = data['texts'];
    if (t == null) return; // all texts fall back to the TODO marker
    if (t is! Map) {
      out.add(const ConfigIssue('texts', ConfigIssueKind.invalid));
      return;
    }
    for (final e in t.entries) {
      if (e.value is! String) {
        out.add(ConfigIssue('texts.${e.key}', ConfigIssueKind.invalid));
      }
    }
  }

  static void _crossChecks(Map<String, dynamic> d, List<ConfigIssue> out) {
    void bad(String field) =>
        out.add(ConfigIssue(field, ConfigIssueKind.invalid));

    for (final p in kWizardRangePairs) {
      if (_num(d, p[0]) > _num(d, p[1])) bad(p[1]);
    }
    if (_num(d, 'hold.brightnessBase') >= _num(d, 'hold.brightnessPeak')) {
      bad('hold.brightnessPeak');
    }
    final holdMs = (_num(d, 'hold.holdTimeSec') * 1000).round();
    final step = _num(d, 'hold.percentStep').toInt();
    if ((holdMs * step) % 100 != 0) bad('hold.percentStep');
    if (_num(d, 'starSpace.appear.gapMs') * 2 +
            _num(d, 'starSpace.appear.fadeMs') >
        1000) {
      bad('starSpace.appear.fadeMs');
    }
    if ((_at(d, 'starSpace.gates') as List).length != 3) {
      bad('starSpace.gates');
    }
    final map = {
      for (final g in Gate.values)
        g: GateDestination.values.byName(_at(d, 'gates.${g.name}') as String),
    };
    if (!isValidGateMap(map)) bad('gates');
    if (_num(d, 'yagaKick.popMs') > _num(d, 'yagaKick.bamMs')) {
      bad('yagaKick.popMs');
    }
    if (_num(d, 'yagaKick.joltMs') > _num(d, 'yagaKick.bamMs')) {
      bad('yagaKick.joltMs');
    }
    final lab = LabCfg(Map<String, dynamic>.from(_at(d, 'lab') as Map));
    for (var i = 0; i < lab.life.spots.length; i++) {
      if (!lab.jackKeepsOut(lab.life.spots[i])) {
        bad('lab.life.hoppers.spots[$i]');
      }
    }
    if (LabLifeCfg(Map<String, dynamic>.from(_at(d, 'lab.life') as Map))
            .animatedItems >
        60) {
      bad('lab.life');
    }
  }

  /// Reads the asset (or [source], for tests). On failure the result holds
  /// the issues and [lastGood] stays as it was.
  static Future<WizardRoadParseResult> load(
      {bool reload = false, String? source}) async {
    final cached = lastGood;
    if (cached != null && !reload && source == null) {
      return WizardRoadParseResult(cached, const []);
    }
    final String text;
    try {
      text = source ?? await rootBundle.loadString(assetPath);
    } catch (e) {
      debugPrint('wizard_road.json could not be read: $e');
      return const WizardRoadParseResult(
          null, [ConfigIssue('<file>', ConfigIssueKind.missing)]);
    }
    final result = parse(text);
    for (final i in result.issues) {
      debugPrint('wizard_road.json $i');
    }
    return result;
  }
}
