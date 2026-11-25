// A road that is already done is refused: the keeper's clip (or a shaking sign
// when the frames are missing), one line, a sound, and nothing is taken away.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/path_choice.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/widgets/crossroads_props.dart';
import 'package:hex_and_herb/widgets/light_path_painter.dart';
import 'package:hex_and_herb/widgets/path_clip_player.dart';
import 'package:hex_and_herb/widgets/sign_shake.dart';

import '../helpers/quiet_fonts.dart';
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

String _line(String key) =>
    (_json('assets/data/crossroads_story.json')['dialogue'] as Map)[key]
        as String;

class _Rig {
  _Rig(this.rig, this.scene, this.journal, this.satchel, this.sounds,
      this.framesOk, this.progress);
  final WizardRig rig;
  final SceneDef scene;
  final JournalState journal;
  final ArtifactsState satchel;
  final List<String> sounds;
  final bool framesOk;
  final FinaleProgress progress;

  Widget app() => wizardScopes(
        rig,
        MaterialApp(
          navigatorObservers: [rig.routes],
          home: CrossroadsScreen(
            startUnlocked: true,
            scene: scene,
            frameProbe: (_) async => framesOk,
            quest: _quest(),
            brewConfig: _brewCfg(),
            journal: journal,
            satchel: satchel,
            finaleProgress: progress,
            onSound: sounds.add,
          ),
          onGenerateRoute: (s) => MaterialPageRoute<Object?>(
              settings: s, builder: (_) => const Scaffold()),
        ),
      );
}

Future<_Rig> _rig(WidgetTester tester, List<String> carried,
    {required bool framesOk,
    bool met = false,
    FinalePhase phase = FinalePhase.none}) async {
  final rig = await makeWizardRig(tester, _laptop);
  final scene = (await tester
      .runAsync(() => SceneDef.load('assets/data/scenes/crossroads.json')))!;
  final journal = JournalState.fromDefs(const [
    JournalEntryDef(id: 'guest_vodyanoy', text: 'Vodyanoy', points: [30]),
  ]);
  if (met) journal.open('guest_vodyanoy');
  return _Rig(rig, scene, journal, _satchel(carried), <String>[], framesOk,
      FinaleProgress.forTesting()..advance(phase));
}

Finder _sign(bool wizard) =>
    find.byWidgetPredicate((w) => w is Signpost && w.pointsLeft == wizard,
        skipOffstage: false);

Future<void> _tapSign(WidgetTester tester, bool wizard) async {
  await tester.tapAt(tester.getCenter(_sign(wizard).first));
  await tester.pump(const Duration(milliseconds: 50));
}

final Finder _clip = find.byKey(const ValueKey<String>('revisit_clip'));

/// Lets the arrival lines (the Keeper's hint, the brew lines) finish, so the
/// test taps a quiet crossroads.
Future<void> _settle(WidgetTester tester) async {
  await pumpFor(tester, 800);
  for (var round = 0; round < 6; round++) {
    await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 3000,
        step: 50);
    if (bubbleEntries(tester).isEmpty) return;
    await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
  }
}

void testQ(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) => quietFonts(() => body(tester)));

void main() {
  for (final framesOk in [true, false]) {
    final how = framesOk ? 'with the clip' : 'frames missing: sign shakes';
    testQ('one road done, $how: the Wizard sign is refused', (tester) async {
      final r = await _rig(tester, ['magician_part'], framesOk: framesOk);
      await tester.pumpWidget(r.app());
      await _settle(tester);
      final routesBefore = List<String?>.of(r.rig.routes.names);

      await _tapSign(tester, true);
      await pumpFor(tester, 400);

      // The road did not open: no light path, no road clip, no route.
      expect(r.rig.routes.names, routesBefore);
      expect(find.byType(LightPathAnimation), findsNothing);
      expect(r.sounds, ['assets/audio/drop_ripple.mp3']);
      // The Dragon's line, word for word, in one bubble.
      expect(
          bubbleEntries(tester).map((e) => e.text), [_line('revisit_wizard')]);
      expect(_line('revisit_wizard'),
          'Whoa, apprentice! You have already been to the Wizard — your path is the other way.');
      if (framesOk) {
        expect(_clip, findsOneWidget);
        expect(tester.widget<PathClipPlayer>(_clip).frames.length, 34);
        expect(tester.widget<PathClipPlayer>(_clip).frames.first,
            'assets/images/crossroads/dragon_scold_01.webp');
        expect(tester.widget<PathClipPlayer>(_clip).fps, 6);
      } else {
        expect(_clip, findsNothing);
        expect(
            tester
                .widgetList<SignShake>(find.byType(SignShake))
                .where((s) => s.active),
            hasLength(1));
      }

      // A second tap while it runs does nothing: no new sound, clip or bubble.
      await _tapSign(tester, true);
      await _tapSign(tester, false);
      await pumpFor(tester, 200);
      expect(r.sounds, hasLength(1));
      expect(bubbleEntries(tester), hasLength(1));
      expect(r.rig.routes.names, routesBefore);

      // After the line and the clip the choice works again: same refusal.
      await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
      await pumpFor(tester, 7000);
      expect(_clip, findsNothing);
      await _tapSign(tester, true);
      await pumpFor(tester, 300);
      expect(r.sounds, hasLength(2));
      expect(
          bubbleEntries(tester).map((e) => e.text), [_line('revisit_wizard')]);
      await leaveWizard(tester);
    });
  }

  testQ('one road done: the other road is not refused', (tester) async {
    final r = await _rig(tester, ['magician_part'], framesOk: false);
    await tester.pumpWidget(r.app());
    await _settle(tester);
    await _tapSign(tester, false); // Baba Yaga is not done
    await pumpFor(tester, 300);
    expect(r.sounds, isEmpty);
    expect(bubbleEntries(tester).map((e) => e.text),
        isNot(contains(_line('revisit_yaga'))));
    await leaveWizard(tester);
  });

  testQ('the Yaga road with the Leshy, one road done', (tester) async {
    final r = await _rig(tester, ['herbal_base'], framesOk: true);
    await tester.pumpWidget(r.app());
    await _settle(tester);
    await _tapSign(tester, false);
    await pumpFor(tester, 400);
    expect(r.sounds, ['assets/audio/drop_ripple.mp3']);
    expect(bubbleEntries(tester).map((e) => e.text), [_line('revisit_yaga')]);
    expect(tester.widget<PathClipPlayer>(_clip).frames.first,
        'assets/images/crossroads/leshy_laugh_01.webp');
    await leaveWizard(tester);
  });

  testQ('the sound off: the refusal is silent but the line shows',
      (tester) async {
    final r = await _rig(tester, ['magician_part'], framesOk: false);
    await tester.runAsync(() => r.rig.audio.toggle());
    await tester.pumpWidget(r.app());
    await _settle(tester);
    await _tapSign(tester, true);
    await pumpFor(tester, 300);
    expect(r.sounds, isEmpty);
    expect(bubbleEntries(tester), hasLength(1));
    await leaveWizard(tester);
  });

  for (final road in [PathChoice.yaga, PathChoice.wizard]) {
    testQ('both done, $road: chop, the all line, nothing taken away',
        (tester) async {
      // The brew is already running (a reload after the start): since 25 Nov
      // a fresh start holds the signs through the arrival and the water step.
      final r = await _rig(tester, ['herbal_base', 'magician_part'],
          framesOk: false, met: true, phase: FinalePhase.brewStarted);
      await tester.pumpWidget(r.app());
      await _settle(tester);

      final score = r.journal.score;
      final carried = r.satchel.carried.map((e) => e.id).toList();
      final collected = [
        for (final id in ['herbal_base', 'magician_part'])
          r.satchel.isCollected(id),
      ];
      final routesBefore = List<String?>.of(r.rig.routes.names);
      r.sounds.clear();

      await _tapSign(tester, road == PathChoice.wizard);
      await pumpFor(tester, 400);

      expect(r.sounds, ['assets/audio/chop.mp3']);
      expect(bubbleEntries(tester).map((e) => e.text), [_line('revisit_all')]);
      expect(_line('revisit_all'),
          'Friend, you already have everything! Go back there and you will lose your points and your tinctures — and the book will never be made. Stay here.');
      expect(r.rig.routes.names, routesBefore);
      // Only a fairy-tale warning: score and satchel are the same.
      expect(r.journal.score, score);
      expect(r.satchel.carried.map((e) => e.id).toList(), carried);
      expect([
        for (final id in ['herbal_base', 'magician_part'])
          r.satchel.isCollected(id),
      ], collected);
      await leaveWizard(tester);
    });
  }
}
