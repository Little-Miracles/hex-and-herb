import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'yaga_road_config.dart' show Pt, kRoadLayouts;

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
  'apprentice_vanished',
  'gate_moon',
  'gate_star',
  'gate_comet',
  'star_hint',
  'hold_hint',
  'drag_hint',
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
  const PtListRule(this.minLen);
  final int minLen;

  @override
  bool accepts(Object value) =>
      value is List &&
      value.length >= minLen &&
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
  r['tower.fadeInMs'] = const IntRule(100, 5000);
  r['tower.balcony'] = const PtRule();
  r['tower.bubbleSide'] = side;
  r['tower.cardsDelayMs'] = const IntRule(0, 500);
  r['tower.wobbleMs'] = const IntRule(600, 600);
  r['tower.wobblePx'] = const NumRule(1, 40);
  r['tower.window.anchor'] = const PtRule();
  r['tower.window.size'] = size;
  r['tower.window.flashMs'] = const IntRule(400, 700);
  r['tower.mist.anchor'] = const PtRule();
  r['tower.mist.size'] = size;
  r['tower.mist.fadeInMs'] = const IntRule(0, 3000);
  r['tower.mist.swirlSec'] = const NumRule(1, 60);
  r['tower.mist.image'] = const StrRule(allowEmpty: true);
  r['tower.footprints.intervalMs'] = const IntRule(50, 2000);
  r['tower.footprints.heightFraction'] = size;
  for (final l in kRoadLayouts) {
    r['tower.footprints.points.$l'] = const PtListRule(2);
  }
  r['tower.cameraSlideMs'] = const IntRule(100, 3000);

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
  r['open.flashMs'] = const IntRule(600, 600);
  r['open.fadeMs'] = const IntRule(800, 800);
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
  r['lab.life.bat.image'] = const StrRule();
  r['lab.life.bat.height'] = size;
  r['lab.life.bat.y'] = frac;
  r['lab.life.bat.everyMinSec'] = const NumRule(10, 30);
  r['lab.life.bat.everyMaxSec'] = const NumRule(10, 30);
  r['lab.life.bat.crossMinSec'] = const NumRule(3, 6);
  r['lab.life.bat.crossMaxSec'] = const NumRule(3, 6);
  r['lab.life.hoppers.count'] = const IntRule(2, 3);
  r['lab.life.hoppers.height'] = size;
  r['lab.life.hoppers.hopMinMs'] = const IntRule(400, 800);
  r['lab.life.hoppers.hopMaxMs'] = const IntRule(400, 800);
  r['lab.life.hoppers.pauseMinSec'] = const NumRule(2, 8);
  r['lab.life.hoppers.pauseMaxSec'] = const NumRule(2, 8);
  r['lab.life.airSparkles.count'] = const IntRule(10, 20);
  r['lab.life.airSparkles.driftMinSec'] = const NumRule(3, 8);
  r['lab.life.airSparkles.driftMaxSec'] = const NumRule(3, 8);

  // yagaKick
  r['yagaKick.backdrop'] = const StrRule();
  r['yagaKick.imageSize'] = const IntPairRule();
  r['yagaKick.fadeMs'] = const IntRule(300, 1000);
  r['yagaKick.baba.image'] = const StrRule();
  r['yagaKick.baba.flipX'] = const BoolRule();
  r['yagaKick.baba.heightFraction'] = size;
  r['yagaKick.baba.startX'] = const NumRule(-0.5, 1);
  r['yagaKick.baba.stopX'] = frac;
  r['yagaKick.baba.y'] = frac;
  r['yagaKick.baba.walkMs'] = const IntRule(300, 5000);
  r['yagaKick.baba.steps'] = const IntRule(1, 20);
  r['yagaKick.baba.bounce'] = const NumRule(0, 0.03);
  r['yagaKick.baba.bubbleSide'] = side;
  r['yagaKick.baba.bubbleColor'] = const ColorRule();
  r['yagaKick.tiltMs'] = const IntRule(200, 500);
  r['yagaKick.thumpMs'] = const IntRule(100, 400);
  r['yagaKick.joltMs'] = const IntRule(100, 400);
  r['yagaKick.joltPx'] = const NumRule(1, 40);
  r['yagaKick.bonkMs'] = const IntRule(200, 500);
  r['yagaKick.stars'] = const IntRule(5, 8);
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

class MistCfg extends _V {
  const MistCfg(super.m);
  Pt get anchor => _p('anchor');
  double get size => _d('size');
  int get fadeInMs => _i('fadeInMs');
  double get swirlSec => _d('swirlSec');

  /// Optional picture drawn over the code mist; empty = code mist only.
  String get image => _s('image');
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
  int get fadeInMs => _i('fadeInMs');
  Pt get balcony => _p('balcony');
  String get bubbleSide => _s('bubbleSide');
  int get cardsDelayMs => _i('cardsDelayMs');
  int get wobbleMs => _i('wobbleMs');
  double get wobblePx => _d('wobblePx');
  WindowCfg get window => WindowCfg(_m('window'));
  MistCfg get mist => MistCfg(_m('mist'));
  FootprintsCfg get footprints => FootprintsCfg(_m('footprints'));
  int get cameraSlideMs => _i('cameraSlideMs');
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
  int get flashMs => _i('flashMs');
  int get fadeMs => _i('fadeMs');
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
  String get batImage => _bat['image'] as String;
  double get batHeight => (_bat['height'] as num).toDouble();
  double get batY => (_bat['y'] as num).toDouble();
  RangeCfg get batEverySec => RangeCfg((_bat['everyMinSec'] as num).toDouble(),
      (_bat['everyMaxSec'] as num).toDouble());
  RangeCfg get batCrossSec => RangeCfg((_bat['crossMinSec'] as num).toDouble(),
      (_bat['crossMaxSec'] as num).toDouble());

  Map<String, dynamic> get _hop => _m('hoppers');
  int get hopperCount => (_hop['count'] as num).toInt();
  double get hopperHeight => (_hop['height'] as num).toDouble();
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
      1 +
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
}

class BabaCfg extends _V {
  const BabaCfg(super.m);
  String get image => _s('image');
  bool get flipX => _b('flipX');
  double get heightFraction => _d('heightFraction');
  double get startX => _d('startX');
  double get stopX => _d('stopX');
  double get y => _d('y');
  int get walkMs => _i('walkMs');
  int get steps => _i('steps');
  double get bounce => _d('bounce');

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
  int get tiltMs => _i('tiltMs');
  int get thumpMs => _i('thumpMs');
  int get joltMs => _i('joltMs');
  double get joltPx => _d('joltPx');
  int get bonkMs => _i('bonkMs');
  int get stars => _i('stars');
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
    final kick = _num(d, 'yagaKick.tiltMs') +
        _num(d, 'yagaKick.thumpMs') +
        _num(d, 'yagaKick.joltMs') +
        _num(d, 'yagaKick.bonkMs') +
        _num(d, 'yagaKick.tumbleMs');
    if (kick > 3000) bad('yagaKick.tumbleMs');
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
