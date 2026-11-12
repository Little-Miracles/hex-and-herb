// Generator and mutator for wizard_road.json. Both are driven by the same
// rule table the parser uses (`kWizardRules`), so every range is written once.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:hex_and_herb/data/wizard_road_config.dart';

import 'prop_test.dart';

Map<String, dynamic>? _base;

/// The real file, decoded once.
Map<String, dynamic> realWizardJson() {
  return _base ??= jsonDecode(
          File(WizardRoadConfig.assetPath).readAsStringSync())
      as Map<String, dynamic>;
}

/// A deep copy, so tests can edit freely.
Map<String, dynamic> copyJson(Map<String, dynamic> m) =>
    jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

/// Path as the parser prints it: `starSpace.gates[1].word`.
String pathString(List<Object> segs) {
  final b = StringBuffer();
  for (final s in segs) {
    if (s is int) {
      b.write('[$s]');
    } else {
      if (b.isNotEmpty) b.write('.');
      b.write(s);
    }
  }
  return b.toString();
}

/// Every concrete path in [base] that matches a rule pattern.
List<List<Object>> expandPattern(Map<String, dynamic> base, String pattern) {
  var current = <List<Object>>[[]];
  for (var seg in pattern.split('.')) {
    final isList = seg.endsWith('[]');
    if (isList) seg = seg.substring(0, seg.length - 2);
    final next = <List<Object>>[];
    for (final p in current) {
      final node = getAt(base, p);
      if (node is! Map || !node.containsKey(seg)) continue;
      if (!isList) {
        next.add([...p, seg]);
      } else {
        final list = node[seg];
        if (list is List) {
          for (var i = 0; i < list.length; i++) {
            next.add([...p, seg, i]);
          }
        }
      }
    }
    current = next;
  }
  return current;
}

Object? getAt(Object? root, List<Object> segs) {
  var cur = root;
  for (final s in segs) {
    if (s is int) {
      cur = cur is List && s < cur.length ? cur[s] : null;
    } else {
      cur = cur is Map ? cur[s] : null;
    }
  }
  return cur;
}

void setAt(Map<String, dynamic> root, List<Object> segs, Object? value) {
  final parent = getAt(root, segs.sublist(0, segs.length - 1));
  final last = segs.last;
  if (last is int) {
    (parent as List)[last] = value;
  } else {
    (parent as Map)[last] = value;
  }
}

void removeAt(Map<String, dynamic> root, List<Object> segs) {
  final parent = getAt(root, segs.sublist(0, segs.length - 1));
  (parent as Map).remove(segs.last);
}

double _round3(double v) => (v * 1000).round() / 1000;

Object _pt(Gen g) => [_round3(g.random.nextDouble()), _round3(g.random.nextDouble())];

/// A value the rule accepts.
Object sampleFor(WizardRule rule, Gen g) {
  if (rule is NumRule) {
    var v = _round3(g.doubleInRange(rule.lo, rule.hi));
    if (v < rule.lo) v = rule.lo;
    if (v > rule.hi) v = rule.hi;
    if (rule.openLo && v <= rule.lo) v = rule.hi;
    return v;
  }
  if (rule is IntRule) {
    if (rule.divides100) {
      return g.pick(const [1, 2, 4, 5, 10, 20, 25, 50]
          .where((d) => d >= rule.lo && d <= rule.hi)
          .toList());
    }
    return g.intInRange(rule.lo, rule.hi);
  }
  if (rule is StrRule) {
    if (rule.allowEmpty && g.boolean()) return '';
    return g.word();
  }
  if (rule is ColorRule) {
    final b = StringBuffer('0x');
    for (var i = 0; i < 8; i++) {
      b.write('0123456789ABCDEF'[g.random.nextInt(16)]);
    }
    return b.toString();
  }
  if (rule is BoolRule) return g.boolean();
  if (rule is EnumRule) return g.pick(rule.values);
  if (rule is PtRule) return _pt(g);
  if (rule is PtListRule) {
    final spare = rule.maxLen == null ? 4 : rule.maxLen! - rule.minLen + 1;
    return [for (var i = 0; i < rule.minLen + g.random.nextInt(spare); i++) _pt(g)];
  }
  if (rule is PtListListRule) {
    return [
      for (var i = 0; i < rule.minLen + g.random.nextInt(3); i++)
        [for (var j = 0; j < rule.innerMin + g.random.nextInt(3); j++) _pt(g)],
    ];
  }
  if (rule is FracListRule) {
    return [for (var i = 0; i < rule.length; i++) _round3(g.random.nextDouble())];
  }
  if (rule is IntPairRule) return [g.intInRange(1, 4000), g.intInRange(1, 4000)];
  throw StateError('unknown rule ${rule.runtimeType}');
}

/// A value the rule rejects (wrong type, or out of range for numbers).
Object badFor(WizardRule rule, Gen g) {
  if (rule is NumRule && g.boolean()) return rule.hi + 1 + g.random.nextInt(5);
  if (rule is IntRule && g.boolean()) {
    return rule.hi + 1 + g.random.nextInt(5);
  }
  return <String, dynamic>{'bad': true};
}

const String _textPool =
    'abcdefghijklmnopqrstuvwxyz ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
    ' .,!?-\'"\u2014\u2026\u2039\u203A%:';

/// A text with at least one letter, special characters, odd spacing.
String genText(Gen g) {
  final len = 1 + g.random.nextInt(60);
  final b = StringBuffer('a');
  for (var i = 0; i < len; i++) {
    b.write(_textPool[g.random.nextInt(_textPool.length)]);
  }
  final s = b.toString();
  return g.boolean() ? ' $s ' : s;
}

/// A valid config as a JSON map: every field redrawn inside its rule.
Map<String, dynamic> genValidConfigJson(Random random) {
  final g = Gen(random);
  final m = copyJson(realWizardJson());

  kWizardRules.forEach((pattern, rule) {
    if (pattern.startsWith('helperLines')) return;
    for (final p in expandPattern(m, pattern)) {
      setAt(m, p, sampleFor(rule, g));
    }
  });

  // Cross-field repairs.
  for (final pair in kWizardRangePairs) {
    final a = getAt(m, pair[0].split('.')) as num;
    final b = getAt(m, pair[1].split('.')) as num;
    if (a > b) {
      setAt(m, pair[0].split('.'), b);
      setAt(m, pair[1].split('.'), a);
    }
  }
  // The gates lead to three different places, in any order.
  final places = ['yaga', 'crossroads', 'wizard']..shuffle(g.random);
  m['gates'] = <String, dynamic>{'moon': places[0], 'comet': places[1], 'star': places[2]};
  final hold = m['hold'] as Map<String, dynamic>;
  var peak = (hold['brightnessPeak'] as num).toDouble();
  if (peak < 0.2) peak = 0.2;
  hold['brightnessPeak'] = peak;
  if ((hold['brightnessBase'] as num) >= peak) {
    hold['brightnessBase'] = _round3(peak / 2);
  }
  hold['holdTimeSec'] = g.intInRange(5, 50) / 10;
  final lab = m['lab'] as Map<String, dynamic>;
  final life = lab['life'] as Map<String, dynamic>;
  // The pumpkins must stay out of the Wizard's area, so those numbers are
  // kept as in the real file.
  final real = realWizardJson()['lab'] as Map<String, dynamic>;
  lab['imageSize'] = real['imageSize'];
  (lab['wizard'] as Map<String, dynamic>)['anchor'] =
      (real['wizard'] as Map<String, dynamic>)['anchor'];
  (lab['wizard'] as Map<String, dynamic>)['heightFraction'] =
      (real['wizard'] as Map<String, dynamic>)['heightFraction'];
  (lab['wizard'] as Map<String, dynamic>)['aspect'] =
      (real['wizard'] as Map<String, dynamic>)['aspect'];
  final hop = life['hoppers'] as Map<String, dynamic>;
  final realHop = (real['life'] as Map<String, dynamic>)['hoppers'] as Map<String, dynamic>;
  for (final k in ['spots', 'height', 'aspect', 'keepOutMargin', 'hopHeight']) {
    hop[k] = realHop[k];
  }
  life['steamPuffs'] = 1;
  life['blueFlames'] = 1;

  m['helperLines'] = {
    'wrongGate': [for (var i = 0; i < g.random.nextInt(5); i++) genText(g)],
    'yagaKick': [for (var i = 0; i < g.random.nextInt(5); i++) genText(g)],
  };
  final texts = <String, dynamic>{
    for (final k in kWizardTextKeys) k: genText(g),
  };
  if (g.boolean()) texts['extra_${g.word()}'] = genText(g);
  m['texts'] = texts;
  return m;
}

/// Concrete required leaf paths of [m] with their rule (optional ones left out).
List<MapEntry<List<Object>, WizardRule>> requiredLeaves(
    Map<String, dynamic> m) {
  final out = <MapEntry<List<Object>, WizardRule>>[];
  kWizardRules.forEach((pattern, rule) {
    if (rule.optional) return;
    for (final p in expandPattern(m, pattern)) {
      out.add(MapEntry(p, rule));
    }
  });
  return out;
}
