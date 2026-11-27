// The hut herb hunt on screen: goal line per step, the first-entry intro and
// Herbarium, the cat's eyes, decoy bubbles, finding a herb and taps that miss.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/play_clear_config.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/data/yaga_kitchen_config.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/hut_exit.dart';
import 'package:hex_and_herb/game/hut_hit.dart';
import 'package:hex_and_herb/game/hut_steps.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/yaga_hut_screen.dart';
import 'package:hex_and_herb/widgets/book_overlay.dart';
import 'package:hex_and_herb/widgets/fly_to_book.dart';
import 'package:hex_and_herb/widgets/play/cat_eyes.dart';
import 'package:hex_and_herb/widgets/play/goal_line_bar.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';
import 'package:hex_and_herb/widgets/play/item_strip.dart';
import 'package:hex_and_herb/widgets/exit_question.dart';
import 'package:hex_and_herb/widgets/play/mortar_panel.dart';
import 'package:hex_and_herb/widgets/play/pulse_glow.dart';
import 'package:hex_and_herb/widgets/play/task_note.dart';
import 'package:hex_and_herb/widgets/apprentice_hands.dart';
import 'package:hex_and_herb/widgets/yaga_guide_figure.dart';
import 'package:hex_and_herb/widgets/story_bubble.dart';

import '../helpers/kitchen_rig.dart';
import '../helpers/quiet_fonts.dart';
import '../helpers/road_rig.dart';
import '../helpers/wizard_rig.dart' show allText, bubbleEntries;
import '../helpers/z_order.dart';

const Size _laptop = Size(1280, 800);
const Size _phone = Size(390, 844);

const String _enterWho = "Fee-fi... who's there? Who dares to sneak into my hut?";
const String _enterReply =
    "Good evening, Grandmother Yaga! I'm the Academy apprentice. The Water Spirit is sick, and I need herbs for his elixir.";
const String _enterBook =
    'The Water Spirit, you say? Hmph. Well, since you asked politely... My book is on the table — go and look.';
const String _taskDone = "Take ginger, turmeric and aloe from Baba Yaga's table.";
const String _enterDeal =
    'Only nothing in my hut is free! My back aches, and the herbs hang right under the ceiling. Find me thyme, marjoram and rosemary: half for my back, half for your Water Spirit.';
const Map<String, String> _decoyText = {
  'dill': 'Dill? That is for pickles, not for a Water Spirit!',
  'garlic': 'Garlic? Are you hunting vampires or curing a Water Spirit?!',
  'hops': "Hops are for the Leshy's beer. Put them back.",
  'wormwood': 'Wormwood! Bitter as my mother-in-law. Not that one.',
};

class _Rig {
  _Rig(this.kc, this.steps, this.ledger, this.audio, this.sounds, this.play);
  final YagaKitchenConfig kc;
  final HutSteps steps;
  final MemoryKitchenLedger ledger;
  final AudioState audio;
  final List<String> sounds;
  final PlayClearConfig play;
}

YagaRoadConfig _road() => YagaRoadConfig.fromJson(Map<String, dynamic>.from(
    jsonDecode(File('assets/data/scenes/yaga_road.json').readAsStringSync())
        as Map));

/// Puts the hut on screen. [steps] lets a test bring its own state; by
/// default the intro was seen, so the hunt starts at once.
Future<_Rig> _pumpHut(
  WidgetTester tester,
  Size size, {
  bool introSeen = true,
  bool soundOn = true,
  _Rig? again,
  void Function(HutSteps)? prepare,
  void Function(HutExit?)? onResult,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await prepareRoad(tester);
  BookOverlay.resetForTesting();
  final kc = (await tester.runAsync(() => YagaKitchenConfig.load()))!;
  final play = PlayClearConfig.fromJson(
      jsonDecode(File('assets/data/play_clear.json').readAsStringSync()));
  final ledger = again?.ledger ?? MemoryKitchenLedger(5);
  final steps = again?.steps ?? HutSteps(kc.hunt, ledger);
  if (again == null) {
    if (introSeen) steps.markIntroSeen();
    prepare?.call(steps);
  }
  final audio = again?.audio ?? AudioState();
  if (again == null && !soundOn) await tester.runAsync(audio.toggle);
  final sounds = again?.sounds ?? <String>[];
  await tester.runAsync(() async {
    await StoryData.instance.load();
    await VoiceService.instance.load();
  });
  final hut = YagaHutScreen(
    config: _road(),
    kitchen: kc,
    steps: steps,
    play: play,
    onSound: sounds.add,
  );
  await tester.pumpWidget(LanguageScope(
    notifier: LanguageState(),
    child: AudioStateScope(
      notifier: audio,
      child: MaterialApp(
        // With onResult the hut is a pushed route, so it can pop its result.
        home: onResult == null
            ? hut
            : Builder(
                builder: (context) => TextButton(
                  key: const Key('launch_hut'),
                  onPressed: () async => onResult(await Navigator.of(context)
                      .push<HutExit>(MaterialPageRoute(builder: (_) => hut))),
                  child: const Text('go'),
                ),
              ),
      ),
    ),
  ));
  if (onResult != null) {
    await tester.tap(find.byKey(const Key('launch_hut')));
    await tester.pump(const Duration(seconds: 1));
  }
  await tester.pump(const Duration(milliseconds: 100));
  return _Rig(kc, steps, ledger, audio, sounds, play);
}

/// A later visit starts with the task note folded: open it.
Future<void> _openNote(WidgetTester tester) async {
  final tab = find.byKey(TaskNote.tabKey);
  if (tab.evaluate().isEmpty) return;
  await tester.tap(tab);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _leave(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

/// Waits for the glide of a narrow screen to end.
Future<void> _settle(WidgetTester tester, [int ms = 6000]) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

PictureMap _map(WidgetTester tester, Size size, YagaKitchenConfig kc) {
  final image = tester.widget<Image>(find.byKey(const Key('hut_picture')));
  return PictureMap(size, image.alignment.resolve(TextDirection.ltr), kc.picture);
}

Offset _zoneAt(WidgetTester tester, Size size, _Rig rig, String id) =>
    _map(tester, size, rig.kc).toScreen(rig.kc.hunt.zone(id)!.rect.center);

/// A picture point that is no zone and no door.
Offset _emptyAt(WidgetTester tester, Size size, _Rig rig) =>
    _map(tester, size, rig.kc).toScreen(const Offset(860, 260));

Future<void> _tapMouse(WidgetTester tester, Offset at) async {
  final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await g.addPointer(location: at);
  await g.down(at);
  await g.up();
  await g.removePointer();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _tapTouch(WidgetTester tester, Offset at) async {
  await tester.tapAt(at);
  await tester.pump(const Duration(milliseconds: 50));
}

CatEyesState _cat(WidgetTester tester) =>
    tester.widget<CatEyes>(find.byKey(const Key('hut_cat_eyes'))).state;

List<BubbleEntry> _talk(WidgetTester tester) =>
    bubbleEntries(tester).where((e) => e.speaker == 'yaga_hut').toList();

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the task note', () {
    const tasks = {
      HutStep.herbHunt:
          'Find the three herbs from the book under the ceiling. Listen to the cat: it purrs near the right ones.',
      HutStep.mortar:
          'Grind the herbs with the pestle: draw circles in the stone bowl.',
      HutStep.done: _taskDone,
    };
    for (final size in [_laptop, _phone]) {
      for (final step in HutStep.values) {
        testWidgets('${step.name} at ${size.width.toInt()}x${size.height.toInt()}',
            (tester) async {
          await quietFonts(() async {
            final rig = await _pumpHut(tester, size, prepare: (s) {
              if (step == HutStep.mortar) _toMortar(s);
              if (step == HutStep.done) _toDone(s);
            });
            await tester.pump(const Duration(milliseconds: 600));
            expect(rig.steps.step, step);
            expect(find.byKey(TaskNote.tabKey), findsOneWidget,
                reason: 'a later visit: the note is folded');
            await _openNote(tester);
            expect(allText(tester), contains('Task'));
            expect(allText(tester), contains(tasks[step]!));
            // The old goal line and the old strip are gone.
            expect(find.byType(GoalLineBar), findsNothing);
            expect(find.byKey(const ValueKey('hut_strip_bottom')), findsNothing);
            expect(find.byType(ItemStrip),
                step == HutStep.herbHunt ? findsOneWidget : findsNothing);
            await _leave(tester);
          });
        });
      }
    }
  });

  for (final size in [_laptop, _phone]) {
    testWidgets('the note is above an open bubble, under the top bar '
        '(${size.width.toInt()}x${size.height.toInt()})', (tester) async {
      await quietFonts(() async {
        await _pumpHut(tester, size, prepare: _toMortar);
        await tester.pump(const Duration(milliseconds: 600));
        await _openNote(tester);
        expect(_talk(tester), isNotEmpty, reason: 'a bubble is open');
        expect(paintsAbove(find.byType(TaskNote), find.byType(BubbleStage)),
            isTrue);
        expect(paintsAbove(find.byType(TopBar), find.byType(TaskNote)), isTrue);
        await _leave(tester);
      });
    });
  }

  group('a later visit', () {
    testWidgets('no entrance: Baba Yaga stands there, the hunt runs, the note '
        'is folded', (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop);
        await _settle(tester, 1500);
        expect(find.byKey(YagaGuideFigure.figureKey), findsOneWidget);
        expect(_talk(tester), isEmpty);
        expect(BookOverlay.isOpen, isFalse);
        expect(find.byKey(TaskNote.tabKey), findsOneWidget);
        expect(find.byKey(const Key('hut_book_pulse')), findsNothing);
        await _tapMouse(tester, _zoneAt(tester, _laptop, rig, 'rosemary'));
        expect(rig.steps.found, {'rosemary'});
        await _leave(tester);
      });
    });
  });

  group('first entry', () {
    for (final size in [_laptop, _phone]) {
      testWidgets('empty hut, creak, Baba Yaga, the hands, the book, the note '
          '(${size.width.toInt()}x${size.height.toInt()})', (tester) async {
        await quietFonts(() async {
          final rig = await _pumpHut(tester, size, introSeen: false);
          // Empty hut: no Baba Yaga, no note, the hunt waits.
          expect(find.byKey(YagaGuideFigure.figureKey), findsNothing);
          expect(find.byType(TaskNote), findsNothing);
          expect(find.byKey(const Key('hut_cat_eyes')), findsOneWidget);
          await tester.pump(const Duration(milliseconds: 500));
          expect(rig.sounds, isNot(contains('creak')));
          await _tapMouse(tester, _zoneAt(tester, size, rig, 'thyme'));
          expect(rig.steps.found, isEmpty, reason: 'no hunt before the book');
          // After about a second the door creaks and she comes in.
          await tester.pump(const Duration(milliseconds: 700));
          expect(rig.sounds.where((k) => k == 'creak'), hasLength(1));
          expect(find.byKey(YagaGuideFigure.figureKey), findsOneWidget);
          await _settle(tester, 2500);
          // She asks who is there.
          expect(_talk(tester).map((e) => e.text), [_enterWho]);
          // 19 Nov: she speaks first; the hands come after her words.
          expect(find.byType(ApprenticeHands), findsNothing);
          // Her bubble ends: the apprentice answers.
          _talk(tester).single.onDone();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          expect(find.byType(ApprenticeHands), findsOneWidget);
          final reply = bubbleEntries(tester)
              .where((e) => e.text == _enterReply)
              .toList();
          expect(reply, hasLength(1));
          expect(reply.single.anchor.side, 'player');
          expect(reply.single.anchor.y, lessThan(1),
              reason: 'the tail points at the hands, above the bottom edge');
          reply.single.onDone();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
          // The hands slide out; she points at the book.
          expect(find.byType(ApprenticeHands), findsNothing);
          expect(_talk(tester).map((e) => e.text), [_enterBook]);
          expect(find.byKey(const Key('hut_book_pulse')), findsNothing);
          _talk(tester).single.onDone();
          await tester.pump();
          // Her deal: nothing is free, half of the herbs for her back.
          expect(_talk(tester).map((e) => e.text), [_enterDeal]);
          expect(find.byKey(const Key('hut_book_pulse')), findsNothing);
          _talk(tester).single.onDone();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          // The book pulses with its hint; the note is not there yet.
          expect(tester
              .widget<PulseGlow>(find.byKey(const Key('hut_book_pulse')))
              .active, isTrue);
          expect(find.text('Tap the book'), findsOneWidget);
          expect(find.byType(TaskNote), findsNothing);
          expect(rig.steps.introSeen, isFalse);
          // Baba Yaga does not cover the book (checked in the property test);
          // tapping the book opens the note and starts the hunt.
          final book = _map(tester, size, rig.kc).rectToScreen(rig.kc.tableBook);
          await _tapMouse(tester, book.center);
          await tester.pump(const Duration(milliseconds: 600));
          // Her herbal opens (the Herbarium page); "Find them" closes it.
          for (var i = 0; i < 20 && find.text('Find them').evaluate().isEmpty; i++) {
            await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 30)));
            await tester.pump(const Duration(milliseconds: 100));
          }
          await tester.tap(find.text('Find them'));
          await tester.pump(const Duration(milliseconds: 600));
          expect(rig.steps.introSeen, isTrue);
          expect(find.byKey(TaskNote.cardKey), findsOneWidget);
          expect(allText(tester), contains('Task'));
          expect(allText(tester), contains('Find the three herbs from the book'));
          expect(find.text('You can drag this note anywhere or fold it up.'),
              findsOneWidget);
          expect(find.byKey(const Key('hut_book_pulse')), findsNothing);
          await _settle(tester, 500);
          await _tapMouse(tester, _zoneAt(tester, size, rig, 'thyme'));
          expect(rig.steps.found, {'thyme'});
          await _leave(tester);
        });
      });
    }
    testWidgets('leaving before the book is tapped repeats the entrance',
        (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop, introSeen: false);
        await _settle(tester, 4000);
        expect(_talk(tester).map((e) => e.text), [_enterWho]);
        await _leave(tester);
        expect(rig.steps.introSeen, isFalse);
        await _pumpHut(tester, _laptop, again: rig);
        expect(find.byKey(YagaGuideFigure.figureKey), findsNothing);
        await _settle(tester, 4000);
        expect(_talk(tester).map((e) => e.text), [_enterWho]);
        await _leave(tester);
      });
    });
  });

  group('one Baba Yaga bubble at a time', () {
    // Property: after any sequence of lines (decoy answers, idle lines) at
    // most one bubble of Baba Yaga is on the screen. 12 seeded sequences.
    testWidgets('after any sequence of her lines at most one bubble is open',
        (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop);
        await _settle(tester, 1500);
        const decoys = ['wormwood', 'garlic', 'dill', 'hops'];
        for (var seed = 0; seed < 12; seed++) {
          final random = math.Random(seed);
          for (var i = 0; i < 12; i++) {
            if (random.nextInt(4) == 0) {
              // Quiet for a while: her idle line comes.
              await tester.pump(Duration(milliseconds: 6000 + random.nextInt(4000)));
            } else {
              final id = decoys[random.nextInt(decoys.length)];
              await _tapMouse(tester, _zoneAt(tester, _laptop, rig, id));
              await tester.pump(Duration(milliseconds: random.nextInt(2500)));
            }
            expect(_talk(tester).length, lessThanOrEqualTo(1),
                reason: 'seed $seed step $i');
          }
        }
        await _leave(tester);
      });
    });
  });

  group('the task note', () {
    testWidgets('drag, fold, open again; taps beside it reach the bundles',
        (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop);
        await _settle(tester, 1500);
        await _openNote(tester);
        final card = find.byKey(TaskNote.cardKey);
        final before = tester.getTopLeft(card);
        await tester.drag(find.text('Task'), const Offset(-300, -200));
        await tester.pump();
        expect(tester.getTopLeft(card) - before, const Offset(-300, -200));
        // Folded and open again: the place stays.
        final at = tester.getTopLeft(card);
        await tester.tap(find.byKey(TaskNote.foldKey));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(card, findsNothing);
        expect(tester.getTopLeft(find.byKey(TaskNote.tabKey)), at);
        await tester.tap(find.byKey(TaskNote.tabKey));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.getTopLeft(card), at);
        // The note covers none of the picture beside it.
        await _tapMouse(tester, _zoneAt(tester, _laptop, rig, 'rosemary'));
        expect(rig.steps.found, {'rosemary'});
        await _leave(tester);
      });
    });
  });

  group('the cat', () {
    Future<void> hover(WidgetTester tester, TestGesture g, Offset at) async {
      await g.moveTo(at);
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('green over a right bundle, narrowed over a decoy, normal '
        'over a found one and over nothing', (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop);
        await _settle(tester, 4500);
        final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await g.addPointer(location: Offset.zero);
        addTearDown(g.removePointer);
        expect(_cat(tester), CatEyesState.normal);
        await hover(tester, g, _zoneAt(tester, _laptop, rig, 'thyme'));
        expect(_cat(tester), CatEyesState.pleased);
        await hover(tester, g, _zoneAt(tester, _laptop, rig, 'garlic'));
        expect(_cat(tester), CatEyesState.wary);
        await hover(tester, g, _emptyAt(tester, _laptop, rig));
        expect(_cat(tester), CatEyesState.normal);
        // Once found, the same bundle gives the normal look and no purr.
        rig.steps.tapBundle('thyme');
        await tester.pump(const Duration(milliseconds: 100));
        rig.sounds.clear();
        await hover(tester, g, _zoneAt(tester, _laptop, rig, 'thyme'));
        expect(_cat(tester), CatEyesState.normal);
        expect(rig.sounds, isEmpty);
        await _leave(tester);
      });
    });

    testWidgets('the purr plays once per entry and never while the sound is '
        'off', (tester) async {
      await quietFonts(() async {
        for (final on in [true, false]) {
          final rig = await _pumpHut(tester, _laptop, soundOn: on);
          await _settle(tester, 4500);
          final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
          await g.addPointer(location: Offset.zero);
          final thyme = _zoneAt(tester, _laptop, rig, 'thyme');
          await hover(tester, g, thyme);
          await hover(tester, g, thyme + const Offset(2, 2));
          expect(rig.sounds, on ? ['purr'] : isEmpty);
          // The look still changes with the sound off.
          expect(_cat(tester), CatEyesState.pleased);
          await hover(tester, g, _emptyAt(tester, _laptop, rig));
          await hover(tester, g, thyme);
          expect(rig.sounds, on ? ['purr', 'purr'] : isEmpty);
          await g.removePointer();
          await _leave(tester);
        }
      });
    });

    testWidgets('touch: the first tap only shows the cat, the second counts, '
        'another tap resets', (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop);
        await _settle(tester, 4500);
        final thyme = _zoneAt(tester, _laptop, rig, 'thyme');
        await _tapTouch(tester, thyme);
        expect(rig.steps.found, isEmpty);
        expect(_cat(tester), CatEyesState.pleased);
        expect(rig.sounds, ['purr']);

        // Another tap anywhere resets the first-tap state.
        await _tapTouch(tester, _emptyAt(tester, _laptop, rig));
        expect(_cat(tester), CatEyesState.normal);
        await _tapTouch(tester, thyme);
        expect(rig.steps.found, isEmpty, reason: 'a first tap again');

        // A decoy in between resets it too.
        await _tapTouch(tester, _zoneAt(tester, _laptop, rig, 'dill'));
        await _tapTouch(tester, thyme);
        expect(rig.steps.found, isEmpty);

        await _tapTouch(tester, thyme);
        expect(rig.steps.found, {'thyme'});
        await _leave(tester);
      });
    });
  });

  group('decoy bubbles', () {
    testWidgets('four lines word for word, no close button, 2 s, replaced by '
        'a newer one, never blocking', (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop);
        await _settle(tester, 4500);
        rig.ledger.score = 50;
        final before = rig.ledger.score;
        for (final id in ['dill', 'garlic', 'hops', 'wormwood']) {
          await _tapMouse(tester, _zoneAt(tester, _laptop, rig, id));
          final talk = _talk(tester);
          expect(talk, hasLength(1), reason: 'one decoy bubble at a time');
          expect(talk.single.text, _decoyText[id]);
          expect(talk.single.showClose, isFalse);
          expect(talk.single.autoCloseMs, 2000);
          // The next tap lands at once and replaces the bubble.
        }
        // 27 Nov: every decoy touch costs 5, the same as a right herb pays.
        expect(rig.ledger.score, before - 20);
        // The same decoy again: the bubble shows again and costs 5 again.
        await _tapMouse(tester, _zoneAt(tester, _laptop, rig, 'dill'));
        expect(_talk(tester).single.text, _decoyText['dill']);
        expect(rig.ledger.score, before - 25);

        // It closes by itself after 2 s (plus or minus 0.2 s).
        var ms = 0;
        while (_talk(tester).isNotEmpty && ms < 4000) {
          await tester.pump(const Duration(milliseconds: 50));
          ms += 50;
        }
        expect(ms, inInclusiveRange(1800, 2300));
        await _leave(tester);
      });
    });

    testWidgets('a decoy never takes the score below zero', (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop, prepare: (_) {});
        rig.ledger.score = 0;
        await _settle(tester, 4500);
        await _tapMouse(tester, _zoneAt(tester, _laptop, rig, 'hops'));
        expect(rig.ledger.score, 0);
        expect(_talk(tester).single.text, _decoyText['hops']);
        await _leave(tester);
      });
    });
  });

  group('finding a herb', () {
    testWidgets('chime once, a fly to the strip, +5 and the herb text, a '
        'repeat tap does nothing, the third moves to the mortar',
        (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop);
        await _settle(tester, 4500);
        final thyme = _zoneAt(tester, _laptop, rig, 'thyme');
        await _tapMouse(tester, thyme);
        expect(rig.sounds, ['chime']);
        expect(rig.steps.found, {'thyme'});
        final event = rig.ledger.events.single;
        expect([event.points, event.text], [5, 'Herb found: Thyme']);
        expect(rig.ledger.score, 10);
        expect(find.byType(FlyToBook), findsOneWidget);

        // Tapped again while it flies: nothing changes.
        await tester.pump(const Duration(milliseconds: 100));
        await _tapMouse(tester, thyme);
        expect(rig.ledger.events, hasLength(1));
        expect(rig.sounds, ['chime']);
        expect(find.byType(FlyToBook), findsOneWidget);

        // The fly lasts 400 to 800 ms.
        await tester.pump(const Duration(milliseconds: 900));
        expect(find.byType(FlyToBook), findsNothing);
        await _tapMouse(tester, thyme);
        expect(rig.ledger.events, hasLength(1));
        expect(rig.sounds, ['chime']);
        expect(find.byType(FlyToBook), findsNothing);
        expect(rig.steps.step, HutStep.herbHunt);

        await _tapMouse(tester, _zoneAt(tester, _laptop, rig, 'marjoram'));
        await _tapMouse(tester, _zoneAt(tester, _laptop, rig, 'rosemary'));
        expect(rig.steps.step, HutStep.mortar);
        expect(rig.ledger.events.map((e) => e.text), [
          'Herb found: Thyme',
          'Herb found: Marjoram',
          'Herb found: Rosemary',
        ]);
        await _leave(tester);
      });
    });
  });

  group('taps that miss', () {
    testWidgets('outside the seven zones nothing changes', (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop);
        await _settle(tester, 4500);
        final spots = [
          _emptyAt(tester, _laptop, rig),
          _map(tester, _laptop, rig.kc).toScreen(const Offset(300, 400)),
          _map(tester, _laptop, rig.kc).toScreen(const Offset(1300, 300)),
        ];
        for (final at in spots) {
          await _tapMouse(tester, at);
          await _tapTouch(tester, at);
        }
        expect(rig.steps.found, isEmpty);
        expect(rig.steps.penalised, isEmpty);
        expect(rig.ledger.events, isEmpty);
        expect(rig.sounds, isEmpty);
        expect(_talk(tester), isEmpty);
        expect(rig.steps.step, HutStep.herbHunt);
        await _leave(tester);
      });
    });
  });

  group('the mortar step', () {
    const start = 'Round and round, child. Like stirring porridge.';

    Future<void> circle(WidgetTester tester, Size size) async {
      final box = MortarPanel.mortarRect(size);
      final c = Offset(box.center.dx, box.top + box.height * MortarPanel.cavityY);
      final r = box.width * 0.2;
      Offset at(double deg) =>
          c + Offset(math.cos(deg * math.pi / 180), math.sin(deg * math.pi / 180)) * r;
      final g = await tester.startGesture(at(0));
      for (var d = 10.0; d <= 360; d += 10) {
        await g.moveTo(at(d));
      }
      await g.up();
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('opens exactly at the third herb, with the goal line, the '
        'bubble and the camera at the table', (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop);
        await _settle(tester, 4500);
        expect(find.byType(MortarPanel), findsNothing);
        for (final id in ['thyme', 'marjoram']) {
          await _tapMouse(tester, _zoneAt(tester, _laptop, rig, id));
          await tester.pump(const Duration(seconds: 1));
          expect(find.byType(MortarPanel), findsNothing);
        }
        await _tapMouse(tester, _zoneAt(tester, _laptop, rig, 'rosemary'));
        await tester.pump(const Duration(milliseconds: 1100));
        expect(rig.steps.step, HutStep.mortar);
        expect(find.byType(MortarPanel), findsOneWidget);
        await _openNote(tester);
        expect(allText(tester), contains('Grind the herbs with the pestle: draw circles in the stone bowl.'));
        expect(_talk(tester).map((e) => e.text), contains(start));
        final image = tester.widget<Image>(find.byKey(const Key('hut_picture')));
        expect((image.alignment as Alignment).x, closeTo(0, 0.01),
            reason: 'the view is at tableViewX 0.5');
        await _leave(tester);
      });
    });

    testWidgets('a restored mortar step opens the panel', (tester) async {
      await quietFonts(() async {
        await _pumpHut(tester, _phone, prepare: _toMortar);
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(MortarPanel), findsOneWidget);
        await _leave(tester);
      });
    });

    testWidgets('ten taps reach done and play the grind sound each time',
        (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop, prepare: _toMortar);
        // The bubble slides off the mortar first; taps land on the mortar.
        await _settle(tester, 2000);
        final at = MortarPanel.mortarRect(_laptop).center;
        for (var i = 0; i < 10; i++) {
          expect(rig.steps.step, HutStep.mortar);
          await _tapTouch(tester, at);
        }
        expect(rig.steps.step, HutStep.done);
        expect(rig.sounds.where((k) => k == 'grind'), hasLength(10));
        await _leave(tester);
      });
    });

    testWidgets('ten circles reach done, the same result as taps',
        (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _phone, prepare: _toMortar);
        await _settle(tester, 2000);
        for (var i = 0; i < 10; i++) {
          expect(rig.steps.step, HutStep.mortar);
          expect(rig.steps.grindSteps, i);
          await circle(tester, _phone);
        }
        expect(rig.steps.step, HutStep.done);
        expect(rig.steps.grindSteps, 10);
        await _leave(tester);
      });
    });
  });

  group('the hut done flow', () {
    const doneText =
        'Now that smells right! Not bad, apprentice — you did not even break my pestle. Here — ginger, turmeric and aloe from my own shelf. Take it all to the crossroads.';

    Future<void> grindAll(WidgetTester tester, Size size, {int times = 10}) async {
      final at = MortarPanel.mortarRect(size).center;
      for (var i = 0; i < times; i++) {
        await _tapTouch(tester, at);
      }
    }

    Future<void> leaveByDoor(WidgetTester tester, YagaKitchenConfig kc) async {
      await tester.tap(find.byKey(ExitDoorButton.buttonKey));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Back to the crossroads?'), findsOneWidget);
      await tester.tap(find.text('Yes'));
      await tester.pump(const Duration(seconds: 1));
    }

    for (final size in [_laptop, _phone]) {
      testWidgets('a done hut shows the goal line and the door pulse on the '
          'first frame, and the door stays tappable '
          '(${size.width.toInt()}x${size.height.toInt()})', (tester) async {
        await quietFonts(() async {
          final rig = await _pumpHut(tester, size, prepare: _toDone);
          expect(rig.steps.step, HutStep.done);
          await tester.pump(const Duration(milliseconds: 600));
          await _openNote(tester);
          expect(allText(tester), contains(_taskDone));
          // 18 Nov: the gifts first; no door glow before everything is done.
          expect(find.byKey(const Key('hut_door_pulse')), findsNothing);
          await tester.pump(const Duration(milliseconds: 1000)); // the view glides to the gifts
          for (final id in ['ginger', 'turmeric', 'aloe']) {
            expect(find.byKey(Key('hut_gift_$id')), findsOneWidget);
            await tester.tap(find.byKey(Key('hut_gift_$id')));
            await tester.pump(const Duration(milliseconds: 300));
          }
          expect(rig.steps.giftsDone, isTrue);
          expect(rig.ledger.events.where((e) => e.id.startsWith('yaga_got_gin')),
              hasLength(1));
          await tester.pump(const Duration(milliseconds: 1000));
          // Baba Yaga gives the yarn ball; it stays in the palms until the
          // apprentice taps it (19 Nov): all done (0 points).
          final yarn = _talk(tester).where((e) => e.text.contains('yarn ball'));
          expect(yarn, hasLength(1));
          yarn.single.onDone();
          // It flies 900 ms, then lies in the palms.
          await tester.pump(const Duration(milliseconds: 1000));
          expect(rig.steps.finished, isFalse, reason: 'the ball waits in the palms');
          expect(find.byKey(const Key('held_yarn')), findsOneWidget);
          await tester.tap(find.byKey(const Key('held_yarn')));
          await tester.pump(const Duration(milliseconds: 300));
          expect(rig.steps.finished, isTrue);
          // She raises her arm (38 frames at 15 fps), then the door icon
          // comes down from the top bar to her finger (19 Nov).
          expect(find.byKey(const Key('hut_finger_door')), findsNothing);
          await pumpFor(tester, 2800, step: 100);
          await pumpFor(tester, 1000, step: 100);
          expect(find.byKey(const Key('hut_finger_door')), findsOneWidget);
          final door = tester.getCenter(find.descendant(
              of: find.byKey(const Key('hut_finger_door')),
              matching: find.byKey(ExitDoorButton.buttonKey)));
          expect(door.dx, inInclusiveRange(0, size.width));
          expect(door.dy, inInclusiveRange(0, size.height));
          // 27 Nov: the yarn ball is only a thanks (0); each gift paid +1.
          expect(rig.ledger.events.firstWhere((e) => e.id == 'yaga_yarn').points,
              0);
          expect(
              rig.ledger.events
                  .where((e) => const [
                        'yaga_got_ginger',
                        'yaga_got_turmeric',
                        'yaga_got_aloe'
                      ].contains(e.id))
                  .map((e) => e.points),
              [1, 1, 1]);
          expect(find.byKey(TaskNote.cardKey), findsNothing,
              reason: 'going back is not a task');
          expect(find.byKey(const Key('hut_door_arrow')), findsOneWidget);
          expect(
              tester
                  .widget<PulseGlow>(find.byKey(const Key('hut_door_pulse')))
                  .active,
              isTrue);
          // The top-bar door came down to her finger: up there it is gone.
          expect(find.byKey(const Key('hut_bar_door_pulse')), findsNothing);
          // The door leads straight out: no question any more.
          await tester.tap(find.byKey(ExitDoorButton.buttonKey));
          await tester.pump(const Duration(milliseconds: 300));
          expect(find.text('Back to the crossroads?'), findsNothing);
          await tester.pump(const Duration(seconds: 1));
          await _leave(tester);
        });
      });
    }

    testWidgets('no door pulse before the hut is done', (tester) async {
      await quietFonts(() async {
        await _pumpHut(tester, _laptop);
        expect(find.byKey(const Key('hut_door_pulse')), findsNothing);
        expect(
            tester
                .widget<PulseGlow>(find.byKey(const Key('hut_bar_door_pulse')))
                .active,
            isFalse);
        await _leave(tester);
      });
    });

    testWidgets('the last grind: pouch within 2 s, then the bubble, the three '
        'herbs and the base, once, also after a reload', (tester) async {
      await quietFonts(() async {
        final rig = await _pumpHut(tester, _laptop, prepare: _toMortar);
        await _settle(tester, 2000);
        await grindAll(tester, _laptop, times: 9);
        expect(rig.ledger.events.where((e) => e.id == 'yaga_base'), isEmpty);
        await grindAll(tester, _laptop, times: 1);
        expect(rig.steps.step, HutStep.done);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const Key('hut_pour')), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 600));
        await _openNote(tester);
        expect(allText(tester), contains(_taskDone));
        expect(find.byType(MortarPanel), findsOneWidget,
            reason: 'the panel stays while the herbs pour');

        var ms = 100;
        while (_talk(tester).where((e) => e.text == doneText).isEmpty &&
            ms < 3000) {
          await tester.pump(const Duration(milliseconds: 50));
          ms += 50;
        }
        expect(ms, lessThanOrEqualTo(2050), reason: 'pouch animation <= 2 s');
        expect(find.byKey(const Key('hut_pour')), findsNothing);
        expect(find.byType(MortarPanel), findsNothing);
        // 18 Nov: nothing flies by itself; the base is paid, the gifts wait
        // on the table for the apprentice.
        expect(find.byType(FlyToBook), findsNothing);
        final ids = rig.ledger.events.map((e) => e.id).toSet();
        expect(ids, contains('yaga_base'));
        expect(ids, isNot(contains('yaga_got_ginger')));
        final base = rig.ledger.events.firstWhere((e) => e.id == 'yaga_base');
        expect([base.points, base.text], [10, 'Herbal base ready']);
        await tester.pump(const Duration(seconds: 2));
        final count = rig.ledger.events.length;
        final score = rig.ledger.score;
        await _leave(tester);

        // A reload at done: nothing is paid or said again.
        await _pumpHut(tester, _laptop, again: rig);
        await _settle(tester, 1500);
        expect(rig.ledger.events, hasLength(count));
        expect(rig.ledger.score, score);
        expect(_talk(tester).where((e) => e.text == doneText), isEmpty);
        expect(find.byType(FlyToBook), findsNothing);
        // The gifts are still on offer after the reload.
        expect(find.byKey(const Key('hut_gift_ginger')), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 600));
        await _openNote(tester);
        expect(allText(tester), contains(_taskDone));
        await _leave(tester);
      });
    });

    testWidgets('leaving during the pouch animation still pays and returns '
        'leftWithBase', (tester) async {
      await quietFonts(() async {
        HutExit? result;
        var popped = false;
        final rig = await _pumpHut(tester, _laptop, prepare: _toMortar,
            onResult: (r) {
          result = r;
          popped = true;
        });
        await _settle(tester, 2000);
        await grindAll(tester, _laptop);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const Key('hut_pour')), findsOneWidget);
        await leaveByDoor(tester, rig.kc);
        expect(popped, isTrue);
        expect(result, HutExit.leftWithBase);
        expect(rig.ledger.events.where((e) => e.id == 'yaga_base'), hasLength(1));
        await _leave(tester);
      });
    });

    testWidgets('leaving before done returns left', (tester) async {
      await quietFonts(() async {
        HutExit? result;
        final rig = await _pumpHut(tester, _laptop, onResult: (r) => result = r);
        await _settle(tester, 1000);
        await leaveByDoor(tester, rig.kc);
        expect(result, HutExit.left);
        expect(rig.ledger.events.where((e) => e.id == 'yaga_base'), isEmpty);
        await _leave(tester);
      });
    });
  });
}
