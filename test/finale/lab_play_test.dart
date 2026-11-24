// The laboratory play flow (play-clear): the goal line of every step word for
// word from the data at both sizes, the telescope ring tap fallback giving
// the same result as a drag, the hint arrows, LabExit by step and nothing
// that glows without answering a tap.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/widgets/play/task_note.dart';
import 'package:hex_and_herb/data/finale_config.dart';
import 'package:hex_and_herb/data/play_clear_config.dart';
import 'package:hex_and_herb/data/slot_config.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/finale/lab_exit.dart';
import 'package:hex_and_herb/game/finale/lab_game.dart';
import 'package:hex_and_herb/game/finale/telescope_game.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/widgets/exit_question.dart';
import 'package:hex_and_herb/widgets/finale/telescope_view.dart';
import 'package:hex_and_herb/widgets/play/pulse_glow.dart';
import 'package:hex_and_herb/widgets/story_bubble.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/wizard_rig.dart';
import '../helpers/z_order.dart';

const Size _laptop = Size(1280, 800);
const Size _phone = Size(390, 844);

Map<String, dynamic> _json(String path) =>
    Map<String, dynamic>.from(jsonDecode(File(path).readAsStringSync()) as Map);

LabConfig _cfg() => LabConfig.fromJson(_json('assets/data/finale_lab.json'));
PlayClearConfig _play() =>
    PlayClearConfig.fromJson(_json('assets/data/play_clear.json'));

enum _At { table, telescope, done }

// Done means the vial and the Wizard's stones are both in the satchel (24 Nov:
// the stones chase comes after the vial).
ArtifactsState _satchel(bool part) => ArtifactsState.fromItems([
      ArtifactItem(
          id: 'magician_part',
          label: 'p',
          image: 'p',
          collected: part,
          gather: false),
      ArtifactItem(
          id: 'magician_stones',
          label: 's',
          image: 's',
          collected: part,
          gather: false),
    ]);

LabGame _game(LabConfig cfg, _At at) {
  final g = LabGame(cfg, MemoryKitchenLedger(), RecipeStore.forTesting());
  if (at != _At.table) {
    g.restore({
      'found': cfg.required,
      'penalised': <String>[],
      'vial': at == _At.done,
    });
  }
  return g;
}

Widget _lab(WizardRig rig, LabConfig cfg, _At at) => WizardLabScreen(
      lensClean: true,
      config: rig.cfg,
      random: Random(1),
      labConfig: cfg,
      labGame: _game(cfg, at),
      artifacts: _satchel(at == _At.done),
      progress: FinaleProgress.forTesting(),
      play: _play(),
    );

Finder _goal() => find.byType(TaskNote);

/// The visible card of the task note (the TaskNote itself fills the screen).
Finder _goalCard() => find.byKey(TaskNote.cardKey);

/// At the table the Wizard first sends the player to the book on his desk
/// (23 Nov); "Find them" on its page starts the search.
Future<void> _readBook(WidgetTester tester) async {
  await readLabBook(tester);
  await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _settle(WidgetTester tester) async {
  await tapThroughUntil(tester, () => _goal().evaluate().isNotEmpty);
  await tapThroughUntil(tester, () => bubbleEntries(tester).isEmpty);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final cfg = _cfg();
  final play = _play();
  final goals = {
    _At.table: cfg.text('goal_table'),
    _At.telescope: cfg.text('goal_telescope'),
    _At.done: play.text('goal_done'),
  };

  test('the goal texts are the author words', () {
    expect(cfg.text('goal_book'),
        "Open the book on the Wizard's desk and read what you need.");
    expect(goals[_At.table],
        'Find the real lemon, flaxseed oil and honey. Each one hides among look-alikes!');
    expect(goals[_At.telescope],
        'Tap the telescope: first wipe the dusty lens, then turn the rings to catch the starlight.');
    expect(goals[_At.done], 'Done! Go back to the crossroads.');
  });

  for (final size in [_laptop, _phone]) {
    for (final at in _At.values) {
      testWidgets('goal line at ${at.name}, ${size.width.toInt()} wide',
          (tester) async {
        final rig = await makeWizardRig(tester, size);
        await tester.pumpWidget(wizardApp(_lab(rig, cfg, at), rig));
        await _settle(tester);
        if (at == _At.table) {
          expect(tester.widget<TaskNote>(_goal()).body, cfg.text('goal_book'));
          await _readBook(tester);
        }
        expect(tester.widget<TaskNote>(_goal()).body, goals[at]);
        // Shown in full under the top bar, inside the screen.
        expect(find.text(goals[at]!, findRichText: true), findsOneWidget);
        final r = tester.getRect(_goalCard());
        expect(r.top, greaterThanOrEqualTo(TopBar.barHeight));
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(size.width));
        expect(r.bottom, lessThanOrEqualTo(size.height));
        expect(tester.takeException(), isNull);
        await leaveWizard(tester);
      });
    }
  }

  for (final size in [_laptop, _phone]) {
    testWidgets(
        'the goal line is above an open bubble, ${size.width.toInt()} wide',
        (tester) async {
      final rig = await makeWizardRig(tester, size);
      await tester.pumpWidget(wizardApp(_lab(rig, cfg, _At.table), rig));
      await tapThroughUntil(tester, () => _goal().evaluate().isNotEmpty);
      // The Wizard asks for the three things as the goal line shows.
      await pumpUntil(tester, () => bubbleEntries(tester).isNotEmpty, 6000,
          step: 50);
      expect(bubbleEntries(tester), isNotEmpty);
      expect(paintsAbove(_goal(), find.byType(BubbleStage)), isTrue);
      expect(paintsAbove(find.byType(TopBar), _goal()), isTrue);
      await leaveWizard(tester);
    });
  }

  group('LabExit by step', () {
    for (final at in _At.values) {
      testWidgets('leaving at ${at.name}', (tester) async {
        final rig = await makeWizardRig(tester, _laptop);
        final navKey = GlobalKey<NavigatorState>();
        await tester
            .pumpWidget(wizardApp(const Scaffold(), rig, navKey: navKey));
        final result = <Object?>[];
        navKey.currentState!
            .push<Object?>(
                MaterialPageRoute<Object?>(builder: (_) => _lab(rig, cfg, at)))
            .then(result.add);
        await tester.pump(const Duration(milliseconds: 600));
        await _settle(tester);
        await tester.tap(find.byType(ExitDoorButton));
        await tester.pump(const Duration(milliseconds: 200));
        // Done: the door leads straight out, no question (19 Nov).
        if (at != _At.done) {
          await tester.tap(find.byKey(ExitQuestion.yesKey));
        } else {
          expect(find.byKey(ExitQuestion.yesKey), findsNothing);
        }
        await pumpFor(tester, 1500, step: 100);
        expect(
            result, [at == _At.done ? LabExit.leftWithEssence : LabExit.left]);
        await leaveWizard(tester);
      });
    }
  });

  for (final at in _At.values) {
    testWidgets('only usable things glow at ${at.name}', (tester) async {
      final rig = await makeWizardRig(tester, _laptop);
      await tester.pumpWidget(wizardApp(_lab(rig, cfg, at), rig));
      await _settle(tester);
      final allowed = {
        // Only the book on his desk (23 Nov); the things lie hidden in the
        // room and nothing gives them away.
        _At.table: {'lab_table_book_glow'},
        _At.telescope: {'lab_telescope_glow'},
        _At.done: {'lab_door_pulse', 'lab_bar_door_pulse'},
      }[at]!;
      final glowing = <String>{
        for (final p in tester.widgetList<PulseGlow>(find.byType(PulseGlow)))
          if (p.active) (p.key! as ValueKey<String>).value,
      };
      expect(glowing, allowed);
      // Each glowing thing answers a tap.
      if (at == _At.telescope) {
        await tester.tap(find.byKey(const Key('lab_telescope_zone')),
            warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(TelescopeView), findsOneWidget);
      }
      await leaveWizard(tester);
    });
  }

  group('telescope rings', () {
    Future<TelescopeGame> pumpView(
        WidgetTester tester, List<int> solved) async {
      await tester.binding.setSurfaceSize(_laptop);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final game = TelescopeGame(start: cfg.telescopeStart);
      await tester.pumpWidget(LanguageScope(
          notifier: LanguageState(),
          child: MaterialApp(
            home: Scaffold(
              body: TelescopeView(
                game: game,
                stars: cfg.stars,
                vialLabel: cfg.text('vial_label'),
                ringTapDeg: cfg.ringTapDeg,
                onClose: () {},
                onSolved: () => solved.add(1),
              ),
            ),
          )));
      await tester.pump();
      return game;
    }

    Offset ringPoint(WidgetTester tester, int ring) {
      final stage = tester.getRect(find.byKey(TelescopeView.stageKey));
      final r = ring == 0 ? 0.33 : 0.39;
      return stage.center + Offset(0, -stage.width * r);
    }

    testWidgets('taps turn each ring to the top, the same as a drag',
        (tester) async {
      final solved = <int>[];
      final game = await pumpView(tester, solved);
      // The arrows are a hint after the second time-up only (wizard-lab-play).
      expect(find.byKey(TelescopeView.arrowsKey), findsNothing);
      // The drag result for the same turn (0.5 degree per pixel).
      final dragged = TelescopeGame(start: cfg.telescopeStart)
        ..dragRing(0, -cfg.telescopeStart[0])
        ..dragRing(1, -cfg.telescopeStart[1]);
      for (var i = 0; i < 10 && !game.solved; i++) {
        for (final ring in [0, 1]) {
          await tester.tapAt(ringPoint(tester, ring));
          await tester.pump(const Duration(milliseconds: 50));
        }
      }
      expect(game.solved, isTrue);
      expect(game.inner, closeTo(dragged.inner, 1e-9));
      expect(game.outer, closeTo(dragged.outer, 1e-9));
      // The same ending as a drag: the reveal runs and reports once.
      await pumpFor(tester, TelescopeView.revealMs + 200, step: 100);
      expect(solved, [1]);
      expect(find.byKey(TelescopeView.arrowsKey), findsNothing);
    });

    testWidgets('one tap is one step towards the top', (tester) async {
      final game = await pumpView(tester, <int>[]);
      final before = game.inner;
      await tester.tapAt(ringPoint(tester, 0));
      await tester.pump();
      expect(
          game.inner,
          closeTo(
              before + TelescopeView.tapTurn(before, cfg.ringTapDeg), 1e-9));
      expect(game.inner.abs(), lessThan(before.abs()));
      expect(game.outer, cfg.telescopeStart[1], reason: 'the other ring stays');
    });

    test('tapTurn never overshoots the top', () {
      expect(TelescopeView.tapTurn(70, 30), -30);
      expect(TelescopeView.tapTurn(-110, 30), 30);
      expect(TelescopeView.tapTurn(10, 30), -10);
      expect(TelescopeView.tapTurn(-4, 30), 4);
      expect(TelescopeView.tapTurn(0, 30), 0);
    });
  });

  test('slot config for the two table drawings exists', () async {
    final slots = SlotConfig.fromJson(_json('assets/data/finale_slots.json'));
    expect(slots.pathOf('flaxseed_oil_bottle'),
        'assets/images/finale/flaxseed_oil_bottle.webp');
    expect(slots.pathOf('maple_syrup_jar'),
        'assets/images/finale/maple_syrup_jar.webp');
  });
}
