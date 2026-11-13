/// One journal line on the printed page.
class PrintEntry {
  const PrintEntry({
    required this.text,
    required this.points,
    required this.done,
    required this.penalty,
  });

  final String text;
  final int points;
  final bool done;
  final bool penalty;
}

/// Escapes the characters that matter in HTML text. Other characters (for
/// example the fraction, the dots and the dashes of the recipe) stay as they
/// are.
String escapeHtml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

/// The printable page: the recipe card first, then the Tonight entries in
/// the order of the tab, then the score. A light page with dark text; no
/// buttons, no scripts and no outside addresses, so it prints without
/// internet.
///
/// [cardParagraphs] are the card's paragraphs exactly as shown in the book.
String buildPrintHtml({
  required List<String> cardParagraphs,
  required List<PrintEntry> entries,
  required String scoreLabel,
  required int score,
}) {
  final b = StringBuffer()
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html lang="en">')
    ..writeln('<head>')
    ..writeln('<meta charset="utf-8">')
    ..writeln('<title>${escapeHtml(cardParagraphs.isEmpty ? '' : cardParagraphs.first)}</title>')
    ..writeln('<style>')
    ..writeln('body{background:#ffffff;color:#1b1b1b;'
        'font-family:Georgia,"Times New Roman",serif;'
        'line-height:1.45;margin:24mm 18mm;}')
    ..writeln('h1{font-size:24pt;margin:0 0 12pt;}')
    ..writeln('p{font-size:12pt;margin:0 0 9pt;}')
    ..writeln('ul{list-style:none;padding:0;margin:0 0 12pt;}')
    ..writeln('li{font-size:12pt;margin:0 0 5pt;}')
    ..writeln('.mark{display:inline-block;width:1.6em;}')
    ..writeln('.score{font-size:14pt;font-weight:bold;margin-top:12pt;}')
    ..writeln('@media print{body{margin:0;}}')
    ..writeln('</style>')
    ..writeln('</head>')
    ..writeln('<body>');
  for (var i = 0; i < cardParagraphs.length; i++) {
    final text = escapeHtml(cardParagraphs[i]);
    b.writeln(i == 0 ? '<h1>$text</h1>' : '<p>$text</p>');
  }
  b.writeln('<ul>');
  for (final e in entries) {
    final mark = e.penalty ? '\u2212' : (e.done ? '\u2714' : '\u25CB');
    final points = e.points == 0
        ? ''
        : (e.points > 0 ? ' +${e.points}' : ' \u2212${-e.points}');
    b.writeln('<li><span class="mark">$mark</span>'
        '${escapeHtml(e.text)}$points</li>');
  }
  b
    ..writeln('</ul>')
    ..writeln('<p class="score">${escapeHtml(scoreLabel)}: $score</p>')
    ..writeln('</body>')
    ..writeln('</html>');
  return b.toString();
}
