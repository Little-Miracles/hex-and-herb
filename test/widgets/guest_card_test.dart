// Widget tests of guest-card-and-voices: the guest card, the order of the
// Dragon's answer, and the candle on the stump.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/data/guest_data.dart';
import 'package:hex_and_herb/data/guest_layout.dart';
import 'package:hex_and_herb/data/scene_data.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/crossroads_screen.dart';
import 'package:hex_and_herb/widgets/cover_frames.dart';
import 'package:hex_and_herb/widgets/guest_card.dart';
import 'package:hex_and_herb/widgets/guest_stage.dart';
import 'package:hex_and_herb/widgets/stump_props.dart';

class _SilentBackend implements VoiceBackend {
  @override
  Future<void> play(String assetPath, double volume, AudioState audio) async {}
  @override
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio) async {}
  @override
  Future<void> stop() async {}
}

Widget _app(Widget home) => LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(home: home),
      ),
    );

Future<SceneDef> _load(WidgetTester tester) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  VoiceService.instance.backend = _SilentBackend();
  await tester.runAsync(() async {
    await DialogueService.instance.load();
    await StoryData.instance.load();
    await VoiceService.instance.load();
    await GuestData.instance.load();
    await JournalState.instance.load();
  });
  return (await tester
      .runAsync(() => SceneDef.load('assets/data/scenes/crossroads.json')))!;
}

/// Ids of the speech bubbles on screen now (from their tail-tip markers).
List<int> _bubbleIds(WidgetTester tester) => [
      for (final e in find
          .byWidgetPredicate((w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('bubble_tip_'))
          .evaluate())
        int.parse((e.widget.key! as ValueKey<String>)
            .value
            .substring('bubble_tip_'.length)),
    ];

class _Clock extends StatefulWidget {
  const _Clock({required this.builder});
  final Widget Function(Animation<double>) builder;
  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> with SingleTickerProviderStateMixin {
  late final AnimationController c =
      AnimationController(vsync: this, duration: const Duration(seconds: 1));
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(c);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the guest card shows the name, the stat icons and the reward',
      (tester) async {
    await _load(tester);
    final info = GuestData.instance.guest('vodyanoy')!;
    await tester.pumpWidget(_app(Scaffold(
      body: Center(
        child: SizedBox(
          width: 360,
          height: 300,
          child: GuestCard(info: info, labels: GuestData.instance.labels),
        ),
      ),
    )));
    await tester.pump();
    expect(find.text('Vodyanoy — the Water Spirit'), findsOneWidget);
    expect(find.text('Frozen and sluggish'), findsOneWidget);
    expect(find.text('Trouble:'), findsOneWidget);
    expect(find.text(info.statLabel), findsOneWidget);
    expect(find.text(info.statIcon * info.stat), findsOneWidget);
    expect(find.text('Needs:'), findsOneWidget);
    expect(find.text("Herbal base from Baba Yaga + essence from the Magician's tower"),
        findsOneWidget);
    expect(find.text('Reward:'), findsOneWidget);
    expect(find.text('+30'), findsOneWidget);
  });

  for (final size in const [Size(1280, 800), Size(400, 870)]) {
    test('the card keeps off his face and stays in the window at $size',
        () async {
      final scene = await SceneDef.load('assets/data/scenes/crossroads.json');
      final def = scene.windows[sceneLayoutFor(size.width / size.height)]!;
      final guest = GuestGeometry.inWindow(size, def);
      final card = GuestGeometry.card(size, def, guest);
      final head = GuestGeometry.head(guest);
      final face = Rect.fromCenter(
          center: head, width: guest.width * 0.5, height: guest.height * 0.25);
      expect(card.overlaps(face), isFalse, reason: '$card vs face $face');
      final win = def.rect(size);
      expect(
          win.contains(card.topLeft) && win.contains(card.bottomRight), isTrue);
      expect(card.width, greaterThan(150));
      expect(card.height, greaterThan(120));
    });
  }

  for (final size in const [Size(1280, 800), Size(400, 870)]) {
    testWidgets(
        'the Dragon answers only after the window is gone, tail on his face ($size)',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final scene = await _load(tester);
      await tester
          .pumpWidget(_app(CrossroadsScreen(playStory: true, scene: scene)));

      int? vodyanoyId;
      int? dragonId;
      var cardSeen = false;
      for (var i = 0; i < 2000 && dragonId == null; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        final cardNow = find.byKey(GuestStage.cardKey).evaluate().isNotEmpty;
        final ids = _bubbleIds(tester);
        if (cardNow) cardSeen = true;
        // His bubble: the first one shown while the card is up.
        if (cardNow && vodyanoyId == null && ids.isNotEmpty) {
          vodyanoyId = ids.last;
        }
        if (vodyanoyId != null && ids.any((id) => id > vodyanoyId!)) {
          dragonId = ids.firstWhere((id) => id > vodyanoyId!);
          // The very first frame of the Dragon's bubble: the window is gone.
          expect(cardNow, isFalse, reason: 'card still up');
          expect(find.byKey(GuestStage.waitingKey), findsOneWidget,
              reason: 'Vodyanoy is not at his waiting place yet');
          expect(ids, [dragonId], reason: 'only the Dragon speaks now');
        }
      }
      expect(cardSeen, isTrue);
      expect(vodyanoyId, isNotNull);
      expect(dragonId, isNotNull);
      await tester.pump(const Duration(milliseconds: 400)); // glide settles

      final tip =
          tester.getTopLeft(find.byKey(ValueKey('bubble_tip_$dragonId')));
      final face = GuestGeometry.onBackdrop(size, scene.faces['dragon']!);
      expect(face.contains(tip), isTrue,
          reason: 'tip $tip vs dragon face $face');

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }

  for (final size in const [Size(1280, 800), Size(400, 870)]) {
    testWidgets('the stump candle flame sits on its wick at $size',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final scene = await _load(tester);
      final layout = sceneLayoutFor(size.width / size.height);
      final props = scene.stumpProps[layout]!;
      await tester.pumpWidget(MaterialApp(
        home: _Clock(
          builder: (clock) => Stack(children: [
            Positioned.fill(
                child: StumpProps(props: props, flicker: clock, glow: clock)),
          ]),
        ),
      ));
      final box = tester.getRect(find.byKey(StumpProps.candleKey));
      // The candle stands on its anchor.
      final c = props['candle']!;
      final base = CoverMapper(size).toScreen(c.x, c.y);
      expect((box.bottomCenter - base).distance, lessThan(1));
      final wick =
          Offset(box.center.dx, box.top + box.height * StumpProps.wickFy);
      final flame =
          tester.getRect(find.byKey(const ValueKey('wick-flame'))).bottomCenter;
      expect((flame - wick).distance, lessThan(3), reason: '$flame vs $wick');
      expect(find.byKey(StumpProps.pumpkinLeftKey), findsOneWidget);
      expect(find.byKey(StumpProps.pumpkinRightKey), findsOneWidget);
    });
  }
}
