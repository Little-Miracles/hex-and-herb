import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Rect, Offset;
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/data/slot_config.dart';

String _read(String path) => File(path).readAsStringSync();
Map<String, dynamic> _json(String path) =>
    jsonDecode(_read(path)) as Map<String, dynamic>;

const _newFiles = [
  'assets/data/finale_lab.json',
  'assets/data/finale_brew.json',
  'assets/data/finale_quest.json',
  'assets/data/finale_slots.json',
  'assets/data/recipes.json',
];

void main() {
  late LabConfig lab;
  late BrewConfig brew;
  late QuestDef quest;

  setUpAll(() {
    lab = LabConfig.fromJson(_json('assets/data/finale_lab.json'));
    brew = BrewConfig.fromJson(_json('assets/data/finale_brew.json')['vodyanoy']
        as Map<String, dynamic>);
    quest = QuestDef.fromJson(
        'vodyanoy',
        (_json('assets/data/finale_quest.json')['quests'] as Map)['vodyanoy']
            as Map<String, dynamic>);
  });

  test('lab texts are the author texts, word for word', () {
    expect(lab.text('wrong_olive_oil'),
        'Olive oil?! We are brewing starlight, apprentice, not tossing a salad!');
    expect(lab.text('wrong_lime'),
        "Too green, too cheeky! That's a lime — it belongs in a pirate's mug, not my cauldron!");
    expect(lab.text('wrong_maple_syrup'),
        'Maple syrup? Lovely on pancakes, a disaster for the planets!');
    expect(lab.text('wrong_pear'),
        'Yellow, I grant you. But a pear is no lemon, apprentice.');
    expect(lab.text('wrong_jam'),
        "Cherry jam! Sweet, but red as a dragon's nose — not honey.");
    expect(lab.text('wrong_potion_brown'),
        'That is my cough syrup. Brown, yes — oil, no.');
    expect(lab.text('starlight'), 'Starlight caught — well done, apprentice!');
    expect(lab.text('vial_label'), 'Vial of starlight');
  });

  test('item names are the author names', () {
    // 25 pictures in three groups (24 Nov): fruit on the middle table, honey
    // jars on the left table, bottles on the mantel.
    expect(lab.items.map((i) => i.name).toList(), [
      'Grapes',
      'Pear',
      'Lemon',
      'Orange',
      'Mandarin',
      'Bananas',
      'Apple',
      'Lime',
      'Maple syrup',
      'Honey?',
      'Cherry jam',
      'Honey',
      'Pollen',
      'Honey?',
      'Maple syrup',
      'Purple potion',
      'Olive oil',
      'Pink potion',
      'Green potion',
      'Brown potion',
      'Teal potion',
      'Blue potion',
      'Red potion',
      'Flaxseed oil',
      'Sky-blue potion',
    ]);
    // Two skull traps among the honey jars.
    expect(lab.items.where((i) => i.trap).map((i) => i.id).toList(),
        ['honey_skull', 'honey_twin']);
    expect(lab.required, ['lemon', 'flaxseed_oil', 'honey']);
    // The twin jar has no remark: it explodes and the Wizard says one of
    // the `explosion` lines instead.
    for (final i in lab.items.where((i) => !i.correct && !i.trap)) {
      expect(lab.texts.containsKey(i.lineKey), isTrue, reason: i.id);
    }
    expect(lab.explosion, isNotEmpty);
  });

  test('brew, give and quest texts are the author texts', () {
    expect(brew.text('arrive_greet'),
        'Both halves! I can smell the herbs and see the starlight. Show us what you brought.');
    expect(brew.text('arrive_ask'),
        'I gathered everything I was given. Please help me brew the elixir for the Water Spirit — and let the recipe go into the book.');
    expect(brew.text('task_title'), 'Task');
    expect(brew.text('start_dragon'),
        'And the warm water is mine. Warm, not boiling — this is a morning drink, not a soup!');
    expect(brew.text('too_hot'), 'Too hot! Aloe does not like boiling.');
    expect(brew.text('warm_done'), 'Just warm. Like a summer morning.');
    expect(brew.text('elixir_ready'),
        'By root, warm breath and starlight — the elixir is ready.');
    expect(brew.text('warm_text'), 'The water is warm');
    expect(brew.text('elixir_text'), 'The elixir is ready');
    expect(brew.text('print_button'), 'Print / Save as PDF');
    expect(brew.text('print_unavailable'),
        'Printing is not available here. Open the game in a web browser to save your book.');
    expect(brew.text('play_again'), 'Play again');
    expect(brew.giveText('elixir_first'),
        'Brrr… the old book says — a spoon of oil first. Turmeric loves a little fat.');
    expect(brew.giveText('thanks'),
        'Warm again! I feel the river in me. Thank you, student — your book has earned its page.');
    expect(brew.giveText('dawn'), 'Dawn is coming, student. Open your book.');
    expect(quest.text('need_magician'),
        "You have Baba Yaga's herbs. The Wizard still owes you his starlight.");
    expect(quest.text('need_herbs'),
        "Starlight, yes — but the herbs are still at Baba Yaga's.");
    expect(quest.text('need_both'),
        'The recipe needs two halves: herbs from Baba Yaga and starlight from the Wizard.');
    expect(quest.text('goal_ticks'),
        "Bring ☐ Baba Yaga's herbs and ☐ the Wizard's starlight.");
    expect(quest.text('idle_brew'), 'TODO: text from author');
    expect(brew.text('goal_warm'),
        'Tap the Dragon: a short tap is ·, a long press is —. Repeat his pattern.');
    expect(brew.text('goal_water'),
        "Bring the Water Spirit's bottle to the cauldron, then turn it along the ring.");
    expect(brew.text('goal_herbs'),
        "Bring Baba Yaga's pot to the cauldron, then turn it along the ring.");
    expect(brew.text('goal_stir'), 'Stir: draw three circles.');
    expect(brew.text('goal_starlight'),
        "Tap the Wizard's pouch. Put the lemon, the honey and the starlight into the cauldron.");
    expect(brew.text('goal_give'),
        'Give Vodyanoy the spoon of oil first, then the elixir.');
    expect(quest.text('back_with_essence'),
        'Starlight in a bottle! Now let us see what the old book says.');
  });

  test('gauge numbers match the design', () {
    final g = brew.gauge;
    expect([g.max, g.greenLo, g.greenHi, g.redLo, g.redHi],
        [100, 40, 60, 85, 100]);
    expect([g.risePerSec, g.fallPerSec, g.resetTo], [25, 10, 50]);
    expect(brew.rhythm.patterns, ['...', '---', '...---...']);
    expect(brew.rhythm.longMs, 300);
    expect(brew.stirsNeeded, 3);
    expect(brew.minStirDegrees, 330);
    expect(brew.pointsWarm, 10);
    expect(brew.pointsElixir, 10);
    expect(brew.layouts.length, SceneLayout.values.length);
  });

  test('no Cyrillic in the new data files', () {
    final cyrillic = RegExp(r'[\u0400-\u04FF]');
    for (final f in _newFiles) {
      expect(cyrillic.hasMatch(_read(f)), isFalse, reason: f);
    }
  });

  test('lab picture size matches the real file', () {
    // The webp header stores width and height at fixed offsets (VP8 lossy).
    final bytes = File('assets/images/wizard_road/wizard_lab_inside.webp')
        .readAsBytesSync();
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
    final w = (bytes[26] | (bytes[27] << 8)) & 0x3FFF;
    final h = (bytes[28] | (bytes[29] << 8)) & 0x3FFF;
    expect(lab.picture.width, w.toDouble());
    expect(lab.picture.height, h.toDouble());
  });

  test('room rectangles are inside the picture and do not overlap', () {
    final pic = Offset.zero & lab.picture;
    bool inside(Rect r) =>
        r.left >= 0 &&
        r.top >= 0 &&
        r.right <= pic.right &&
        r.bottom <= pic.bottom;
    expect(lab.items.length, 25);
    final all = <String, dynamic>{
      'telescope': lab.telescopeRect,
      // The hidden things never touch each other or the telescope.
      for (final i in lab.items) i.id: i.spot,
    };
    for (final i in lab.items) {
      expect(inside(i.spot), isTrue, reason: i.id);
      expect(i.spot.width, greaterThan(0), reason: i.id);
    }
    for (final e in [lab.telescopeRect, lab.telescopeGlow, lab.doorRect]) {
      expect(inside(e), isTrue);
    }
    // Since 24 Nov the things are pictures packed in a bowl or a row: things
    // of the same group may touch, but never another group, the telescope
    // or the door.
    String groupOf(String key) {
      for (final i in lab.items) {
        if (i.id == key) return i.group;
      }
      return key;
    }

    final keys = all.keys.toList();
    for (var a = 0; a < keys.length; a++) {
      for (var b = a + 1; b < keys.length; b++) {
        if (groupOf(keys[a]) == groupOf(keys[b])) continue;
        expect(all[keys[a]].overlaps(all[keys[b]]), isFalse,
            reason: '${keys[a]} / ${keys[b]}');
      }
    }
  });

  test('the door is at least 44x44 px on a 1280x800 screen', () {
    // Cover scale of the lab picture on 1280x800.
    final scale = math.max(1280 / lab.picture.width, 800 / lab.picture.height);
    for (final i in [
      MapEntry('door', lab.doorRect),
    ]) {
      expect(i.value.width * scale, greaterThanOrEqualTo(44), reason: i.key);
      expect(i.value.height * scale, greaterThanOrEqualTo(44), reason: i.key);
    }
  });

  test('quest ids exist in journal, recipes and artifacts data', () {
    final journal = (_json('assets/data/journal.json')['entries'] as List)
        .map((e) => (e as Map)['id'])
        .toSet();
    final recipes = (_json('assets/data/recipes.json')['recipes'] as List)
        .map((e) => (e as Map)['id'])
        .toSet();
    final artifacts = <Object?>{};
    for (final c in _json('assets/data/artifacts.json')['containers'] as List) {
      for (final i in (c as Map)['items'] as List) {
        artifacts.add((i as Map)['id']);
      }
    }
    expect(recipes, contains(quest.recipe));
    expect(journal, contains(quest.task));
    for (final n in quest.needs) {
      expect(journal, contains(n.task));
    }
    // Satchel cards are added to artifacts.json by later tasks (6.5 and the
    // brew); until then they may be missing, but never misspelled.
    const pending = {
      'herbal_base',
      'magician_part',
      'elixir',
      'flaxseed_oil_spoon',
    };
    for (final id in [
      ...quest.needs.map((n) => n.id),
      quest.firstGive,
      quest.thenGive,
    ]) {
      expect(artifacts.contains(id) || pending.contains(id), isTrue,
          reason: id);
    }
  });

  test('recipe ingredients of the lab exist in recipes.json', () {
    final recipe =
        (_json('assets/data/recipes.json')['recipes'] as List).first as Map;
    final ids = <Object?>{};
    for (final g in recipe['groups'] as List) {
      for (final i in (g as Map)['ingredients'] as List) {
        ids.add((i as Map)['id']);
      }
    }
    expect(ids.containsAll(lab.required), isTrue);
  });

  test('slot config lists the seven slots; tolerant parsing', () {
    final cfg = SlotConfig.fromJson(_json('assets/data/finale_slots.json'));
    for (final s in [
      'cauldron',
      'vial',
      'spoon',
      'elixir_glass',
      'telescope_view',
      'gauge',
      'seal'
    ]) {
      expect(cfg.pathOf(s), isNotNull, reason: s);
    }
    expect(cfg.pathOf('cauldron'), 'assets/images/crossroads/cauldron.webp');
    expect(cfg.pathOf('nope'), isNull);
    expect(SlotConfig.fromJson('garbage').paths, isEmpty);
    expect(
        SlotConfig.fromJson({
          'slots': {
            'a': {'path': ''}
          }
        }).pathOf('a'),
        isNull);
  });

  test('broken input falls back to safe defaults', () {
    final l = LabConfig.fromJson({});
    expect(l.items, isEmpty);
    expect(l.text('table_ask'), 'TODO: text from author');
    final b = BrewConfig.fromJson({});
    expect(b.rhythm.patterns, ['...', '---', '...---...']);
    expect(b.layouts.length, 4);
  });
}
