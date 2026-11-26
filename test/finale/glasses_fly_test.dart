// After the pepper (26 Nov) the three glasses go to their owners one by one:
// the Dragon's, the Leshy's, then the Water Spirit's to where he shivers; his
// window then shows the same glass. Nothing flies faster than the eye can
// follow, and no repeating animation is settled with pumpAndSettle.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/data/guest_data.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/finale_debug.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/finale/pour_game.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/widgets/finale/finale_vessels.dart';
import 'package:hex_and_herb/widgets/finale/give_layer.dart';
import 'package:hex_and_herb/widgets/finale/pour_layer.dart';
import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);

Map<String, dynamic> _json(String path) =>
    Map<String, dynamic>.from(jsonDecode(File(path).readAsStringSync()) as Map);

BrewConfig _brewCfg() => BrewConfig.fromJson(Map<String, dynamic>.from(
    _json('assets/data/finale_brew.json')['vodyanoy'] as Map));

QuestDef _quest() => QuestDef.fromJson(
    'vodyanoy',
    Map<String, dynamic>.from((_json('assets/data/finale_quest.json')['quests']
        as Map)['vodyanoy'] as Map));

const String _dragonLine =
    'Ahh — now THAT is a drink. Warm right down to my tail!';
const String _leshyLine = 'Mm… my old roots are humming again.';
const String _hint =
    'Brrr… the old book says — a spoon of oil first. Turmeric loves a little fat.';

Finder _flight(String owner) =>
    find.byKey(ValueKey<String>('glass_flight_$owner'));
Finder _effect(String owner) =>
    find.byKey(ValueKey<String>('glass_effect_$owner'));

/// The glass picture of a flight, in screen coordinates.
Offset _glassAt(WidgetTester tester, String owner) => tester.getCenter(
    find.descendant(of: _flight(owner), matching: find.byType(Image)));

Future<PourGame> _toPepper(WidgetTester tester) async {
  await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 12000,
      step: 50);
  // The Keeper's intro line, then the glasses stand on the stump.
  await tapThroughUntil(
      tester, () => find.byKey(PourLayer.holdKey).evaluate().isNotEmpty);
  final screen = tester.state(find.byType(CrossroadsScreen)) as dynamic;
  final game = screen.pourGameForTest as PourGame;
  // Hold anywhere (away from the bubbles), let go at the golden line.
  for (var i = 0; i < game.glasses; i++) {
    final hold = await tester.startGesture(const Offset(30, 400));
    var guard = 0;
    while (game.glass == i &&
        guard++ < 600 &&
        game.level(i) < game.lineOf(i) - game.band * 0.4) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await hold.up();
    await tester.pump(const Duration(milliseconds: 50));
    expect(game.glass == i + 1 || game.stage == PourStage.pepper, isTrue,
        reason: 'glass $i is full');
  }
  expect(game.stage, PourStage.pepper);
  return game;
}

Future<void> _pepper(WidgetTester tester, PourGame game) async {
  for (var i = 0; i < game.shakes; i++) {
    await tester.tap(find.byKey(PourLayer.pepperKey));
    await tester.pump(const Duration(milliseconds: 100));
  }
  await pumpUntil(tester, () => game.done, 3000, step: 50);
  expect(game.done, isTrue);
}

Future<void> _pump(WidgetTester tester) async {
  FinaleDebug.pourFirst = true; // the jump: the pour before the give step
  addTearDown(() => FinaleDebug.pourFirst = false);
  final rig = await makeWizardRig(tester, _laptop);
  final scene = (await tester
      .runAsync(() => SceneDef.load('assets/data/scenes/crossroads.json')))!;
  await tester.runAsync(() => GuestData.instance.load());
  ArtifactItem item(String id) => ArtifactItem(
      id: id,
      label: id,
      image: 'assets/images/finale/$id.webp',
      collected: id == 'elixir' || id == 'flaxseed_oil_spoon',
      gather: false);
  await tester.pumpWidget(wizardScopes(
    rig,
    MaterialApp(
      home: CrossroadsScreen(
        startUnlocked: true,
        scene: scene,
        frameProbe: (_) async => false,
        quest: _quest(),
        brewConfig: _brewCfg(),
        journal: JournalState.fromDefs(const [
          JournalEntryDef(id: 'guest_vodyanoy', text: 'Vodyanoy', points: [30]),
        ]),
        satchel: ArtifactsState.fromItems([
          item('herbal_base'),
          item('magician_part'),
          item('elixir'),
          item('flaxseed_oil_spoon'),
        ]),
        finaleProgress: FinaleProgress.forTesting()..advance(FinalePhase.mixed),
      ),
    ),
  ));
  await pumpFor(tester, 500);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'the glasses leave one by one: the Dragon, the Leshy, then the Water '
      'Spirit; each flight is slow and each glass is gone at the end',
      (tester) async {
    await _pump(tester);
    final game = await _toPepper(tester);
    await _pepper(tester, game);

    // Watch in small steps; tap bubbles away now and then so the story moves.
    final seen = <String>[]; // order of first appearance
    final lines = <String>[];
    final firstSeenMs = <String, int>{};
    final goneMs = <String, int>{};
    final path = <String, List<Offset>>{};
    void note(String key, bool present, int ms) {
      if (present && !seen.contains(key)) {
        seen.add(key);
        firstSeenMs[key] = ms;
      }
      if (!present && seen.contains(key) && !goneMs.containsKey(key)) {
        goneMs[key] = ms;
      }
    }

    var ms = 0;
    while (ms < 60000 && find.byKey(GiveLayer.glassKey).evaluate().isEmpty) {
      await tester.pump(const Duration(milliseconds: 50));
      ms += 50;
      for (final o in ['dragon', 'leshy', 'vodyanoy']) {
        final there = _flight(o).evaluate().isNotEmpty;
        note('flight_$o', there, ms);
        if (there) (path[o] ??= []).add(_glassAt(tester, o));
        note('effect_$o', _effect(o).evaluate().isNotEmpty, ms);
      }
      for (final e in bubbleEntries(tester)) {
        if (!lines.contains(e.text)) lines.add(e.text);
      }
      // The pepper line and the owners' lines are tapped away after a while.
      if (ms % 1500 == 0 && bubbleRects.evaluate().isNotEmpty) {
        await tester.tap(bubbleRects.first, warnIfMissed: false);
      }
    }

    // One by one, in this order.
    expect(seen.where((k) => k.startsWith('flight_')).toList(),
        ['flight_dragon', 'flight_leshy', 'flight_vodyanoy']);
    expect(goneMs['flight_dragon']!,
        lessThanOrEqualTo(firstSeenMs['flight_leshy']!),
        reason: "the Dragon's glass is gone before the Leshy's starts");
    expect(goneMs['flight_leshy']!,
        lessThanOrEqualTo(firstSeenMs['flight_vodyanoy']!));
    // Slow enough to follow: 1.2 s to 2 s from take-off to the dissolve's end.
    for (final o in ['dragon', 'leshy', 'vodyanoy']) {
      final span = goneMs['flight_$o']! - firstSeenMs['flight_$o']!;
      expect(span, inInclusiveRange(1500, 2100), reason: '$o flight: $span ms');
    }
    // Each glass really travels, towards its owner (left to right on screen
    // for the Dragon, who stands on the left of the stump).
    expect((path['dragon']!.last - path['dragon']!.first).distance,
        greaterThan(150));
    expect(path['vodyanoy']!.last.dy, lessThan(path['vodyanoy']!.first.dy),
        reason: 'it flies up to the stump');
    // The effects come with the Dragon and the Leshy, not with Vodyanoy.
    expect(seen, contains('effect_dragon'));
    expect(seen, contains('effect_leshy'));
    expect(seen, isNot(contains('effect_vodyanoy')));
    // Their lines.
    expect(lines, contains(_dragonLine));
    expect(lines, contains(_leshyLine));
    expect(lines.indexOf(_dragonLine), lessThan(lines.indexOf(_leshyLine)));
    // No effect and no glass stays on the screen.
    await pumpFor(tester, 2500, step: 50);
    for (final o in ['dragon', 'leshy', 'vodyanoy']) {
      expect(_flight(o), findsNothing);
      expect(_effect(o), findsNothing);
    }
    await leaveWizard(tester);
  });

  testWidgets(
      "Vodyanoy's window shows the glass the player filled; the oil still comes first",
      (tester) async {
    await _pump(tester);
    final game = await _toPepper(tester);
    await _pepper(tester, game);
    await tapThroughUntil(
        tester, () => find.byKey(GiveLayer.glassKey).evaluate().isNotEmpty,
        maxSteps: 400);
    await pumpFor(tester, 2000);

    final picture = find.byKey(ElixirGlassArt.pictureKey);
    expect(picture, findsOneWidget);
    final image = tester.widget<Image>(picture).image as AssetImage;
    expect(
        image.assetName, 'assets/images/finale/brew/goblet_vodyanoy_full.webp');
    expect(find.byKey(GiveLayer.spoonKey), findsOneWidget);
    // The elixir without the oil: the hint, nothing given.
    await tester.tap(find.byKey(GiveLayer.glassKey));
    await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 3000,
        step: 50);
    expect(bubbleEntries(tester).first.text, _hint);
    expect(find.byKey(GiveLayer.glassKey), findsOneWidget);
    await leaveWizard(tester);
  });
}
