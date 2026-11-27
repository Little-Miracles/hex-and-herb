// Spec the-end, 27 Nov: the manuscript is typed word by word from the lines
// in the player's language. Pure rules of `TheEndConfig`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/the_end_config.dart';

import '../helpers/prop_test.dart';

const _words = ['Il', 'était', 'une', 'fois,', '—', 'and', 'so…', 'on!', 'Ä'];

String _line(Gen g) {
  final n = g.intInRange(0, 8);
  final sep = [' ', '  ', ' ', '\t'];
  return List.generate(n, (_) => g.pick(_words)).join(g.pick(sep));
}

void main() {
  // Every prefix the typewriter shows is the start of the line itself, so the
  // translated spaces and punctuation are kept; the last prefix is the line.
  propTest('wordEnds cut a line only after whole words', (random) {
    final line = _line(Gen(random));
    final ends = TheEndConfig.wordEnds(line);
    expect(ends.length, RegExp(r'\S+').allMatches(line).length);
    var last = 0;
    for (final e in ends) {
      expect(e, greaterThan(last));
      final shown = line.substring(0, e);
      expect(line.startsWith(shown), isTrue);
      expect(shown.endsWith(' '), isFalse);
      last = e;
    }
    if (ends.isNotEmpty) expect(line.substring(0, ends.last), line.trimRight());
  }, iterations: 200);

  propTest('line ends grow, and the whole writing ends with the last line',
      (random) {
    final g = Gen(random);
    final cfg = TheEndConfig.parse(
        File('assets/data/the_end.json').readAsStringSync());
    final lines = List.generate(g.intInRange(1, 6), (_) => _line(g));
    var prev = -1;
    for (var i = 0; i < lines.length; i++) {
      final end = cfg.lineEndMs(lines, i);
      expect(end, greaterThanOrEqualTo(prev));
      final n = TheEndConfig.wordEnds(lines[i]).length;
      final own = (n > 0 ? n - 1 : 0) * cfg.word.inMilliseconds;
      final gap = i == 0
          ? 0
          : cfg.word.inMilliseconds + cfg.linePause.inMilliseconds;
      expect(end - (i == 0 ? 0 : cfg.lineEndMs(lines, i - 1)), own + gap);
      prev = end;
    }
    expect(cfg.writingFor(lines).inMilliseconds,
        cfg.lineEndMs(lines, lines.length - 1));
  }, iterations: 200);
}
