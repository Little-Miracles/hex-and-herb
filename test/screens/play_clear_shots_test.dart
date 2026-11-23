// Screenshot script of the play-clear feature. It writes 22 PNGs (11 views at
// 1280x800 and 390x844) into build/play_clear_shots/. It only runs when the
// environment variable PLAY_CLEAR_SHOTS is set, so the normal test run stays
// fast and writes nothing:
//
//   PLAY_CLEAR_SHOTS=1 flutter test test/screens/play_clear_shots_test.dart
//
// Web fonts cannot be downloaded in tests, so text is drawn with the test
// fallback font; the shape and the position of the text are right, the glyphs
// differ from the real app.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/data/play_clear_config.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/data/yaga_kitchen_config.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/finale/lab_game.dart';
import 'package:hex_and_herb/game/hut_hit.dart';
import 'package:hex_and_herb/game/hut_steps.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/screens/yaga_hut_screen.dart';
import 'package:hex_and_herb/widgets/book_overlay.dart';
import 'package:hex_and_herb/widgets/finale/brew_layer.dart';
import 'package:hex_and_herb/widgets/play/herbarium_page.dart';
import 'package:hex_and_herb/widgets/play/item_strip.dart';
import 'package:hex_and_herb/widgets/play/task_note.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/quiet_fonts.dart';
import '../helpers/road_rig.dart' show prepareRoad;
import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);
const Size _phone = Size(390, 844);
const Map<String, Size> _sizes = {'1280x800': _laptop, '390x844': _phone};

final bool _enabled = Platform.environment['PLAY_CLEAR_SHOTS'] != null;
const Key _boundary = Key('shot_boundary');

Map<String, dynamic> _json(String path) =>
    Map<String, dynamic>.from(jsonDecode(File(path).readAsStringSync()) as Map);

/// Lets pictures decode (real time) and the scene move (fake time).
Future<void> _settle(WidgetTester tester, {int rounds = 20}) async {
  for (var i = 0; i < rounds; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _shot(WidgetTester tester, String view, String sizeName) async {
  await _settle(tester, rounds: 6);
  await tester.runAsync(() async {
    final finder = find.byKey(_boundary).evaluate().isNotEmpty
        ? find.byKey(_boundary)
        : find.byKey(kScreenBoundary);
    final boundary = tester.renderObject<RenderRepaintBoundary>(finder.first);
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('build/play_clear_shots')
      ..createSync(recursive: true);
    File('${dir.path}/${view}_$sizeName.png')
        .writeAsBytesSync(Uint8List.view(data!.buffer));
  });
}

// ---------------------------------------------------------------- the hut

class _Hut {
  _Hut(this.kc, this.steps);
  final YagaKitchenConfig kc;
  final HutSteps steps;
}

Future<_Hut> _pumpHut(WidgetTester tester, Size size,
    {bool introSeen = true, void Function(HutSteps)? prepare}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await prepareRoad(tester);
  BookOverlay.resetForTesting();
  final kc = (await tester.runAsync(() => YagaKitchenConfig.load()))!;
  final play = PlayClearConfig.fromJson(_json('assets/data/play_clear.json'));
  final ledger = MemoryKitchenLedger(5);
  final steps = HutSteps(kc.hunt, ledger);
  if (introSeen) steps.markIntroSeen();
  prepare?.call(steps);
  await tester.runAsync(() async {
    await StoryData.instance.load();
    await VoiceService.instance.load();
  });
  final road =
      YagaRoadConfig.fromJson(_json('assets/data/scenes/yaga_road.json'));
  await tester.pumpWidget(RepaintBoundary(
    key: _boundary,
    child: LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(
          home: YagaHutScreen(
              config: road,
              kitchen: kc,
              steps: steps,
              play: play,
              onSound: (_) {}),
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 100));
  return _Hut(kc, steps);
}

void _toMortar(HutSteps s) {
  for (final id in ['thyme', 'marjoram', 'rosemary']) {
    s.tapBundle(id);
  }
}

void _toDone(HutSteps s) {
  _toMortar(s);
  for (var i = 0; i < 10; i++) {
    s.grind();
  }
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

// ------------------------------------------------------- the crossroads

ArtifactsState _satchel(List<String> carried) {
  ArtifactItem item(String id) => ArtifactItem(
      id: id,
      label: id,
      image: 'assets/images/finale/$id.webp',
      collected: carried.contains(id),
      gather: false);
  return ArtifactsState.fromItems([
    item('herbal_base'),
    item('magician_part'),
    item('elixir'),
    item('flaxseed_oil_spoon'),
  ]);
}

Future<void> _crossroads(WidgetTester tester, Size size,
    {List<String> carried = const [],
    FinalePhase phase = FinalePhase.none,
    bool met = true}) async {
  final rig = await makeWizardRig(tester, size);
  final scene = (await tester
      .runAsync(() => SceneDef.load('assets/data/scenes/crossroads.json')))!;
  final journal = JournalState.fromDefs(const [
    JournalEntryDef(id: 'guest_vodyanoy', text: 'Vodyanoy', points: [30]),
  ]);
  if (met) journal.open('guest_vodyanoy');
  final quest = QuestDef.fromJson(
      'vodyanoy',
      Map<String, dynamic>.from(
          (_json('assets/data/finale_quest.json')['quests'] as Map)['vodyanoy']
              as Map));
  final brew = BrewConfig.fromJson(Map<String, dynamic>.from(
      _json('assets/data/finale_brew.json')['vodyanoy'] as Map));
  await tester.pumpWidget(wizardScopes(
    rig,
    MaterialApp(
      home: CrossroadsScreen(
        startUnlocked: true,
        scene: scene,
        frameProbe: (_) async => false,
        quest: quest,
        brewConfig: brew,
        journal: journal,
        satchel: _satchel(carried),
        finaleProgress: FinaleProgress.forTesting()..advance(phase),
      ),
    ),
  ));
  await pumpFor(tester, 500);
}

// ----------------------------------------------------------- the laboratory

enum _At { table, telescope, done }

Future<void> _lab(WidgetTester tester, Size size, _At at) async {
  final rig = await makeWizardRig(tester, size);
  final cfg = LabConfig.fromJson(_json('assets/data/finale_lab.json'));
  final play = PlayClearConfig.fromJson(_json('assets/data/play_clear.json'));
  final game = LabGame(cfg, MemoryKitchenLedger(), RecipeStore.forTesting());
  if (at != _At.table) {
    game.restore({
      'found': cfg.required,
      'penalised': <String>[],
      'vial': at == _At.done,
    });
  }
  await tester.pumpWidget(wizardApp(
      WizardLabScreen(
        lensClean: true,
        config: rig.cfg,
        random: Random(1),
        labConfig: cfg,
        labGame: game,
        artifacts: ArtifactsState.fromItems([
          ArtifactItem(
              id: 'magician_part',
              label: 'p',
              image: 'p',
              collected: at == _At.done,
              gather: false),
        ]),
        progress: FinaleProgress.forTesting(),
        play: play,
      ),
      rig));
  await tapThroughUntil(
      tester, () => find.byType(TaskNote).evaluate().isNotEmpty);
  await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  for (final e in _sizes.entries) {
    final name = e.key;
    final size = e.value;

    void shotTest(String view, Future<void> Function(WidgetTester) body) =>
        testWidgets(
            '$view $name',
            (tester) => quietFonts(() async {
                  await body(tester);
                }),
            skip: !_enabled);

    shotTest('01_hut_entry', (tester) async {
      await _pumpHut(tester, size, introSeen: false);
      await _settle(tester, rounds: 15);
      await _shot(tester, '01_hut_entry', name);
      await _leave(tester);
    });

    shotTest('01b_entrance_who', (tester) async {
      await _pumpHut(tester, size, introSeen: false);
      await _settle(tester, rounds: 35);
      await _shot(tester, '01b_entrance_who', name);
      await _leave(tester);
    });
    shotTest('01c_entrance_hands', (tester) async {
      await _pumpHut(tester, size, introSeen: false);
      await _settle(tester, rounds: 35);
      bubbleEntries(tester).last.onDone();
      await _settle(tester, rounds: 12);
      await _shot(tester, '01c_entrance_hands', name);
      await _leave(tester);
    });
    shotTest('01d_entrance_book', (tester) async {
      await _pumpHut(tester, size, introSeen: false);
      await _settle(tester, rounds: 35);
      bubbleEntries(tester).last.onDone();
      await _settle(tester, rounds: 12);
      bubbleEntries(tester).last.onDone();
      await _settle(tester, rounds: 12);
      bubbleEntries(tester).last.onDone();
      await _settle(tester, rounds: 10);
      await _shot(tester, '01d_entrance_book', name);
      await _leave(tester);
    });
    shotTest('01e_task_note', (tester) async {
      final hut = await _pumpHut(tester, size, introSeen: false);
      await _settle(tester, rounds: 35);
      for (var i = 0; i < 3; i++) {
        bubbleEntries(tester).last.onDone();
        await _settle(tester, rounds: 12);
      }
      final image = tester.widget<Image>(find.byKey(const Key('hut_picture')));
      final map = PictureMap(
          size, image.alignment.resolve(TextDirection.ltr), hut.kc.picture);
      await tester.tapAt(map.rectToScreen(hut.kc.tableBook).center);
      await _settle(tester, rounds: 10);
      await _shot(tester, '01e_task_note', name);
      await _leave(tester);
    });
    shotTest('02_herb_hunt_cat', (tester) async {
      final hut = await _pumpHut(tester, size);
      await _settle(tester, rounds: 45);
      final image = tester.widget<Image>(find.byKey(const Key('hut_picture')));
      final map = PictureMap(
          size, image.alignment.resolve(TextDirection.ltr), hut.kc.picture);
      final at = map.toScreen(hut.kc.hunt.zone('thyme')!.rect.center);
      final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await g.addPointer(location: Offset.zero);
      await g.moveTo(at);
      await tester.pump(const Duration(milliseconds: 500));
      await _shot(tester, '02_herb_hunt_cat', name);
      await g.removePointer();
      await _leave(tester);
    });

    shotTest('03_mortar', (tester) async {
      await _pumpHut(tester, size, prepare: _toMortar);
      await _settle(tester, rounds: 40);
      await _shot(tester, '03_mortar', name);
      await _leave(tester);
    });

    shotTest('04_hut_done', (tester) async {
      await _pumpHut(tester, size, prepare: _toDone);
      await _settle(tester, rounds: 30);
      await _shot(tester, '04_hut_done', name);
      await _leave(tester);
    });

    shotTest('05_herbarium', (tester) async {
      await _pumpHut(tester, size);
      await _settle(tester, rounds: 10);
      // A later visit: the note is folded, open it first.
      if (find.byKey(TaskNote.tabKey).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(TaskNote.tabKey));
        await _settle(tester, rounds: 6);
      }
      await tester.tap(find.byType(ItemStrip));
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 100));
        if (find.byType(HerbariumPage).evaluate().isNotEmpty) break;
      }
      await _settle(tester, rounds: 15);
      await _shot(tester, '05_herbarium', name);
      tester.takeException();
      await _leave(tester);
    });

    shotTest('06_table_panel', (tester) async {
      await _lab(tester, size, _At.table);
      await _settle(tester, rounds: 15);
      await _shot(tester, '06_table_panel', name);
      await leaveWizard(tester);
    });

    shotTest('07_telescope', (tester) async {
      await _lab(tester, size, _At.telescope);
      await tester.tap(find.byKey(const Key('lab_telescope_zone')),
          warnIfMissed: false);
      await pumpFor(tester, 800);
      await _settle(tester, rounds: 10);
      await _shot(tester, '07_telescope', name);
      await leaveWizard(tester);
    });

    shotTest('08_lab_done', (tester) async {
      await _lab(tester, size, _At.done);
      await _settle(tester, rounds: 15);
      await _shot(tester, '08_lab_done', name);
      await leaveWizard(tester);
    });

    shotTest('09_crossroads_no_part', (tester) async {
      await _crossroads(tester, size);
      await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 12000,
          step: 50);
      await pumpFor(tester, 2500);
      await _shot(tester, '09_crossroads_no_part', name);
      await leaveWizard(tester);
    });

    shotTest('10_crossroads_one_part', (tester) async {
      await _crossroads(tester, size, carried: ['herbal_base']);
      await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 12000,
          step: 50);
      await pumpFor(tester, 2500);
      await _shot(tester, '10_crossroads_one_part', name);
      await leaveWizard(tester);
    });

    shotTest('11_crossroads_brew_start', (tester) async {
      await _crossroads(tester, size,
          carried: ['herbal_base', 'magician_part'],
          phase: FinalePhase.brewStarted);
      await pumpUntil(tester,
          () => find.byKey(BrewLayer.gaugeKey).evaluate().isNotEmpty, 8000);
      await pumpFor(tester, 800);
      await _shot(tester, '11_crossroads_brew_start', name);
      await leaveWizard(tester);
    });
  }
}
