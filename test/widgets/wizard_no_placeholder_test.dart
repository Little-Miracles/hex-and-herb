// Task 7.5: repository checks for the Wizard road. Reads files with dart:io.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

List<File> _files(String dir, {List<String> ext = const []}) {
  final d = Directory(dir);
  if (!d.existsSync()) return const [];
  return d
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => ext.isEmpty || ext.any((e) => f.path.endsWith(e)))
      .toList();
}

/// Every string value in a decoded JSON tree.
void _strings(Object? node, List<String> out) {
  if (node is String) {
    out.add(node);
  } else if (node is List) {
    for (final e in node) {
      _strings(e, out);
    }
  } else if (node is Map) {
    for (final e in node.values) {
      _strings(e, out);
    }
  }
}

void main() {
  test('no file under lib/ or test/ names the old placeholder screen', () {
    // Built from parts so this file does not match itself.
    const word = 'Wizard' 'Placeholder' 'Screen';
    final hits = <String>[];
    // Only Dart files: macOS Finder leaves binary .DS_Store files here.
    for (final f in [
      ..._files('lib', ext: ['.dart']),
      ..._files('test', ext: ['.dart'])
    ]) {
      if (f.readAsStringSync().contains(word)) hits.add(f.path);
    }
    expect(hits, isEmpty);
  });

  test('pubspec lists the asset folder, keeps the SDK and adds no package', () {
    final text = File('pubspec.yaml').readAsStringSync();
    expect(text, contains('- assets/images/wizard_road/'));
    expect(text, contains("sdk: '>=3.1.5 <4.0.0'"));
    final lines = text.split('\n');
    final names = <String>[];
    var inDeps = false;
    for (final l in lines) {
      if (RegExp(r'^\S').hasMatch(l)) {
        inDeps = l.startsWith('dependencies:');
        continue;
      }
      final m = RegExp(r'^  ([a-z_]+):').firstMatch(l);
      if (inDeps && m != null) names.add(m.group(1)!);
    }
    expect(
        names..sort(),
        equals([
          'audioplayers',
          'flutter',
          'google_fonts',
          'http',
          'shared_preferences',
        ]));
  });

  test('no Cyrillic in code, tests, data, devpost or this spec', () {
    final cyr = RegExp('[\u0400-\u04FF]');
    final hits = <String>[];
    for (final dir in [
      'lib',
      'test',
      'assets/data',
      'devpost',
      '.kiro/specs/wizard-road',
    ]) {
      for (final f in _files(dir)) {
        // The language picker shows each language in its own script.
        if (f.path == 'lib/data/languages.dart') continue;
        String s;
        try {
          s = f.readAsStringSync();
        } catch (_) {
          continue; // binary file
        }
        if (cyr.hasMatch(s)) hits.add(f.path);
      }
    }
    expect(hits, isEmpty);
  });

  test('the two screens hold no file path or JSON text as a literal', () {
    final json = jsonDecode(
        File('assets/data/scenes/wizard_road.json').readAsStringSync());
    final all = <String>[];
    _strings(json, all);
    // Files only; a frames folder (no extension) is not a file name.
    final paths = all
        .where((s) => s.startsWith('assets/') && s.split('/').last.contains('.'))
        .toSet();
    final texts = <String>{};
    final root = json as Map<String, dynamic>;
    final tl = <String>[];
    _strings(root['texts'], tl);
    _strings(root['helperLines'], tl);
    texts.addAll(tl.where((s) => s.trim().length > 3));
    expect(paths, isNotEmpty);
    expect(texts, isNotEmpty);
    for (final file in [
      'lib/screens/wizard_road_screen.dart',
      'lib/screens/wizard_lab_screen.dart',
    ]) {
      // Comments may quote a text; only code (string literals) counts.
      final src = File(file)
          .readAsLinesSync()
          .map((l) => l.replaceFirst(RegExp(r'//.*$'), ''))
          .join('\n');
      for (final p in paths) {
        expect(src.contains(p), isFalse, reason: '$file holds path $p');
        final base = p.split('/').last;
        expect(src.contains(base), isFalse, reason: '$file holds file $base');
      }
      for (final t in texts) {
        expect(src.contains(t), isFalse, reason: '$file holds text "$t"');
      }
    }
  });
}
