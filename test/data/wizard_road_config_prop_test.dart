import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/data/wizard_road_texts.dart';

import '../helpers/prop_test.dart';
import '../helpers/wizard_config_gen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  WizardRoadConfig realConfig() {
    final r = WizardRoadConfig.parse(jsonEncode(realWizardJson()));
    expect(r.issues, isEmpty);
    return r.config!;
  }

  test('the real wizard_road.json parses without issues', () async {
    final r = await WizardRoadConfig.load(reload: true);
    expect(r.issues, isEmpty);
    final c = r.config!;
    expect(identical(WizardRoadConfig.lastGood, c), isTrue);
    expect(c.texts['spell_right'],
        'Moon and stars, light the way \u2014 a friend has come to stay!');
    expect(c.texts['drag_hint'], '\u2039 drag to look around \u203A');
    expect(c.texts['apprentice_vanished'],
        'He vanished! And the path\u2026 turns left!');
    expect(c.texts.values, isNot(contains(kWizardTextMissing)));
    expect(c.wrongGateLines, hasLength(3));
    expect(c.yagaKickLines, hasLength(2));
    expect(c.starSpace.gates, hasLength(3));
    expect(c.hold.holdTimeMs, 2000);
    expect(c.starSpace.candleSeconds, 10);
    expect(c.lab.life.animatedItems, lessThanOrEqualTo(60));
    expect(c.sounds.keys, containsAll(kWizardSoundNames));
  });

  test('an empty object reports issues and keeps lastGood', () {
    final good = realConfig();
    final r = WizardRoadConfig.parse('{}');
    expect(r.config, isNull);
    expect(r.issues, isNotEmpty);
    expect(identical(WizardRoadConfig.lastGood, good), isTrue);
  });

  // Feature: wizard-road, Property 12: Configuration round trip
  propTest('P12 printing then parsing a valid config returns an equal config',
      (random) {
    final json = genValidConfigJson(random);
    final first = WizardRoadConfig.parse(jsonEncode(json));
    expect(first.issues, isEmpty);
    final config = first.config!;
    expect(identical(WizardRoadConfig.lastGood, config), isTrue);

    final second = WizardRoadConfig.parse(config.toJsonString());
    expect(second.issues, isEmpty);
    expect(second.config, equals(config));
    expect(second.config.hashCode, config.hashCode);
    expect(identical(WizardRoadConfig.lastGood, second.config), isTrue);

    // toJson is a copy that parses to the same thing too.
    final third = WizardRoadConfig.parse(jsonEncode(config.toJson()));
    expect(third.config, equals(config));
    // Lists keep their order.
    expect(config.wrongGateLines, json['helperLines']['wrongGate']);
    expect(config.tower.footprints.pointsFor('landscape').length,
        (json['tower']['footprints']['points']['landscape'] as List).length);
  });

  // Feature: wizard-road, Property 13: Every offending field is named
  propTest('P13 every missing or invalid field is named, lastGood unchanged',
      (random) {
    final good = realConfig();
    final gen = Gen(random);
    final json = genValidConfigJson(random);
    final leaves = requiredLeaves(json);
    final count = 1 + random.nextInt(4);
    final expected = <String, ConfigIssueKind>{};
    final used = <String>{};
    var guard = 0;
    while (expected.length < count && guard++ < 50) {
      final leaf = leaves[random.nextInt(leaves.length)];
      final name = pathString(leaf.key);
      if (!used.add(name)) continue;
      if (gen.boolean()) {
        removeAt(json, leaf.key);
        expected[name] = ConfigIssueKind.missing;
      } else {
        setAt(json, leaf.key, badFor(leaf.value, gen));
        expected[name] = ConfigIssueKind.invalid;
      }
    }

    final r = WizardRoadConfig.parse(jsonEncode(json));
    expect(r.config, isNull);
    final got = {for (final i in r.issues) i.field: i.kind};
    expect(got, expected);
    expect(r.issues.length, expected.length);
    expect(identical(WizardRoadConfig.lastGood, good), isTrue);
  });

  // Feature: wizard-road, Property 14: Unreadable content is reported as such
  propTest('P14 content that is not JSON gives one notJson issue', (random) {
    final good = realConfig();
    final text = '{${Gen(random).string(maxLen: 30)}';
    final r = WizardRoadConfig.parse(text);
    expect(r.config, isNull);
    expect(r.issues, [const ConfigIssue('<root>', ConfigIssueKind.notJson)]);
    expect(identical(WizardRoadConfig.lastGood, good), isTrue);
  });

  // Feature: wizard-road, Property 15: Text fidelity and the TODO marker
  propTest('P15 texts are kept exactly and missing ones read TODO', (random) {
    final json = genValidConfigJson(random);
    final texts = Map<String, dynamic>.from(json['texts'] as Map);
    final removed = <String>{
      for (final k in kWizardTextKeys)
        if (random.nextBool()) k,
    };
    final sent = Map<String, dynamic>.from(texts)
      ..removeWhere((k, _) => removed.contains(k));
    json['texts'] = sent;

    final r = WizardRoadConfig.parse(jsonEncode(json));
    expect(r.issues, isEmpty);
    final config = r.config!;
    for (final k in kWizardTextKeys) {
      final want = removed.contains(k) ? kWizardTextMissing : texts[k];
      expect(config.texts[k], want);
      expect(WizardRoadTexts.resolve(k, config: config), want);
    }
    for (final e in sent.entries) {
      expect(config.texts[e.key], e.value);
    }
  });
}
