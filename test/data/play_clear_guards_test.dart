import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String _marker = 'TODO: text from author';

/// Collects `file:dotted.path` of every string value equal to the marker.
void _scan(Object? node, String path, List<String> out) {
  if (node is Map) {
    node.forEach((k, v) => _scan(v, '$path.$k', out));
  } else if (node is List) {
    for (var i = 0; i < node.length; i++) {
      _scan(node[i], '$path[$i]', out);
    }
  } else if (node is String && node == _marker) {
    out.add(path);
  }
}

Iterable<File> _files(String dir, bool Function(String) keep) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => keep(f.path));

void main() {
  test('exactly the unsupplied texts hold the marker', () {
    final found = <String>[];
    for (final f in _files('assets/data', (p) => p.endsWith('.json'))) {
      _scan(jsonDecode(f.readAsStringSync()), f.path.split('/').last, found);
    }
    expect(found.toSet(), {
      // Baba Yaga repeat lines and the screen reader labels of the strip.
      'yaga_kitchen.json.texts.idle_herbHunt',
      'yaga_kitchen.json.texts.idle_mortar',
      'yaga_kitchen.json.texts.idle_done',
      'yaga_kitchen.json.texts.slot_label_thyme',
      'yaga_kitchen.json.texts.slot_label_marjoram',
      'yaga_kitchen.json.texts.slot_label_rosemary',
      // Wizard repeat lines.
      'finale_lab.json.texts.idle_table',
      'finale_lab.json.texts.idle_telescope',
      'finale_lab.json.texts.idle_done',
      // Brew repeat line.
      'finale_quest.json.quests.vodyanoy.texts.idle_brew',
    });
    expect(found.length, found.toSet().length);
  });

  test('no Cyrillic in lib, assets/data, test and .kiro', () {
    final cyrillic = RegExp(r'[\u0400-\u04FF]');
    // The language picker shows two names in their own script on purpose
    // (academy-and-translator spec); nothing else may contain Cyrillic.
    const allowed = [
      'lib/data/languages.dart',
      '.kiro/specs/academy-and-translator/',
    ];
    for (final dir in ['lib', 'assets/data', 'test', '.kiro']) {
      for (final f in _files(
          dir,
          (p) =>
              RegExp(r'\.(dart|json|md|yaml)$').hasMatch(p) &&
              !allowed.any(p.contains))) {
        expect(cyrillic.hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
      }
    }
  });

  test('pure game logic imports no widget library', () {
    const files = [
      'lib/game/hut_steps.dart',
      'lib/game/mortar_game.dart',
      'lib/game/idle_hint.dart',
      'lib/game/tap_carry.dart',
      'lib/game/goal_line.dart',
      'lib/game/finale/lab_steps.dart',
    ];
    final banned = RegExp(
        r'''import\s+['"]package:flutter/(material|widgets|painting)\.dart['"]''');
    for (final f in files) {
      expect(banned.hasMatch(File(f).readAsStringSync()), isFalse, reason: f);
    }
  });

  test('pubspec lists the finale picture folder', () {
    expect(File('pubspec.yaml').readAsStringSync(),
        contains('    - assets/images/finale/'));
  });
}
