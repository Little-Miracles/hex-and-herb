// The one place where game events are written into the journal.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/game/hut_life_plan.dart';
import 'package:hex_and_herb/game/journal_state.dart';

import '../helpers/prop_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an event is an entry with its points, written once', () {
    final j = JournalState.fromDefs(const []);
    expect(j.record('a', text: 'thyme', points: 5), isTrue);
    expect(j.score, 5);
    expect(j.entry('a')!.done, isTrue);
    expect(j.entry('a')!.points, 5);
    expect(j.entry('a')!.text, 'thyme');
    expect(j.record('a', text: 'thyme', points: 5), isFalse);
    expect(j.score, 5);
  });

  test('a loss is a negative entry and the score may go below 0', () {
    final j = JournalState.fromDefs(const []);
    j.record('up', text: 'x', points: 1);
    expect(j.record('down', text: 'wormwood', points: -1), isTrue);
    expect(j.score, 0);
    expect(j.entry('down')!.points, -1);
    // Every mistake costs, also at 0 (14 Nov).
    expect(j.record('down2', text: 'yarrow', points: -1), isTrue);
    expect(j.score, -1);
    expect(j.entry('down2')!.points, -1);
  });

  test('a known journal id completes its own entry (yaga_base)', () async {
    SharedPreferences.setMockInitialValues({});
    final j = JournalState();
    await j.load();
    j.open('yaga_base');
    expect(j.record('yaga_base', text: 'carved box', points: 999), isTrue);
    expect(j.score, 10, reason: 'the points come from journal.json');
    expect(j.entry('yaga_base')!.text, 'Find the herbal base at Baba Yaga\'s');
  });

  test('events survive a restart with their text', () async {
    SharedPreferences.setMockInitialValues({});
    final first = JournalState();
    await first.load();
    first.record('yaga_got_thyme', text: 'thyme', points: 5);
    first.record('yaga_wrong_h2', text: 'wormwood', points: -1);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final second = JournalState();
    await second.load();
    expect(second.score, 4);
    expect(second.entry('yaga_got_thyme')!.text, 'thyme');
    expect(second.entry('yaga_wrong_h2')!.points, -1);
  });

  propTest('the score is always the sum of the entries, below 0 too',
      (random) {
    final gen = Gen(random);
    final j = JournalState.fromDefs(const []);
    for (var i = 0; i < gen.intInRange(0, 40); i++) {
      j.record('e${gen.intInRange(0, 15)}',
          text: 't', points: gen.intInRange(-3, 6));
      expect(j.score, j.entries.fold<int>(0, (s, e) => s + e.points));
    }
    expect(j.score, j.entries.fold<int>(0, (s, e) => s + e.points));
  });

  propTest('life pauses stay inside their limits; peeks stay out then in',
      (random) {
    final gen = Gen(random);
    final lo = gen.intInRange(1, 20);
    final hi = lo + gen.intInRange(0, 30);
    final pause = lifePause(random, lo, hi);
    expect(pause.inMilliseconds, greaterThanOrEqualTo(lo * 1000));
    expect(pause.inMilliseconds, lessThanOrEqualTo(hi * 1000));
    final step = nextLifeStep(random, 2);
    if (step.kind == LifeKind.peek) {
      expect(step.peekIndex, inInclusiveRange(0, 1));
    }
    final slide = gen.intInRange(100, 800);
    final stay = gen.intInRange(100, 3000);
    final ms = gen.intInRange(-100, slide * 2 + stay + 100);
    final out = peekOut(ms, slide, stay);
    expect(out, inInclusiveRange(0.0, 1.0));
    if (ms >= slide && ms <= slide + stay) expect(out, 1.0);
    if (ms <= 0 || ms >= slide * 2 + stay) expect(out, 0.0);
  });
}
