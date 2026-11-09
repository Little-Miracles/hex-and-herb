import 'dart:collection';

import 'package:flutter/painting.dart';

/// Text measuring and paging for speech bubbles. A bubble never cuts text:
/// a long text becomes several pages, split between sentences (at most
/// [kBubbleMaxSentences] short ones per page) or, if one sentence is too long
/// for a page, between words. A page never starts or ends with a blank.

const int kBubbleMaxSentences = 2;

/// Most lines one page may take at the wanted width.
const int kBubbleMaxLines = 5;

/// Splits [text] into sentences. Ends are `. ! ?` followed by a space or the
/// end (closing quotes and brackets stay with their sentence); an ellipsis
/// (`…` or `...`) does not end one. Full-width `。！？` end one at once.
List<String> splitSentences(String text) {
  final t = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.isEmpty) return const [];
  const closers = '"\')]»”’“';
  final out = <String>[];
  var start = 0;
  var i = 0;
  while (i < t.length) {
    final ch = t[i];
    var end = -1;
    if ('。！？'.contains(ch)) {
      end = i + 1;
    } else if ('.!?'.contains(ch) && !(ch == '.' && i > 0 && t[i - 1] == '.')) {
      var j = i + 1;
      while (j < t.length && closers.contains(t[j])) {
        j++;
      }
      if (j >= t.length || t[j] == ' ') end = j;
    }
    if (end > 0) {
      final s = t.substring(start, end).trim();
      if (s.isNotEmpty) out.add(s);
      start = end;
      i = end;
    } else {
      i++;
    }
  }
  final rest = t.substring(start).trim();
  if (rest.isNotEmpty) out.add(rest);
  return out;
}

int _lineCount(String s, TextStyle style, double width, double scale) {
  final tp = TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
    textScaleFactor: scale,
  )..layout(maxWidth: width);
  final n = tp.computeLineMetrics().length;
  tp.dispose();
  return n;
}

/// The height [text] needs at [width] with the real [style].
double measureBubbleText(
    String text, TextStyle style, double width, double scale) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaleFactor: scale,
  )..layout(maxWidth: width);
  final h = tp.height;
  tp.dispose();
  return h;
}

/// The longest start of [sentence] that fits in [maxLines] lines, cut at a
/// space; if even the first word is too long (no spaces in the language, or a
/// very long word), at the last character that fits. Returns (head, rest).
(String, String) _splitToFit(String sentence, TextStyle style, double width,
    double scale, int maxLines) {
  bool fits(String s) => _lineCount(s, style, width, scale) <= maxLines;
  final words = sentence.split(' ');
  var head = '';
  var used = 0;
  for (final w in words) {
    final cand = head.isEmpty ? w : '$head $w';
    if (!fits(cand)) break;
    head = cand;
    used++;
  }
  if (head.isNotEmpty) {
    final rest = words.skip(used).join(' ');
    return (head, rest);
  }
  // A single unbreakable run: cut between characters.
  final runes = sentence.runes.toList();
  var n = 1;
  while (n < runes.length && fits(String.fromCharCodes(runes.take(n + 1)))) {
    n++;
  }
  return (
    String.fromCharCodes(runes.take(n)),
    String.fromCharCodes(runes.skip(n)).trim()
  );
}

/// Splits [text] into pages for a bubble whose text is [width] wide.
/// Every page has at most [maxSentences] sentences and [maxLines] lines;
/// all words of [text] appear once, in order.
List<String> paginateBubble(
  String text,
  TextStyle style,
  double width, {
  double scale = 1.0,
  int maxSentences = kBubbleMaxSentences,
  int maxLines = kBubbleMaxLines,
}) {
  final queue = Queue<String>.of(splitSentences(text));
  if (queue.isEmpty) return const [''];
  final pages = <String>[];
  var current = '';
  var count = 0;
  while (queue.isNotEmpty) {
    final unit = queue.removeFirst();
    if (current.isNotEmpty) {
      final joined = '$current $unit';
      if (count < maxSentences &&
          _lineCount(joined, style, width, scale) <= maxLines) {
        current = joined;
        count++;
        continue;
      }
      pages.add(current);
      current = '';
      count = 0;
    }
    if (_lineCount(unit, style, width, scale) <= maxLines) {
      current = unit;
      count = 1;
    } else {
      final (head, rest) = _splitToFit(unit, style, width, scale, maxLines);
      pages.add(head);
      if (rest.isNotEmpty) queue.addFirst(rest);
    }
  }
  if (current.isNotEmpty) pages.add(current);
  return pages;
}
