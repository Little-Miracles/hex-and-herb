// wizard-lab-play on screen: no table strip, the things lie in the room and a
// finger tap takes one; the twin jar explodes and leaves the Wizard sooty; the
// telescope shows its timer and the goal line steps aside for its hint.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/widgets/play/task_note.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/finale/lab_game.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/widgets/finale/telescope_view.dart';
import 'package:hex_and_herb/widgets/play/lab_spots.dart';
import 'package:hex_and_herb/widgets/play/table_panel.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);

LabConfig _cfg() => LabConfig.fromJson(Map<String, dynamic>.from(
    jsonDecode(File('assets/data/finale_lab.json').readAsStringSync()) as Map));

class _Lab {
  _Lab(this.cfg, this.ledger, this.game, this.progress);
  final LabConfig cfg;
  final MemoryKitchenLedger ledger;
  final LabGame game;
  final FinaleProgress progress;
}

Future<_Lab> _pump(WidgetTester tester,
    {bool atTelescope = false, FinaleProgress? progress}) async {
  final rig = await makeWizardRig(tester, _laptop);
  final cfg = _cfg();
  final ledger = MemoryKitchenLedger(20);
  final game = LabGame(cfg, ledger, RecipeStore.forTesting());
  final p = progress ?? FinaleProgress.forTesting();
  game.restore(p.lab);
  if (atTelescope) {
    game.restore(
        {'found': cfg.required, 'penalised': <String>[], 'vial': false});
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
            collected: false,
            gather: false),
      ]),
      progress: p,
    ),
    rig,
  ));
  await tester.pump(const Duration(milliseconds: 16));
  return _Lab(cfg, ledger, game, p);
}

Finder _spots() => find.byKey(LabSpots.layerKey);
Finder _spot(String id) => find.byKey(LabSpots.spotKey(id));

Future<void> _toRoom(WidgetTester tester) async {
  await readLabBook(tester);
  await tapThroughUntil(tester, () => _spots().evaluate().isNotEmpty);
  await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
  await pumpFor(tester, 1800, step: 100); // the glide ends
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('no TablePanel; a finger tap on a spot in view takes it',
      (tester) async {
    final lab = await _pump(tester);
    await _toRoom(tester);
    expect(find.byType(TablePanel), findsNothing);
    expect(find.byKey(const Key('lab_table')), findsNothing);
    // Every thing of the file lies in the room.
    for (final item in lab.cfg.items) {
      expect(_spot(item.id), findsOneWidget, reason: item.id);
    }
    // Drag the view until a needed thing is on screen, then tap it.
    String? picked;
    for (var i = 0; i < 12 && picked == null; i++) {
      for (final id in lab.cfg.required) {
        final r = tester.getRect(_spot(id));
        if (r.left >= 0 && r.right <= _laptop.width && r.top > 120) {
          picked = id;
          break;
        }
      }
      if (picked == null) {
        await tester.dragFrom(const Offset(640, 760), const Offset(-150, 0));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
    expect(picked, isNotNull, reason: 'some needed thing comes into view');
    await tester.tap(_spot(picked!));
    await tester.pump(const Duration(milliseconds: 50));
    expect(lab.game.found, {picked});
    expect(lab.ledger.events.single.points, 5);
    await pumpFor(tester, 1000, step: 50);
    expect(_spot(picked), findsNothing, reason: 'its spot stays empty');
    await leaveWizard(tester);
  });

  // 24 Nov: the things are pictures that fill their spot exactly (a 44 px
  // box would cover the neighbours in the bowl and the rows).
  testWidgets('spots move with the picture and keep their size',
      (tester) async {
    final lab = await _pump(tester);
    await _toRoom(tester);
    final before = tester.getRect(_spot('lemon'));
    expect(before.width, greaterThan(0));
    await tester.dragFrom(const Offset(640, 760), const Offset(-200, 0));
    await tester.pump(const Duration(milliseconds: 50));
    final after = tester.getRect(_spot('lemon'));
    expect(after.left, lessThan(before.left));
    expect(after.width, closeTo(before.width, 0.01));
    expect(lab.ledger.events, isEmpty);
    await leaveWizard(tester);
  });

  testWidgets('the twin jar explodes once: -3, sooty Wizard, his line, saved',
      (tester) async {
    final lab = await _pump(tester);
    await _toRoom(tester);
    expect(find.byKey(const Key('lab_wizard_sprite')), findsOneWidget);
    tester.widget<GestureDetector>(_spot('honey_twin')).onTap!();
    await tester.pump(const Duration(milliseconds: 100));
    expect(lab.ledger.events.single.id, 'lab_wrong_honey_twin');
    expect(lab.ledger.events.single.points, -3);
    // The first blast: he reads a smoking book (24 Nov frames).
    expect(find.byKey(const Key('lab_wizard_sooty_read')), findsOneWidget);
    expect(_spot('honey_twin'), findsNothing, reason: 'the jar is gone');
    await pumpFor(tester, 1200, step: 50);
    expect(bubbleEntries(tester).map((e) => e.text), [lab.cfg.explosion.first]);
    expect(lab.progress.lab?['sooty'], isTrue);
    await pumpFor(tester, 2000, step: 100);
    expect(find.byKey(const Key('lab_wizard_sooty_read')), findsOneWidget,
        reason: 'the reading clip loops there and back');
    await leaveWizard(tester);
  });

  testWidgets('a revisit in the same run shows the Wizard sooty',
      (tester) async {
    final progress = FinaleProgress.forTesting()
      ..saveLab({
        'found': <String>[],
        'penalised': ['honey_twin'],
        'vial': false,
        'sooty': true,
        'step': 'table',
        'greeted': true,
      });
    await _pump(tester, progress: progress);
    await pumpFor(tester, 800, step: 50);
    expect(find.byKey(const Key('lab_wizard_sooty')), findsOneWidget);
    await leaveWizard(tester);
  });

  testWidgets('the telescope: timer ring, only its hint at the top',
      (tester) async {
    await _pump(tester, atTelescope: true);
    await tapThroughUntil(
        tester,
        () =>
            find.byKey(const Key('lab_telescope_glow')).evaluate().isNotEmpty);
    await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
    expect(find.byType(TaskNote), findsOneWidget);
    await tester.tap(find.byKey(const Key('lab_telescope_zone')),
        warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(TelescopeView), findsOneWidget);
    expect(find.byKey(TelescopeView.timerKey), findsOneWidget);
    expect(find.byKey(TelescopeView.hintKey), findsOneWidget);
    expect(find.byType(TaskNote), findsNothing);
    expect(find.byKey(TelescopeView.arrowsKey), findsNothing);
    await tester.tap(find.byKey(TelescopeView.closeKey));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(TaskNote), findsOneWidget);
    await leaveWizard(tester);
  });
}
