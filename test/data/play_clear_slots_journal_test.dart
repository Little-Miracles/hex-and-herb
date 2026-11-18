import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/slot_config.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the six new picture slots are listed with finale paths', () {
    final cfg = SlotConfig.fromJson(
        jsonDecode(File('assets/data/finale_slots.json').readAsStringSync()));
    for (final s in [
      'mortar',
      'pestle',
      'pouch',
      'flaxseed_oil_bottle',
      'maple_syrup_jar',
      'hand_pointer',
    ]) {
      expect(cfg.pathOf(s), 'assets/images/finale/$s.webp', reason: s);
    }
    expect(cfg.pathOf('mortar'), 'assets/images/finale/mortar.webp');
  });

  test('no picture files were added for the new slots', () {
    for (final s in ['mortar', 'pestle', 'pouch', 'hand_pointer']) {
      expect(File('assets/images/finale/$s.webp').existsSync(), isFalse);
    }
  });

  test('yaga_base announces "Herbal base ready"; other entries unchanged',
      () async {
    SharedPreferences.setMockInitialValues({});
    final j = JournalState();
    await j.load();
    expect(j.loaded, isTrue);
    expect(j.complete('yaga_base'), isTrue);
    final award = j.lastAward.value!;
    expect(award.text, 'Herbal base ready');
    expect(award.points, 10); // 18 Nov: the mortar gives 10, the yarn ball 10
    // The entry itself still reads as before.
    expect(j.entry('yaga_base')!.text, "Find the herbal base at Baba Yaga's");

    expect(j.complete('magician_essence'), isTrue);
    expect(j.lastAward.value!.text, "Find the essence at the Magician's");
    expect(j.complete('guest_vodyanoy'), isTrue);
    expect(j.lastAward.value!.text, 'Task: warm up the Water Spirit');
  });
}
