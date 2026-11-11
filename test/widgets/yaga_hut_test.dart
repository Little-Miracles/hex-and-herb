// Hut door and hut screen: from the glade, a tap on the glowing door opens
// the inside of the hut. No placeholder, no "coming soon", no auto navigation.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/data/yaga_road_config.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/road_plans.dart';
import 'package:hex_and_herb/game/road_sfx.dart';
import 'package:hex_and_herb/game/rope_round.dart';
import 'package:hex_and_herb/game/spell_choice.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/main.dart' show FadeRoute, Routes;
import 'package:hex_and_herb/screens/yaga_hut_screen.dart';
import 'package:hex_and_herb/screens/yaga_road_screen.dart';
import 'package:hex_and_herb/widgets/placeholder_asset.dart';
import 'package:hex_and_herb/widgets/spell_cards.dart';

import '../helpers/memory_ledger.dart';

YagaRoadConfig _config() {
  final text = File('assets/data/scenes/yaga_road.json').readAsStringSync();
  return YagaRoadConfig.fromJson(
      Map<String, dynamic>.from(jsonDecode(text) as Map));
}

/// Index of the rope that holds the right creature for a given seed. It
/// repeats what the ropes stage does first with the same seeded Random.
int _rightRope(int seed) {
  final random = Random(seed);
  final round = RopeRound(
      ledger: MemoryLedger(3), pullDistance: 0.16, random: random);
  round.startRound();
  final assign = shuffleCreaturesOnRopes(random);
  return assign.indexOf(round.rightCreature!);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpFor(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpUntil(
      WidgetTester tester, Finder finder, int maxMs) async {
    for (var t = 0; t < maxMs && finder.evaluate().isEmpty; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('tapping the door opens the hut: picture, no placeholder, '
      'no coming soon, no automatic navigation', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final cfg = _config();
    YagaRoadConfig.lastGood = cfg; // the hut screen reads it, no asset load
    await tester.runAsync(() async {
      await StoryData.instance.load();
      await VoiceService.instance.load();
    });
    VoiceService.instance.setVoicesForTesting(const {});

    const seed = 11;
    final rope = _rightRope(seed);
    final ropeX = cfg.ropes.ropes[rope].x;
    final ledger = MemoryLedger(3);
    final sfx = RoadSfx(
      audio: AudioState(),
      seconds: cfg.sounds,
      play: (_, __) async {},
      stop: () async {},
      stopVoice: () {},
    );
    final hutRoutes = <String>[];

    await tester.pumpWidget(LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(
          onGenerateRoute: (settings) {
            if (settings.name == Routes.yagaHut) {
              hutRoutes.add(settings.name!);
              return FadeRoute<void>(
                settings: settings,
                builder: (_) => const YagaHutScreen(),
              );
            }
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => YagaRoadScreen(
                args: const YagaRoadArgs(startAtRopes: true),
                config: cfg,
                random: Random(seed),
                sfx: sfx,
                ledger: ledger,
                // No hut frame decodes: the glade needs no real animation.
                frameProbe: (_) async => false,
              ),
            );
          },
        ),
      ),
    ));

    // Ropes: wait until the creatures hang, then pull the right one.
    await pumpFor(tester, 3000);
    final size = tester.getSize(find.byKey(const Key('road_ropes')));
    final gesture =
        await tester.startGesture(Offset(ropeX * size.width, size.height * 0.05));
    await gesture.moveBy(Offset(0, cfg.ropes.pullDistance * size.height + 2));
    await gesture.up();
    await tester.pump();

    // Glade: ripples, laugh, apprentice line, spell cards.
    final cards = find.byKey(const Key('road_spell_cards'));
    await pumpUntil(tester, cards, 40000);
    expect(cards, findsOneWidget, reason: 'the spell cards should appear');
    await tester.tap(find.byKey(SpellCards.keyOf(SpellCardId.right)));
    await pumpFor(tester, cfg.glade.spellCards.glowMs + 1000);

    final door = find.byKey(const ValueKey('hut_door'));
    await pumpUntil(tester, door, 5000);
    expect(door, findsOneWidget, reason: 'the door glows after the turn');
    expect(find.byType(YagaHutScreen), findsNothing);

    await tester.tap(door);
    await pumpFor(tester, cfg.hut.openFadeMs + 100);
    await pumpFor(tester, 800); // the 500 ms route fade
    expect(hutRoutes, [Routes.yagaHut]);
    expect(find.byType(YagaHutScreen), findsOneWidget);

    bool hutPicture(Widget w) =>
        w is Image &&
        w.image is AssetImage &&
        (w.image as AssetImage).assetName.endsWith('yaga_hut_inside.webp');
    await pumpUntil(tester, find.byWidgetPredicate(hutPicture), 3000);
    expect(find.byWidgetPredicate(hutPicture), findsOneWidget);
    expect(find.byType(PlaceholderWidget), findsNothing);
    expect(find.textContaining('coming soon', findRichText: true),
        findsNothing);
    expect(find.textContaining('Coming soon', findRichText: true),
        findsNothing);

    // The apprentice bubble opens, runs out, and the screen stays put.
    await pumpFor(tester, 30000);
    expect(find.byType(YagaHutScreen), findsOneWidget);
    expect(find.byType(YagaRoadScreen), findsNothing);
    expect(hutRoutes.length, 1);
    expect(find.byType(PlaceholderWidget), findsNothing);

    // Leave the tree so animations and timers stop.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
  });
}
