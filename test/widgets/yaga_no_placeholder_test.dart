// Repository checks for the yaga-road feature (requirements 1.4, 1.5,
// 14.4, 14.5). Reads project files with dart:io.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _textExtensions = <String>{
  '.dart', '.json', '.md', '.yaml', '.yml', '.txt', '.html', '.js', '.css',
};

/// Files allowed to hold Cyrillic: the language picker shows the native
/// names (endonyms) of Ukrainian and Bulgarian. They are not Russian.
const _cyrillicAllowList = <String>{'lib/data/languages.dart'};

List<File> _textFiles(String dir) {
  final root = Directory(dir);
  if (!root.existsSync()) return <File>[];
  return root
      .listSync(recursive: true, followLinks: false)
      .whereType<File>()
      .where((f) {
    final p = f.path.toLowerCase();
    final dot = p.lastIndexOf('.');
    return dot >= 0 && _textExtensions.contains(p.substring(dot));
  }).toList();
}

String _read(File f) =>
    utf8.decode(f.readAsBytesSync(), allowMalformed: true);

/// Top-level keys of one pubspec section (two-space indented entries).
Set<String> _sectionKeys(List<String> lines, String section) {
  final keys = <String>{};
  var inside = false;
  for (final line in lines) {
    if (line.trimRight() == '$section:') {
      inside = true;
      continue;
    }
    if (!inside) continue;
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    if (!line.startsWith(' ')) break;
    final m = RegExp(r'^ {2}([A-Za-z0-9_]+):').firstMatch(line);
    if (m != null) keys.add(m.group(1)!);
  }
  return keys;
}

void main() {
  // Built from two parts so this file does not match its own search.
  const forbidden = 'YagaPlaceholder' 'Screen';
  final thisFile = File('test/widgets/yaga_no_placeholder_test.dart')
      .absolute
      .path;

  test('no source file under lib/ or test/ mentions the old placeholder', () {
    final hits = <String>[];
    for (final f in [..._textFiles('lib'), ..._textFiles('test')]) {
      if (f.absolute.path == thisFile) continue;
      if (_read(f).contains(forbidden)) hits.add(f.path);
    }
    expect(hits, isEmpty, reason: 'Files still naming it: $hits');
  });

  group('pubspec.yaml', () {
    final text = _read(File('pubspec.yaml'));
    final lines = const LineSplitter().convert(text);

    test('lists the yaga_road image folder', () {
      expect(
        lines.any((l) => l.trim() == '- assets/images/yaga_road/'),
        isTrue,
      );
    });

    test('keeps the SDK constraint', () {
      expect(text, contains("sdk: '>=3.1.5 <4.0.0'"));
    });

    test('adds no new package', () {
      expect(
        _sectionKeys(lines, 'dependencies'),
        <String>{
          'flutter',
          'google_fonts',
          'shared_preferences',
          'audioplayers',
          'http',
        },
      );
      expect(
        _sectionKeys(lines, 'dev_dependencies'),
        <String>{'flutter_test', 'flutter_lints'},
      );
    });
  });

  test('no Cyrillic characters in lib/, test/, assets/data/, devpost/', () {
    final cyrillic = RegExp(r'[\u0400-\u04FF\u0500-\u052F]');
    final hits = <String>[];
    for (final dir in ['lib', 'test', 'assets/data', 'devpost']) {
      for (final f in _textFiles(dir)) {
        if (_cyrillicAllowList.contains(f.path.replaceAll('\\', '/'))) {
          continue;
        }
        if (cyrillic.hasMatch(_read(f))) hits.add(f.path);
      }
    }
    expect(hits, isEmpty, reason: 'Cyrillic found in: $hits');
  });

  test('allow-listed files contain no Russian-only letters', () {
    // Escapes for e-with-diaeresis, yery and reversed e (both cases), so
    // this file stays free of Cyrillic. The hard sign is not checked: the
    // Bulgarian name for Bulgarian itself uses it.
    final russianOnly = RegExp(r'[\u0401\u0451\u042B\u044B\u042D\u044D]');
    for (final path in _cyrillicAllowList) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: '$path is missing');
      expect(russianOnly.hasMatch(_read(file)), isFalse,
          reason: '$path contains Russian-only letters');
    }
  });
}
