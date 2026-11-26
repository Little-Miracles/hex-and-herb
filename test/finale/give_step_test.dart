// Vodyanoy's give step at the crossroads: the window opens again, the spoon
// and the glass stand in front of him, the oil comes first, and after the
// thanks the window closes and the Dragon says the dawn line.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/data/guest_data.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/widgets/finale/give_layer.dart';
import 'package:hex_and_herb/widgets/guest_stage.dart';
import 'package:hex_and_herb/widgets/intro_effects.dart' show DropRipples;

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

const String _hint =
    'Brrr… the old book says — a spoon of oil first. Turmeric loves a little fat.';
const String _thanks =
    'Warm again! I feel the river in me. Thank you, student — your book has earned its page.';
const String _dawn = 'Dawn is coming, student. Open your book.';

class _World {
  _World(this.journal, this.satchel, this.progress);
  final JournalState journal;
  final ArtifactsState satchel;
  final FinaleProgress progress;
  int finaleCalls = 0;
  bool has(String id) => satchel.carried.any((i) => i.id == id);
}

Future<_World> _pump(WidgetTester tester,
    {FinalePhase phase = FinalePhase.mixed,
    List<String> carried = const ['elixir', 'flaxseed_oil_spoon']}) async {
  final rig = await makeWizardRig(tester, _laptop);
  final scene = (await tester
      .runAsync(() => SceneDef.load('assets/data/scenes/crossroads.json')))!;
  await tester.runAsync(() => GuestData.instance.load());
  ArtifactItem item(String id) => ArtifactItem(
      id: id,
      label: id,
      image: 'assets/images/finale/$id.webp',
      collected: carried.contains(id),
      gather: false);
  final w = _World(
    JournalState.fromDefs(const [
      JournalEntryDef(id: 'guest_vodyanoy', text: 'Vodyanoy', points: [30]),
    ]),
    ArtifactsState.fromItems([
      item('herbal_base'),
      item('magician_part'),
      item('elixir'),
      item('flaxseed_oil_spoon'),
    ]),
    FinaleProgress.forTesting()..advance(phase),
  );
  await tester.pumpWidget(wizardScopes(
    rig,
    MaterialApp(
      home: CrossroadsScreen(
        startUnlocked: true,
        scene: scene,
        frameProbe: (_) async => false,
        quest: _quest(),
        brewConfig: _brewCfg(),
        journal: w.journal,
        satchel: w.satchel,
        finaleProgress: w.progress,
        onFinale: () => w.finaleCalls++,
      ),
    ),
  ));
  await pumpFor(tester, 500);
  return w;
}

Finder get _spoon => find.byKey(GiveLayer.spoonKey);
Finder get _glass => find.byKey(GiveLayer.glassKey);

GuestPhase _phase(WidgetTester tester) =>
    tester.state<GuestStageState>(find.byType(GuestStage)).phase;

Future<void> _openWindow(WidgetTester tester) async {
  await pumpUntil(tester, () => _glass.evaluate().isNotEmpty, 12000, step: 50);
  await pumpFor(tester, 2000);
}

Future<({String speaker, String text})> _nextBubble(WidgetTester tester,
    {int maxMs = 12000}) async {
  await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, maxMs,
      step: 50);
  expect(bubbleEntries(tester), isNotEmpty, reason: 'a bubble was expected');
  final e = bubbleEntries(tester).first;
  return (speaker: e.speaker ?? '', text: e.text);
}

Future<void> _dismiss(WidgetTester tester) =>
    tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the window opens with the card, the spoon and the glass',
      (tester) async {
    final w = await _pump(tester);
    await _openWindow(tester);
    expect(_phase(tester), GuestPhase.window);
    expect(find.byKey(GuestStage.cardKey), findsOneWidget);
    expect(_spoon, findsOneWidget);
    expect(_glass, findsOneWidget);
    // Both can be tapped (at least 44 x 44).
    expect(tester.getSize(_spoon).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(_spoon).height, greaterThanOrEqualTo(44));
    expect(tester.getSize(_glass).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(_glass).height, greaterThanOrEqualTo(44));
    expect(w.progress.oilGiven, isFalse);
    await leaveWizard(tester);
  });

  testWidgets('the elixir first: the hint, both items stay, nothing is lost',
      (tester) async {
    final w = await _pump(tester);
    await _openWindow(tester);
    await tester.tap(_glass);
    final b = await _nextBubble(tester);
    expect(b.speaker, 'vodyanoy');
    expect(b.text, _hint);
    expect(_spoon, findsOneWidget);
    expect(_glass, findsOneWidget);
    expect(w.journal.score, 0);
    expect(w.journal.entry('guest_vodyanoy'), isNull);
    expect(w.has('elixir'), isTrue);
    expect(w.has('flaxseed_oil_spoon'), isTrue);
    // A second tap does not stack a second bubble.
    await tester.tap(_glass);
    await tester.pump(const Duration(milliseconds: 100));
    expect(bubbleEntries(tester), hasLength(1));
    await leaveWizard(tester);
  });

  testWidgets(
      'oil then elixir: +30 once, the thanks, the window closes, the dawn line',
      (tester) async {
    final w = await _pump(tester);
    await _openWindow(tester);

    await tester.tap(_spoon);
    await pumpFor(tester, 700);
    expect(_spoon, findsNothing, reason: 'the oil is given');
    expect(_glass, findsOneWidget);
    expect(w.progress.oilGiven, isTrue);
    expect(w.journal.score, 0);
    expect(_phase(tester), GuestPhase.window);

    await tester.tap(_glass);
    // He warms up; the task is complete when the warm frame shows.
    await pumpUntil(tester, () => w.journal.score == 30, 6000, step: 50);
    expect(w.journal.score, 30);
    expect(w.journal.entry('guest_vodyanoy')!.done, isTrue);
    expect(w.has('elixir'), isFalse);
    expect(w.has('flaxseed_oil_spoon'), isFalse);

    // The window closes first; his thanks come on the crossroads, at his
    // waiting place (26 Nov), then the goodbye and the Dragon.
    final thanks = await _nextBubble(tester);
    expect(thanks.speaker, 'vodyanoy');
    expect(thanks.text, _thanks);
    expect(_phase(tester), GuestPhase.waiting, reason: 'back at his place');
    expect(w.progress.phase, FinalePhase.given);
    await _dismiss(tester);

    final dawn = await _nextBubble(tester, maxMs: 40000);
    expect(dawn.speaker, 'dragon_road');
    expect(dawn.text, _dawn);
    expect(_phase(tester), GuestPhase.hidden);
    expect(_spoon, findsNothing);
    expect(_glass, findsNothing);
    expect(w.finaleCalls, 0, reason: 'the hook waits for the dawn line');
    await _dismiss(tester);
    await pumpFor(tester, 800);
    expect(w.progress.phase, FinalePhase.finale);
    expect(w.finaleCalls, 1);
    expect(w.journal.score, 30, reason: 'paid once');
    await leaveWizard(tester);
  });

  testWidgets(
      'the goodbye on the crossroads: the card goes, the window closes, he '
      'says goodbye at his waiting place, walks away, a small drop, the Dragon',
      (tester) async {
    final w = await _pump(tester);
    await _openWindow(tester);
    await tester.tap(_spoon);
    await pumpFor(tester, 700);
    await tester.tap(_glass);
    await pumpUntil(tester, () => w.journal.score == 30, 6000, step: 50);

    Finder card() => find.byKey(GuestStage.cardKey);
    Finder bye() => find.byKey(GuestStage.goodbyeKey);
    Finder drop() => find.byKey(GuestStage.goodbyeDropKey);
    Finder waiting() => find.byKey(GuestStage.waitingKey);

    // The card leaves first; the window closes and he goes back to where he
    // stood shivering. No goodbye and no drop yet.
    await pumpUntil(tester, () => card().evaluate().isEmpty, 3000, step: 20);
    expect(card(), findsNothing);
    expect(drop(), findsNothing);
    expect(bubbleEntries(tester), isEmpty, reason: 'the Dragon waits');
    expect(_spoon, findsNothing);
    expect(_glass, findsNothing);

    // He says goodbye at his waiting place with the goodbye frames; his
    // thanks come there (26 Nov), not in the window.
    await pumpUntil(tester, () => bye().evaluate().isNotEmpty, 9000, step: 20);
    expect(_phase(tester), GuestPhase.waiting);
    expect(bye(), findsOneWidget);
    expect(waiting(), findsOneWidget);
    expect(drop(), findsNothing);
    final standing = tester.getRect(bye());
    final thanks = await _nextBubble(tester);
    expect(thanks.speaker, 'vodyanoy');
    expect(thanks.text, _thanks);
    await _dismiss(tester);

    // The frames play (about 10 s), then he walks away: smaller, and further
    // up the road.
    await pumpUntil(tester,
        () => tester.getRect(bye()).height < standing.height * 0.8, 20000,
        step: 50);
    final walked = tester.getRect(bye());
    expect(walked.height, lessThan(standing.height * 0.8));
    expect(walked.bottom, lessThan(standing.bottom),
        reason: 'into the picture');

    // The small drop falls where he vanished; he is still there at first.
    await pumpUntil(tester, () => drop().evaluate().isNotEmpty, 4000, step: 20);
    expect(drop(), findsOneWidget);
    expect(find.byType(DropRipples), findsNothing);
    expect(bubbleEntries(tester), isEmpty);

    // He is gone, then the Dragon's dawn line.
    final dawn = await _nextBubble(tester, maxMs: 10000);
    expect(dawn.speaker, 'dragon_road');
    expect(dawn.text, _dawn);
    expect(bye(), findsNothing);
    expect(drop(), findsNothing);
    expect(_phase(tester), GuestPhase.hidden);
    await _dismiss(tester);
    await pumpFor(tester, 800);
    await leaveWizard(tester);
  });

  testWidgets(
      'the dawn clip plays after the keepers and its last frame stays under '
      'the palms (the code sunrise is switched off, 26 Nov)', (tester) async {
    // The dawn line loads the finale config; the book's close starts the
    // farewell (here called directly).
    final w = await _pump(tester, phase: FinalePhase.given, carried: const []);
    await _nextBubble(tester);
    await _dismiss(tester);
    await pumpUntil(tester, () => w.finaleCalls == 1, 3000, step: 50);
    final state = tester.state(find.byType(CrossroadsScreen)) as dynamic;
    Finder dawnClip() => find.byKey(const ValueKey<String>('farewell_dawn'));
    Finder sunrise() => find.byKey(const ValueKey<String>('farewell_sunrise'));
    Finder empty() => find.byKey(const ValueKey<String>('farewell_empty'));
    // ignore: unawaited_futures
    state.farewellForTest();
    expect(dawnClip(), findsNothing);
    // The keepers talk; tap through until the dawn clip starts.
    await tapThroughUntil(tester, () => dawnClip().evaluate().isNotEmpty,
        maxSteps: 400);
    expect(dawnClip(), findsOneWidget);
    expect(sunrise(), findsNothing, reason: 'the code sunrise is off');
    expect(empty(), findsNothing);
    // 60 frames at 12 fps: about 5 s (8 s at most), then the last frame stays.
    await pumpUntil(tester, () => empty().evaluate().isNotEmpty, 12000,
        step: 50);
    expect(empty(), findsOneWidget);
    expect(dawnClip(), findsNothing);
    expect(sunrise(), findsNothing);
    await leaveWizard(tester);
  });

  testWidgets('a reload after the thanks goes straight to the dawn line',
      (tester) async {
    final w = await _pump(tester, phase: FinalePhase.given, carried: const []);
    final dawn = await _nextBubble(tester);
    expect(dawn.speaker, 'dragon_road');
    expect(dawn.text, _dawn);
    await _dismiss(tester);
    await pumpFor(tester, 800);
    expect(w.progress.phase, FinalePhase.finale);
    expect(w.finaleCalls, 1);
    await leaveWizard(tester);
  });
}
