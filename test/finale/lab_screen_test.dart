// The laboratory gathering on screen: the two-tap rule, name tags, decoy
// remarks, the 20 s hint, the progress chip and the door.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/finale/lab_exit.dart';
import 'package:hex_and_herb/game/finale/lab_game.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/widgets/exit_question.dart';
import 'package:hex_and_herb/widgets/finale/lab_items_layer.dart';
import 'package:hex_and_herb/widgets/finale/progress_chip.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);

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

ArtifactsState _satchel({bool part = false}) {
  final s = ArtifactsState.fromItems([
    ArtifactItem(
        id: 'magician_part',
        label: 'p',
        image: 'p',
        collected: part,
        gather: false),
  ]);
  return s;
}

Future<_Lab> _pump(WidgetTester tester,
    {Size size = _laptop,
    bool part = false,
    GlobalKey<NavigatorState>? navKey}) async {
  final rig = await makeWizardRig(tester, size);
  final cfg = _cfg();
  final ledger = MemoryKitchenLedger(10);
  final game = LabGame(cfg, ledger, RecipeStore.forTesting());
  final satchel = _satchel(part: part);
  final progress = FinaleProgress.forTesting();
  await tester.pumpWidget(wizardApp(
    WizardLabScreen(
      config: rig.cfg,
      random: Random(1),
      labConfig: cfg,
      labGame: game,
      artifacts: satchel,
      progress: progress,
    ),
    rig,
    navKey: navKey,
  ));
  await tester.pump(const Duration(milliseconds: 16));
  return _Lab(rig, cfg, ledger, game, satchel, progress);
}

/// What the chip shows: its label and its count.
String _chipText(WidgetTester tester) {
  final label = tester
      .widgetList<RichText>(find.descendant(
          of: find.byKey(ProgressChip.chipKey), matching: find.byType(RichText)))
      .map((r) => r.text.toPlainText())
      .join();
  return label;
}

Finder _items() => find.byKey(const Key('lab_items'));

/// Taps the greeting bubbles away until the items are on the shelves.
Future<void> _toGathering(WidgetTester tester) async {
  await tapThroughUntil(tester, () => _items().evaluate().isNotEmpty);
  await tester.pump(const Duration(milliseconds: 100));
}

List<String> _bubbleTexts(WidgetTester tester) =>
    bubbleEntries(tester).map((e) => e.text).toList();

/// Moves the picture to its left (0) or right (1) end so every item has been
/// on screen at least at one end.
Future<void> _panTo(WidgetTester tester, {required bool left}) async {
  await tester.drag(find.byKey(const Key('lab_picture')),
      Offset(left ? 5000 : -5000, 0),
      warnIfMissed: false);
  await tester.pump();
}

Finder _item(String id) => find.byKey(LabItemsLayer.itemKey(id));
Finder _tag(String id) => find.byKey(LabItemsLayer.tagKey(id));

Future<void> _tapItem(WidgetTester tester, String id) async {
  await tester.tap(_item(id), warnIfMissed: false);
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('after the greeting the Wizard asks once and six items stand',
      (tester) async {
    final lab = await _pump(tester);
    await _toGathering(tester);
    for (final i in lab.cfg.items) {
      expect(_item(i.id), findsOneWidget, reason: i.id);
    }
    expect(_bubbleTexts(tester), [lab.cfg.text('ask')]);
    expect(_chipText(tester), 'The Magician\'s part 0/3');
    await leaveWizard(tester);
  });

  testWidgets('first tap sways and tags with no points; second takes',
      (tester) async {
    final lab = await _pump(tester);
    await _toGathering(tester);
    await _tapItem(tester, 'lemon');
    expect(_tag('lemon'), findsOneWidget);
    expect(lab.ledger.events, isEmpty);
    expect(lab.game.found, isEmpty);

    await _tapItem(tester, 'lemon');
    expect(_tag('lemon'), findsNothing);
    expect(lab.game.found, {'lemon'});
    expect(lab.ledger.events.single.text, 'Found: Lemon');
    expect(lab.ledger.events.single.points, 5);
    // The item flies to the book and is gone from the shelf.
    await pumpFor(tester, 1200, step: 50);
    expect(_item('lemon'), findsNothing);
    expect(_chipText(tester), 'The Magician\'s part 1/3');
    await leaveWizard(tester);
  });

  testWidgets('a tag that runs out needs a fresh first tap', (tester) async {
    final lab = await _pump(tester);
    await _toGathering(tester);
    await _tapItem(tester, 'lime');
    expect(_tag('lime'), findsOneWidget);
    await pumpFor(tester, lab.cfg.tagMs + 100, step: 50);
    expect(_tag('lime'), findsNothing);
    expect(_item('lime'), findsOneWidget, reason: 'the item stays in place');
    // This tap is a first tap again: no take, no points.
    await _tapItem(tester, 'lime');
    expect(_tag('lime'), findsOneWidget);
    expect(lab.ledger.events, isEmpty);
    expect(lab.game.penalised, isEmpty);
    await leaveWizard(tester);
  });

  for (final id in ['olive_oil', 'lime', 'maple_syrup']) {
    testWidgets('decoy $id: -1 once, its own line, closes by itself',
        (tester) async {
      final lab = await _pump(tester);
      await _toGathering(tester);
      await _panTo(tester, left: id == 'olive_oil');
      expect(_bubbleTexts(tester), [lab.cfg.text('ask')]);
      final line = lab.cfg.text(lab.cfg.item(id)!.lineKey!);
      await _tapItem(tester, id);
      await _tapItem(tester, id);
      expect(lab.ledger.events.single.points, -1);
      expect(lab.ledger.events.single.text,
          'Not this one: ${lab.cfg.item(id)!.name}');
      await pumpFor(tester, 300, step: 50);
      // The remark takes the place of the ask: one Wizard bubble at a time.
      expect(_bubbleTexts(tester), [line]);
      final entry = bubbleEntries(tester).single;
      expect(entry.autoCloseMs, 2000);
      expect(entry.showClose, isFalse);
      // The bubble needs no closing.
      await pumpFor(tester, 2300, step: 50);
      expect(bubbleEntries(tester), isEmpty);
      // The same item again: no second penalty and no second line.
      await _tapItem(tester, id);
      await _tapItem(tester, id);
      await pumpFor(tester, 300, step: 50);
      expect(lab.ledger.events.length, 1);
      expect(bubbleEntries(tester), isEmpty);
      await leaveWizard(tester);
    });
  }

  testWidgets('the hint comes after 20 s, once, and restarts with a right item',
      (tester) async {
    final lab = await _pump(tester);
    await _toGathering(tester);
    // Let the ask bubble end (it also has a reading time).
    await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
    final hint = lab.cfg.text('hint');
    await pumpFor(tester, 9000, step: 100);
    expect(_bubbleTexts(tester), isNot(contains(hint)));
    // A right item at about the 12th second restarts the count.
    await _tapItem(tester, 'lemon');
    await _tapItem(tester, 'lemon');
    expect(lab.game.found, {'lemon'});
    await pumpFor(tester, 12000, step: 100);
    expect(_bubbleTexts(tester), isNot(contains(hint)),
        reason: 'only 12 s since the right item');
    await pumpFor(tester, 9000, step: 100);
    expect(_bubbleTexts(tester), contains(hint));
    // Once: after it closes it does not come again.
    await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
    await pumpFor(tester, 30000, step: 200);
    expect(_bubbleTexts(tester), isNot(contains(hint)));
    await leaveWizard(tester);
  });

  testWidgets('three right items end the step: line, chip hides, taps ignored',
      (tester) async {
    final lab = await _pump(tester);
    await _toGathering(tester);
    await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
    for (final id in ['lemon', 'honey']) {
      await _tapItem(tester, id);
      await _tapItem(tester, id);
    }
    await _panTo(tester, left: false);
    await _tapItem(tester, 'flaxseed_oil');
    await _tapItem(tester, 'flaxseed_oil');
    expect(lab.game.stage, LabStage.telescope);
    expect(_bubbleTexts(tester), contains(lab.cfg.text('found_all')));
    await pumpFor(tester, 600, step: 50);
    final chip = tester.widget<ProgressChip>(find.byType(ProgressChip));
    expect(chip.visible, isFalse);
    // Further taps do nothing.
    final before = lab.ledger.events.length;
    await _tapItem(tester, 'lime');
    await _tapItem(tester, 'lime');
    expect(lab.ledger.events.length, before);
    expect(lab.progress.lab?['found'], isNotNull);
    await leaveWizard(tester);
  });

  testWidgets('no gathering when the Magician\'s part is already collected',
      (tester) async {
    await _pump(tester, part: true);
    await pumpFor(tester, 8000, step: 100);
    await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
    await pumpFor(tester, 2000, step: 100);
    expect(_items(), findsNothing);
    expect(find.byType(ProgressChip), findsNothing);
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
      await tester.pump(const Duration(milliseconds: 100));
      final door = find.byKey(const Key('lab_door_zone'));
      final size = tester.getSize(door);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
      await _panTo(tester, left: false);
      await tester.tap(door, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(ExitQuestion.questionKey), findsOneWidget);
      expect(find.text('Back to the crossroads?', findRichText: true),
          findsOneWidget);
      return result;
    }

    testWidgets('Stay keeps the screen and the gathering state', (tester) async {
      final result = await openLab(tester, part: false);
      await tester.tap(find.byKey(ExitQuestion.stayKey));
      await pumpFor(tester, 1500, step: 100);
      expect(find.byKey(ExitQuestion.questionKey), findsNothing);
      expect(result, isEmpty);
      expect(find.byType(WizardLabScreen), findsOneWidget);
      await leaveWizard(tester);
    });

    testWidgets('Yes without the part returns LabExit.left', (tester) async {
      final result = await openLab(tester, part: false);
      await tester.tap(find.byKey(ExitQuestion.yesKey));
      await pumpFor(tester, 1500, step: 100);
      expect(result, [LabExit.left]);
      await leaveWizard(tester);
    });

    testWidgets('Yes with the part returns LabExit.leftWithEssence',
        (tester) async {
      final result = await openLab(tester, part: true);
      await tester.tap(find.byKey(ExitQuestion.yesKey));
      await pumpFor(tester, 1500, step: 100);
      expect(result, [LabExit.leftWithEssence]);
      await leaveWizard(tester);
    });
  });

  test('item rectangles map through the cover transform', () {
    final cfg = _cfg();
    const screen = Size(1280, 800);
    final aspect = cfg.picture.width / cfg.picture.height;
    final left = labRectOnScreen(
        screen, aspect, const Alignment(-1, 0), cfg.item('olive_oil')!.rect, cfg.picture);
    final right = labRectOnScreen(
        screen, aspect, const Alignment(1, 0), cfg.item('olive_oil')!.rect, cfg.picture);
    expect(left.left, closeTo(8 * 800 * aspect / cfg.picture.width, 0.5));
    expect(right.left, lessThan(0), reason: 'panned out of view');
    expect(left.width, closeTo(right.width, 1e-6));
    expect(left.width / left.height, closeTo(58 / 60, 0.001), reason: 'no stretching');
  });
}
