// The end of the demo (1 Dec): the vault of the first run, the replay flag,
// and the rule that a replay never lets a card be taken.
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/demo_done.dart';
import 'package:hex_and_herb/data/progress_reset.dart';
import 'package:hex_and_herb/data/replay_mode.dart';
import 'package:hex_and_herb/game/academy_cards.dart';
import 'package:hex_and_herb/game/star_bank.dart';
import 'package:hex_and_herb/game/treasure_vault.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _ids = ['crossroads', 'dragon', 'mage', 'yaga'];
final _cards = [
  for (final id in _ids)
    AcademyCardDef(id: id, image: 'assets/$id.webp', price: 100)
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('the vault', () {
    test('is empty before the first last scene', () async {
      expect(await TreasureVault.load(), isEmpty);
    });

    test('is filled once, the second fill changes nothing', () async {
      expect(await TreasureVault.fillOnce({'dragon', 'mage'}), isTrue);
      expect(await TreasureVault.load(), {'dragon', 'mage'});
      expect(await TreasureVault.fillOnce({'yaga'}), isFalse);
      expect(await TreasureVault.load(), {'dragon', 'mage'});
    });

    test('an empty first run counts as written: a later run cannot fill it',
        () async {
      expect(await TreasureVault.fillOnce({}), isTrue);
      expect(await TreasureVault.fillOnce({'yaga'}), isFalse);
      expect(await TreasureVault.load(), isEmpty);
    });

    test('is kept by resetAll() and by "Leave without saving"', () async {
      await TreasureVault.fillOnce({'dragon'});
      await DemoDone.mark();
      await ReplayMode.set(true);
      await StarBank.instance.keep(42);
      await resetAll();
      expect(await TreasureVault.load(), {'dragon'});
      expect(await DemoDone.isDone(), isTrue);
      expect(await ReplayMode.isOn(), isTrue);
      // The exit door resets the saved progress only.
      await resetSavedProgress();
      expect(await TreasureVault.load(), {'dragon'});
    });
  });

  group('the shop rule', () {
    test('a closed shop says no to every card, whatever the stars', () {
      for (final c in _cards) {
        expect(canTakeCard(c, {}, 100000, shopClosed: true), isFalse);
        expect(canTakeCard(c, {}, 100000), isTrue);
      }
    });

    test('property: for any vault and any stars a replay takes nothing and '
        'never changes the vault', () async {
      final random = Random(1201);
      for (var run = 0; run < 150; run++) {
        final vault = {
          for (final id in _ids)
            if (random.nextBool()) id
        };
        final stars = random.nextInt(1000) - 100;
        SharedPreferences.setMockInitialValues({});
        await TreasureVault.fillOnce(vault);
        await ReplayMode.set(true);
        // The replay starts clean: progress reset, carried stars 0.
        await resetAll();
        await StarBank.instance.keep(0);
        expect(await StarBank.instance.load(), 0);
        final taken = <String>{}; // a replay starts with no card taken
        for (final c in _cards) {
          expect(canTakeCard(c, taken, stars, shopClosed: true), isFalse);
        }
        // The last scene of the replay tries to fill the vault again.
        await TreasureVault.fillOnce(taken);
        expect(await TreasureVault.load(), vault);
      }
    });
  });

  test('the replay flag survives resetAll()', () async {
    await ReplayMode.set(true);
    await resetAll();
    expect(await ReplayMode.isOn(), isTrue);
  });
}
