// The laboratory table on screen: the Wizard's line after the greeting, the
// close-up row, one tap takes a thing, decoy remarks, the strip and its
// counter, the third thing moving on to the telescope, the saved table step
// and the door.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/widgets/play/task_note.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/finale/lab_exit.dart';
import 'package:hex_and_herb/game/finale/lab_game.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/widgets/exit_question.dart';
import 'package:hex_and_herb/widgets/finale/lab_geometry.dart';
import 'package:hex_and_herb/widgets/play/item_strip.dart';
import 'package:hex_and_herb/widgets/play/lab_spots.dart';
import 'package:hex_and_herb/widgets/play/table_panel.dart';
import '../helpers/kitchen_rig.dart';
import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);
const Size _phone = Size(390, 844);

LabConfig _cfg() => LabConfig.fromJson(Map<String, dynamic>.from(
    jsonDecode(File('assets/data/finale_lab.json').readAsStringSync()) as Map));

class _Lab {
  _Lab(this.rig, this.cfg, this.ledger, this.game, this.satchel, this.progress);
  final WizardRig rig;
  final LabConfig cfg;
  final MemoryKitchenLedger ledger;
  final LabGame game;
  final ArtifactsState satchel;
  final FinaleProgress progress;
}

ArtifactsState _satchel({bool part = false}) => ArtifactsState.fromItems([
      ArtifactItem(
          id: 'magician_part',
          label: 'p',
          image: 'p',
          collected: part,
          gather: false),
    ]);

Future<_Lab> _pump(WidgetTester tester,
    {Size size = _laptop, bool part = false, FinaleProgress? progress}) async {
  final rig = await makeWizardRig(tester, size);
  final cfg = _cfg();
  final ledger = MemoryKitchenLedger(10);
  final game = LabGame(cfg, ledger, RecipeStore.forTesting());
  final satchel = _satchel(part: part);
  final p = progress ?? FinaleProgress.forTesting();
  game.restore(p.lab);
  await tester.pumpWidget(wizardApp(
    WizardLabScreen(
      lensClean: true,
      config: rig.cfg,
      random: Random(1),
      labConfig: cfg,
      labGame: game,
      artifacts: satchel,
      progress: p,
    ),
    rig,
  ));
  await tester.pump(const Duration(milliseconds: 16));
  return _Lab(rig, cfg, ledger, game, satchel, p);
}

Finder _table() => find.byKey(LabSpots.layerKey);
Finder _item(String id) => find.byKey(LabSpots.spotKey(id));

/// Taps the talk away, reads the book on his desk ("Find them") and lets
/// his "I show you only once" line end: the things lie in the room.
Future<void> _toTable(WidgetTester tester) async {
  await readLabBook(tester);
  await tapThroughUntil(tester, () => _table().evaluate().isNotEmpty);
  await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
  await tester.pump(const Duration(milliseconds: 100));
}

List<String> _bubbleTexts(WidgetTester tester) =>
    bubbleEntries(tester).map((e) => e.text).toList();

String? _goal(WidgetTester tester) {
  final f = find.byType(TaskNote);
  if (f.evaluate().isEmpty) return null;
  return tester.widget<TaskNote>(f).body;
}

Future<void> _tapItem(WidgetTester tester, String id) async {
  // The spots lie all over the panorama: call the tap, not the finger.
  tester.widget<GestureDetector>(_item(id)).onTap!();
  await tester.pump(const Duration(milliseconds: 50));
}

ItemStrip _strip(WidgetTester tester) =>
    tester.widget<ItemStrip>(find.byKey(const Key('lab_strip')));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in [_laptop, _phone]) {
    testWidgets(
        'after the greeting and the book: the help line, the spots, goal line '
        '(${size.width.toInt()})', (tester) async {
      final lab = await _pump(tester, size: size);
      await readLabBook(tester);
      // "This first time I show you where to look" (24 Nov order).
      await pumpUntil(
          tester,
          () => _bubbleTexts(tester).contains(lab.cfg.text('first_help')),
          3000,
          step: 50);
      expect(_bubbleTexts(tester).last, lab.cfg.text('first_help'));
      await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
      expect(_goal(tester), lab.cfg.text('goal_table'));
      expect(find.byType(TablePanel), findsNothing);
      // The things are pictures that fill their spot exactly (24 Nov): in a
      // bowl or a row a 44 px box would cover the neighbours.
      final align = Alignment(
          (tester.widget<Image>(find.byKey(const Key('lab_picture'))).alignment
                  as Alignment)
              .x,
          0);
      for (final item in lab.cfg.items) {
        final want = labRectOnScreen(size, lab.rig.cfg.lab.imageAspect, align,
            item.spot, lab.cfg.picture);
        final r = tester.getRect(_item(item.id));
        expect(r.width, closeTo(want.width, 0.5), reason: item.id);
        expect(r.height, closeTo(want.height, 0.5), reason: item.id);
      }
      expect(_strip(tester).foundCount, 0);
      expect(tester.takeException(), isNull);
      await leaveWizard(tester);
    });
  }

  testWidgets('one tap takes a needed thing; it flies and the strip fills',
      (tester) async {
    final lab = await _pump(tester);
    await _toTable(tester);
    await _tapItem(tester, 'lemon');
    expect(lab.game.found, {'lemon'});
    expect(lab.ledger.events.single.text, 'Found: Lemon');
    expect(lab.ledger.events.single.points, 5);
    // In flight the slot is still grey; it lights up within a second.
    expect(find.byKey(const ValueKey('lab_flight_1')), findsOneWidget);
    await pumpFor(tester, 1000, step: 50);
    expect(find.byKey(const ValueKey('lab_flight_1')), findsNothing);
    expect(_strip(tester).foundCount, 1);
    // The taken thing's spot stays empty: nothing more to tap there.
    expect(_item('lemon'), findsNothing);
    expect(lab.game.take('lemon').name, 'ignored');
    expect(lab.ledger.events.length, 1);
    expect(_strip(tester).foundCount, 1);
    await leaveWizard(tester);
  });

  for (final id in ['olive_oil', 'lime', 'maple_syrup']) {
    testWidgets('decoy $id: -5 per take, its own line, no close button',
        (tester) async {
      final lab = await _pump(tester);
      await _toTable(tester);
      final line = lab.cfg.text(lab.cfg.item(id)!.lineKey!);
      await _tapItem(tester, id);
      expect(lab.ledger.events.single.points, -5);
      await pumpFor(tester, 300, step: 50);
      // The remark takes the place of the table line: one Wizard bubble.
      expect(_bubbleTexts(tester), [line]);
      final entry = bubbleEntries(tester).single;
      expect(entry.autoCloseMs, lab.cfg.wrongBubbleMs);
      expect(entry.showClose, isFalse);
      // It closes by itself (a long line types longer first).
      await pumpUntil(tester, () => bubbleEntries(tester).isEmpty,
          lab.cfg.wrongBubbleMs + 6000,
          step: 50);
      expect(bubbleEntries(tester), isEmpty);
      // Again: the line again and the same cost (27 Nov: every take counts).
      // The screen drops a second
      // report of one tap within 400 ms of the real clock (23 Nov).
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 450)));
      await _tapItem(tester, id);
      await pumpFor(tester, 300, step: 50);
      expect(lab.ledger.events.length, 2);
      expect(lab.ledger.events.last.points, -5);
      expect(_bubbleTexts(tester), [line]);
      await leaveWizard(tester);
    });
  }

  testWidgets('the third thing closes the table and saves the step',
      (tester) async {
    final lab = await _pump(tester);
    await _toTable(tester);
    for (final id in ['lemon', 'honey']) {
      await _tapItem(tester, id);
      expect(_table(), findsOneWidget);
    }
    await _tapItem(tester, 'flaxseed_oil');
    expect(lab.game.stage, LabStage.telescope);
    await pumpFor(tester, 1000, step: 50);
    expect(_table(), findsNothing);
    // 24 Nov: he finishes his remark and says table_ask ("Thank you…
    // Jupiter… dusty lens"); only then the telescope task shows.
    var saidAsk = false;
    await letWaveFramesLoad(tester);
    await tapThroughUntil(tester, () {
      if (_bubbleTexts(tester).contains(lab.cfg.text('table_ask'))) {
        saidAsk = true;
      }
      return _goal(tester) == lab.cfg.text('goal_telescope');
    });
    expect(saidAsk, isTrue);
    expect(lab.progress.lab?['step'], 'telescope');
    expect(lab.progress.lab?['found'], ['flaxseed_oil', 'honey', 'lemon']);
    await leaveWizard(tester);
  });

  testWidgets('a saved table step skips the greeting and the table line',
      (tester) async {
    final progress = FinaleProgress.forTesting()
      ..saveLab({
        'found': ['lemon'],
        'penalised': <String>[],
        'vial': false,
        'step': 'table',
        'greeted': true,
        'book': true, // the book page was read before
      });
    final lab = await _pump(tester, progress: progress);
    await pumpFor(tester, 600, step: 50);
    expect(_table(), findsOneWidget);
    expect(bubbleEntries(tester), isEmpty);
    expect(_goal(tester), lab.cfg.text('goal_table'));
    expect(_strip(tester).foundCount, 1);
    await pumpFor(tester, 3000, step: 100);
    expect(
        _bubbleTexts(tester), isNot(contains(lab.rig.cfg.texts['lab_wizard'])));
    expect(_bubbleTexts(tester), isNot(contains(lab.cfg.text('table_ask'))));
    await leaveWizard(tester);
  });

  testWidgets('no table when the Magician\'s part is already collected',
      (tester) async {
    await _pump(tester, part: true);
    await pumpFor(tester, 8000, step: 100);
    await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
    await pumpFor(tester, 2000, step: 100);
    expect(_table(), findsNothing);
    expect(find.byKey(const Key('lab_strip')), findsNothing);
    await leaveWizard(tester);
  });

  group('the door', () {
    /// Puts a lab on top of an empty page so its result can be read.
    Future<List<Object?>> openLab(WidgetTester tester,
        {required bool part}) async {
      final rig = await makeWizardRig(tester, _laptop);
      final cfg = _cfg();
      final satchel = _satchel();
      if (part) satchel.collect('magician_part');
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(wizardApp(const Scaffold(), rig, navKey: navKey));
      final result = <Object?>[];
      navKey.currentState!
          .push<Object?>(MaterialPageRoute<Object?>(
              builder: (_) => WizardLabScreen(
                    lensClean: true,
                    config: rig.cfg,
                    random: Random(2),
                    labConfig: cfg,
                    labGame: LabGame(
                        cfg, MemoryKitchenLedger(), RecipeStore.forTesting()),
                    artifacts: satchel,
                    progress: FinaleProgress.forTesting(),
                  )))
          .then(result.add);
      await tester.pump(const Duration(milliseconds: 600));
      await tapThroughUntil(tester,
          () => find.byKey(const Key('lab_door_zone')).evaluate().isNotEmpty);
      // His talk may stand over the door: let it end first.
      await _toTable(tester);
      await tester.pump(const Duration(milliseconds: 100));
      final door = find.byKey(const Key('lab_door_zone'));
      final size = tester.getSize(door);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      // Pan from below the table row (a drag on the row stays on the row).
      await tester.dragFrom(const Offset(640, 740), const Offset(-5000, 0));
      await tester.pump();
      expect(tester.getRect(door).right, lessThanOrEqualTo(1281));
      await tester.tap(door, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(ExitQuestion.questionKey), findsOneWidget);
      return result;
    }

    testWidgets('Stay keeps the screen', (tester) async {
      final result = await openLab(tester, part: false);
      await tester.tap(find.byKey(ExitQuestion.stayKey));
      await pumpFor(tester, 1500, step: 100);
      expect(find.byKey(ExitQuestion.questionKey), findsNothing);
      expect(result, isEmpty);
      expect(find.byType(WizardLabScreen), findsOneWidget);
      await leaveWizard(tester);
    });

    testWidgets('Yes before the end returns LabExit.left', (tester) async {
      final result = await openLab(tester, part: false);
      await tester.tap(find.byKey(ExitQuestion.yesKey));
      await pumpFor(tester, 1500, step: 100);
      expect(result, [LabExit.left]);
      await leaveWizard(tester);
    });
  });

  test('lab rectangles map through the cover transform', () {
    final cfg = _cfg();
    const screen = Size(1280, 800);
    final aspect = cfg.picture.width / cfg.picture.height;
    final left = labRectOnScreen(
        screen, aspect, const Alignment(-1, 0), cfg.doorRect, cfg.picture);
    final right = labRectOnScreen(
        screen, aspect, const Alignment(1, 0), cfg.doorRect, cfg.picture);
    expect(left.width, closeTo(right.width, 1e-6));
    expect(right.right, closeTo(1280, 0.5), reason: 'door at the right edge');
    expect(left.width / left.height,
        closeTo(cfg.doorRect.width / cfg.doorRect.height, 0.001),
        reason: 'no stretching');
    expect(kMinHit, 44);
  });
}
