// Rubber panels (25 Nov): the cards, strips and bubbles of the play screens
// scale with their width and never overflow on a 320 px phone or a 1280 px
// laptop.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/slot_config.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/data/yaga_kitchen_config.dart' show TaskNoteCfg;
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/finale/telescope_game.dart';
import 'package:hex_and_herb/game/hut_steps.dart';
import 'package:hex_and_herb/widgets/finale/progress_chip.dart';
import 'package:hex_and_herb/widgets/finale/satchel_strip.dart';
import 'package:hex_and_herb/widgets/finale/telescope_view.dart';
import 'package:hex_and_herb/widgets/finale/view_task_card.dart';
import 'package:hex_and_herb/widgets/gate_window.dart';
import 'package:hex_and_herb/widgets/play/herb_cutout.dart';
import 'package:hex_and_herb/widgets/play/item_strip.dart';
import 'package:hex_and_herb/widgets/play/mortar_panel.dart';
import 'package:hex_and_herb/widgets/play/pulse_glow.dart';
import 'package:hex_and_herb/widgets/play/task_note.dart';
import 'package:hex_and_herb/widgets/spell_help.dart';
import 'package:hex_and_herb/widgets/story_bubble.dart';

import '../helpers/no_overflow.dart';

const _longText = 'A rather long line of words that has to wrap on a narrow '
    'phone and must still fit its panel on a wide laptop screen.';

class _MortarHost extends StatefulWidget {
  const _MortarHost();
  @override
  State<_MortarHost> createState() => _MortarHostState();
}

class _MortarHostState extends State<_MortarHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController clock = makePulseClock(this);

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MortarPanel(
        progress: 3,
        counterText: 'Circles',
        pulseClock: clock,
        cfg: HuntConfig.forTesting(),
        slots: const SlotConfig({}),
        onGrindStep: () {},
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('TaskNote does not overflow', (t) async {
    await expectNoOverflow(
        t,
        Stack(children: [
          TaskNote(
            cfg: const TaskNoteCfg(),
            title: 'Task',
            body: _longText,
            windowHint: 'Drag me anywhere.',
            strip: ItemStrip(
              counterTemplate: 'Herbs {n}/3',
              slots: const [
                ItemStripSlot(id: 'a', found: true),
                ItemStripSlot(id: 'b', found: false),
                ItemStripSlot(id: 'c', found: false),
              ],
              slotBuilder: (_, id, size) => SizedBox(width: size, height: size),
            ),
          ),
        ]));
  });

  testWidgets('MortarPanel does not overflow', (t) async {
    await expectNoOverflow(t, const _MortarHost());
  });

  testWidgets('ItemStrip does not overflow', (t) async {
    await expectNoOverflow(
        t,
        Align(
          alignment: Alignment.topLeft,
          child: ItemStrip(
            counterTemplate: 'Herbs {n}/3',
            slots: const [
              ItemStripSlot(id: 'a', found: true),
              ItemStripSlot(id: 'b', found: false),
              ItemStripSlot(id: 'c', found: false),
            ],
            slotBuilder: (_, id, size) => SizedBox(width: size, height: size),
          ),
        ));
  });

  testWidgets('HerbCutout placeholder does not overflow', (t) async {
    await expectNoOverflow(
        t,
        Align(
          alignment: Alignment.topLeft,
          child: HerbCutout(
            imagePath: 'unused',
            provider: MemoryImage(Uint8List(0)),
            source: const Rect.fromLTWH(0, 0, 50, 120),
            name: 'Rosemary',
            width: 60,
            height: 130,
          ),
        ));
  });

  testWidgets('GateWindow and GateWord do not overflow', (t) async {
    await expectNoOverflow(
        t,
        const Center(
          child: FractionallySizedBox(
            widthFactor: 0.25,
            child: Column(children: [
              SizedBox(
                height: 160,
                child: GateWindow(
                    color: Colors.blue,
                    clock: AlwaysStoppedAnimation<double>(0.3),
                    percent: 80),
              ),
              SizedBox(
                  height: 40,
                  child: GateWord(word: 'Starlight', color: Colors.blue)),
            ]),
          ),
        ));
  });

  testWidgets('SpellScrollPanel does not overflow', (t) async {
    await expectNoOverflow(
        t,
        Stack(children: [
          SpellScrollPanel(
              lines: const [_longText, _longText, _longText], onClose: () {}),
        ]));
  });

  testWidgets('BubbleStage does not overflow', (t) async {
    await expectNoOverflow(
        t,
        BubbleStage(entries: [
          BubbleEntry(
            id: 1,
            text: _longText,
            anchor: const SpeakerAnchor(
                onImage: false,
                x: 0.3,
                y: 0.5,
                side: 'right',
                color: Color(0xFFA97BEA),
                faceW: 0.16,
                faceH: 0.2),
            onDone: () {},
          ),
          BubbleEntry(
            id: 2,
            text: _longText,
            anchor: const SpeakerAnchor(
                onImage: false,
                x: 0.5,
                y: 1.0,
                side: 'player',
                color: Color(0xFFFFC94D)),
            onDone: () {},
          ),
        ]));
  });

  testWidgets('SatchelCard does not overflow', (t) async {
    await expectNoOverflow(
        t,
        Center(
          child: SatchelCard(
              item: ArtifactItem(
                  id: 'x',
                  label: 'A long ingredient name',
                  image: 'none',
                  collected: true,
                  gather: false)),
        ));
  });

  testWidgets('ViewTaskCard does not overflow', (t) async {
    await expectNoOverflow(
        t, const Align(alignment: Alignment.bottomCenter, child: _Card()));
  });

  testWidgets('ProgressChip does not overflow', (t) async {
    await expectNoOverflow(
        t,
        const Stack(children: [
          ProgressChip(
              label: 'Herbal base and other things', found: 4, total: 6)
        ]));
  });

  testWidgets('TelescopeView does not overflow', (t) async {
    await expectNoOverflow(
        t,
        TelescopeView(
          game: TelescopeGame(start: const [8, -8]),
          stars: const [Offset(0.3, 0.3), Offset(0.5, 0.4), Offset(0.7, 0.3)],
          vialLabel: 'Starlight vial',
          hint: _longText,
          onClose: () {},
          onSolved: () {},
        ), prepare: () async {
      await t.runAsync(() => StoryData.instance.load());
    });
  });
}

class _Card extends StatelessWidget {
  const _Card();
  @override
  Widget build(BuildContext context) =>
      const ViewTaskCard(title: 'Task', body: _longText);
}
