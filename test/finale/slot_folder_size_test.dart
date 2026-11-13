import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no picture in assets/images/finale/ is over 150 KB', () {
    final dir = Directory('assets/images/finale');
    expect(dir.existsSync(), isTrue);
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      expect(f.lengthSync(), lessThanOrEqualTo(150 * 1024), reason: f.path);
    }
  });
}
