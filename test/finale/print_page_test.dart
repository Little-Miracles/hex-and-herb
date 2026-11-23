// The printable page: order, content, escaping, no buttons, scripts or
// outside addresses; the stub service says "not available".
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/widgets/finale/print_page.dart';
import 'package:hex_and_herb/widgets/finale/print_service.dart';
import 'package:hex_and_herb/widgets/finale/recipes_tab.dart';

import 'recipe_card_test.dart' show kExpectedCard;

String _page({List<PrintEntry>? entries, int score = 55}) => buildPrintHtml(
      cardParagraphs: splitCardParagraphs(kExpectedCard),
      entries: entries ??
          const [
            PrintEntry(
                text: 'Herb found: Thyme',
                points: 5,
                done: true,
                penalty: false),
            PrintEntry(
                text: 'Not this one: Dill',
                points: -1,
                done: true,
                penalty: true),
            PrintEntry(
                text: 'Open task', points: 0, done: false, penalty: false),
          ],
      scoreLabel: 'Score',
      score: score,
    );

void main() {
  test('the recipe comes first, then the entries, then the score', () {
    final html = _page();
    final recipe = html.indexOf("Vodyanoy&#39;s Morning Elixir");
    final tip = html.indexOf('Tip: keep rosemary');
    final first = html.indexOf('Herb found: Thyme');
    final second = html.indexOf('Not this one: Dill');
    final third = html.indexOf('Open task');
    final score = html.indexOf('Score: 55');
    expect(recipe, greaterThan(-1));
    expect(recipe, lessThan(tip));
    expect(tip, lessThan(first));
    expect(first, lessThan(second));
    expect(second, lessThan(third));
    expect(third, lessThan(score));
  });

  test('light page, dark text, no buttons, scripts or outside addresses', () {
    final html = _page();
    expect(html, contains('background:#ffffff'));
    expect(html, contains('color:#1b1b1b'));
    expect(html, isNot(contains('<button')));
    expect(html, isNot(contains('<script')));
    expect(html, isNot(contains('http')));
  });

  test('special characters are escaped; recipe symbols stay as written', () {
    final html = _page(entries: const [
      PrintEntry(
          text: '<b>"A" & \'B\'</b>', points: 0, done: true, penalty: false),
    ]);
    expect(
        html, contains('&lt;b&gt;&quot;A&quot; &amp; &#39;B&#39;&lt;/b&gt;'));
    expect(html, isNot(contains('<b>')));
    for (final ch in ['\u00BD', '\u00B7', '\u2013', '\u2014']) {
      expect(html, contains(ch));
    }
  });

  test('entries show points and the right marker', () {
    final html = _page();
    expect(html, contains('+5'));
    expect(html, contains('\u22121'));
    expect(html, contains('\u2714'));
  });

  test('the stub print service reports that printing is not available',
      () async {
    expect(await PrintService.print('<p>x</p>'), isFalse);
  });
}
