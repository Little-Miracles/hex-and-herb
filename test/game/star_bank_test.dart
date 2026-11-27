// Spec points-balance, part C: the stars left after the cards are carried to
// the next journey, once.
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/progress_reset.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/star_bank.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/prop_test.dart';

/// What the Academy does when a new journey starts (academy_screen.dart,
/// `_onBookFlyCompleted`): the kept stars become one journal line.
Future<void> carryIn(JournalState journal) async {
  final n = await StarBank.instance.load();
  if (n > 0) {
    journal.record(StarBank.entryId,
        text: 'Stars kept from your last journey', points: n);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the kept stars survive Play again (resetAll)', () async {
    await StarBank.instance.keep(78);
    await resetAll();
    expect(await StarBank.instance.load(), 78);
  });

  test('a negative score is kept as 0', () async {
    await StarBank.instance.keep(-12);
    expect(await StarBank.instance.load(), 0);
  });

  test('nothing kept: no journal line', () async {
    final journal = JournalState.instance;
    await journal.reset();
    await carryIn(journal);
    expect(journal.entry(StarBank.entryId), isNull);
  });

  // Any kept amount: a new journey adds it once; Continue (the same journey
  // reopened, the Academy landing again) does not add it a second time.
  propTest('a new journey adds the kept stars once; Continue does not',
      (random) async {
    SharedPreferences.setMockInitialValues({});
    final kept = Gen(random).intInRange(1, 400);
    await StarBank.instance.keep(kept);
    await resetAll();
    final journal = JournalState.instance;
    final start = journal.score;
    await carryIn(journal);
    expect(journal.score, start + kept);
    expect(journal.entry(StarBank.entryId)!.points, kept);
    // Continue: the saved journal is loaded again and the landing runs again.
    await journal.load();
    await carryIn(journal);
    await carryIn(journal);
    expect(journal.score, start + kept);
    expect(
        journal.entries.where((e) => e.def.id == StarBank.entryId).length, 1);
  }, iterations: 20);
}
