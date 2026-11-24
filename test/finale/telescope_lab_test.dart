// The telescope in the laboratory: the glow only after the Wizard's line,
// an early tap ignored, the solve paying 20 once with one satchel card, and
// the rings kept when the view is closed and reopened.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/finale/lab_game.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/widgets/finale/telescope_painters.dart';
import 'package:hex_and_herb/widgets/finale/telescope_view.dart';
import 'package:hex_and_herb/widgets/play/lab_spots.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/quiet_fonts.dart';
import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);

Map<String, dynamic> _json(String path) =>
    Map<String, dynamic>.from(jsonDecode(File(path).readAsStringSync()) as Map);

LabConfig _cfg() => LabConfig.fromJson(_json('assets/data/finale_lab.json'));

/// The real journal entries, in memory.
JournalState _journal() => JournalState.fromDefs([
      for (final e in (_json('assets/data/journal.json')['entries'] as List)
          .cast<Map<String, dynamic>>())
        JournalEntryDef(
          id: e['id'].toString(),
          text: e['text'].toString(),
          doneText: e['done_text']?.toString(),
          points: [for (final p in e['points'] as List) (p as num).toInt()],
        ),
    ]);

class _Lab {
  _Lab(this.cfg, this.game, this.satchel, this.journal, this.progress);
  final LabConfig cfg;
  final LabGame game;
  final ArtifactsState satchel;
  final JournalState journal;
  final FinaleProgress progress;
}

Future<_Lab> _pump(WidgetTester tester, {bool atTelescope = false}) async {
  final rig = await makeWizardRig(tester, _laptop);
  final cfg = _cfg();
  final game = LabGame(cfg, MemoryKitchenLedger(), RecipeStore.forTesting());
  if (atTelescope) {
    game.restore(
        {'found': cfg.required, 'penalised': <String>[], 'vial': false});
  }
  final satchel = ArtifactsState.fromItems([
    ArtifactItem(
        id: 'magician_part',
        label: 'p',
        image: 'p',
        collected: false,
        gather: false),
  ]);
  final journal = _journal();
  final progress = FinaleProgress.forTesting();
  await tester.pumpWidget(wizardApp(
    WizardLabScreen(
      lensClean: true,
      config: rig.cfg,
      random: Random(1),
      labConfig: cfg,
      labGame: game,
      artifacts: satchel,
      progress: progress,
      journal: journal,
    ),
    rig,
  ));
  await tester.pump(const Duration(milliseconds: 16));
  return _Lab(cfg, game, satchel, journal, progress);
}

Finder _glow() => find.byKey(const Key('lab_telescope_glow'));
Finder _zone() => find.byKey(const Key('lab_telescope_zone'));
Finder _view() => find.byType(TelescopeView);

Future<void> _clearBubbles(WidgetTester tester) =>
    tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);

Future<void> _take(WidgetTester tester, String id) async {
  tester.widget<GestureDetector>(find.byKey(LabSpots.spotKey(id))).onTap!();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _openView(WidgetTester tester) async {
  await tester.tap(_zone(), warnIfMissed: false);
  await tester.pump(const Duration(milliseconds: 100));
  expect(_view(), findsOneWidget);
}

/// Drags ring [ring] by [dx] pixels from a point on that ring.
Future<void> _dragRing(WidgetTester tester, int ring, double dx) async {
  final stage = tester.getRect(find.byKey(TelescopeView.stageKey));
  final r = ring == 0 ? 0.33 : 0.39;
  final at = stage.center + Offset(0, -stage.width * r);
  await tester.dragFrom(at, Offset(dx, 0));
  await tester.pump(const Duration(milliseconds: 16));
}

TelescopeRingsPainter _rings(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byKey(TelescopeView.ringsKey)).painter!
        as TelescopeRingsPainter;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'the telescope glows only after the table; an early tap is ignored',
      (tester) async {
    // The wave pictures load on the real clock, where the web fonts of the
    // test fail to load; quietFonts lets only those failures pass.
    await quietFonts(() async {
      final lab = await _pump(tester);
      await readLabBook(tester);
      await tapThroughUntil(
          tester, () => find.byKey(LabSpots.layerKey).evaluate().isNotEmpty);
      await _clearBubbles(tester);
      // While the table is open: no glow, and a tap on the telescope opens
      // nothing.
      expect(_glow(), findsNothing);
      await tester.tap(_zone(), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_view(), findsNothing);
      await _take(tester, 'lemon');
      await _take(tester, 'honey');
      await _take(tester, 'flaxseed_oil');
      expect(lab.game.stage, LabStage.telescope);
      // The third thing closes the table; he waves, says table_ask and only
      // then the telescope glows (24 Nov).
      await tester.pump(const Duration(milliseconds: 1000));
      expect(find.byKey(LabSpots.layerKey), findsNothing);
      await letWaveFramesLoad(tester);
      await tapThroughUntil(tester, () => _glow().evaluate().isNotEmpty);
      await _clearBubbles(tester);
      expect(_glow(), findsOneWidget);
      // A tap opens the close-up within 500 ms.
      await tester.tap(_zone(), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 500));
      expect(_view(), findsOneWidget);
      await leaveWizard(tester);
    });
  });

  testWidgets('solving fills the vial, pays 20 once and gives one card',
      (tester) async {
    final lab = await _pump(tester, atTelescope: true);
    await tapThroughUntil(tester, () => _glow().evaluate().isNotEmpty);
    await _clearBubbles(tester);
    await _openView(tester);
    expect(find.text(lab.cfg.text('vial_label'), findRichText: true),
        findsOneWidget);
    // Start angles 70 and -110; 0.5 degree per pixel.
    await _dragRing(tester, 0, -140);
    await _dragRing(tester, 1, 220);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_rings(tester).inner.abs(), lessThanOrEqualTo(8));
    expect(_rings(tester).outer.abs(), lessThanOrEqualTo(8));
    // Nothing is paid before the vial is full.
    expect(lab.journal.score, 0);
    // The beam and the fill are done in under 3 s; then the vial flies to
    // the satchel (at most 2 s) and the close-up closes when it lands.
    await pumpFor(tester, 2900, step: 100);
    expect(find.byKey(const Key('lab_vial_flight')), findsOneWidget);
    await pumpFor(tester, lab.cfg.vialFlyMs + 200, step: 100);
    expect(lab.cfg.vialFlyMs, lessThanOrEqualTo(2000));
    expect(find.byKey(const Key('lab_vial_flight')), findsNothing);
    expect(_view(), findsNothing, reason: 'the close-up ends with the flight');
    expect(find.byKey(const Key('lab_door_pulse')), findsOneWidget);
    expect(lab.journal.score, 20);
    expect(lab.journal.entry('magician_essence')!.done, isTrue);
    expect(lab.satchel.carried.map((i) => i.id), ['magician_part']);
    expect(lab.game.vialFilled, isTrue);
    expect(lab.progress.labDone, isTrue);
    await tester.pump(const Duration(milliseconds: 300));
    expect(bubbleEntries(tester).map((e) => e.text),
        contains(lab.cfg.text('starlight')));
    // The telescope is done: no glow, a tap opens nothing, nothing is paid.
    await _clearBubbles(tester);
    expect(_glow(), findsNothing);
    await tester.tap(_zone(), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_view(), findsNothing);
    expect(lab.journal.complete('magician_essence'), isFalse);
    expect(lab.journal.score, 20);
    expect(lab.satchel.collect('magician_part'), isFalse);
    expect(lab.satchel.carried.length, 1);
    await leaveWizard(tester);
  });

  testWidgets('closing keeps the rings and the glow; reopening shows them',
      (tester) async {
    await _pump(tester, atTelescope: true);
    await tapThroughUntil(tester, () => _glow().evaluate().isNotEmpty);
    await _clearBubbles(tester);
    await _openView(tester);
    await _dragRing(tester, 0, -60); // 70 -> 40
    final inner = _rings(tester).inner;
    final outer = _rings(tester).outer;
    expect(inner, closeTo(40, 3));
    await tester.tap(find.byKey(TelescopeView.closeKey));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_view(), findsNothing);
    expect(_glow(), findsOneWidget, reason: 'still glowing');
    await _openView(tester);
    expect(_rings(tester).inner, inner);
    expect(_rings(tester).outer, outer);
    await leaveWizard(tester);
  });

  // 24 Nov: the full vial is in the satchel, no longer drawn on the table.
  testWidgets('back in the finished lab: no vial on the table, nothing starts',
      (tester) async {
    final rig = await makeWizardRig(tester, _laptop);
    final cfg = _cfg();
    final satchel = ArtifactsState.fromItems([
      for (final id in ['magician_part', 'magician_stones'])
        ArtifactItem(
            id: id, label: 'p', image: 'p', collected: true, gather: false),
    ]);
    await tester.pumpWidget(wizardApp(
      WizardLabScreen(
        lensClean: true,
        config: rig.cfg,
        random: Random(1),
        labConfig: cfg,
        labGame: LabGame(cfg, MemoryKitchenLedger(), RecipeStore.forTesting()),
        artifacts: satchel,
        progress: FinaleProgress.forTesting(),
        journal: _journal(),
      ),
      rig,
    ));
    await tester.pump(const Duration(milliseconds: 16));
    await tapThroughUntil(tester,
        () => find.byKey(const Key('lab_door_zone')).evaluate().isNotEmpty);
    await _clearBubbles(tester);
    await pumpFor(tester, 1500);
    expect(find.byKey(const Key('lab_vial')), findsNothing);
    expect(_glow(), findsNothing);
    expect(find.byKey(LabSpots.layerKey), findsNothing);
    expect(find.byKey(const Key('lab_stone_catch')), findsNothing);
    await leaveWizard(tester);
  });
}
