// The Academy after the quest: the clip, the book onto its shelf, the stars,
// the cards and Play again. The shelves bob all the time, so every wait is a
// pump with a duration (never pumpAndSettle).
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/academy_return_config.dart';
import 'package:hex_and_herb/data/recipe_data.dart';
import 'package:hex_and_herb/game/academy_cards.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/academy_return_screen.dart';
import 'package:hex_and_herb/widgets/academy/card_table.dart';
import 'package:hex_and_herb/widgets/academy/shelf_game.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/quiet_fonts.dart';
import '../helpers/wizard_rig.dart' show RecordingVoice;

const int _seed = 4;
const Size _laptop = Size(1280, 800);

int get _leaf => assignSigns(Random(_seed)).indexOf(ShelfSign.leaf);
int get _fake => (_leaf + 1) % 4;

class _Rig {
  _Rig(this.cfg, this.cards, this.printed);
  final AcademyReturnConfig cfg;
  final AcademyCardsStore cards;
  final List<String> printed;
  final List<String?> routes = [];
}

Future<void> _advance(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<_Rig> _pump(WidgetTester tester,
    {Size size = _laptop, int stars = 0}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  VoiceService.instance.backend = RecordingVoice();
  final cfg = (await tester.runAsync(() => AcademyReturnConfig.load()))!;
  await tester.runAsync(() async {
    await JournalState.instance.reset();
    await RecipeData.instance.load();
  });
  if (stars > 0) JournalState.instance.award(stars);
  final rig = _Rig(cfg, AcademyCardsStore.forTesting(), []);
  final observer = _Observer(rig.routes);
  await tester.pumpWidget(LanguageScope(
    notifier: LanguageState(),
    child: AudioStateScope(
      notifier: AudioState(),
      child: MaterialApp(
        navigatorObservers: [observer],
        initialRoute: '/academy-return',
        routes: {
          '/academy-return': (_) => AcademyReturnScreen(
                random: Random(_seed),
                preload: false,
                config: cfg,
                cards: rig.cards,
                printer: (html) async {
                  rig.printed.add(html);
                  return true;
                },
              ),
          '/': (_) => const Scaffold(key: ValueKey('title_probe')),
        },
      ),
    ),
  ));
  await _advance(tester, 300);
  return rig;
}

class _Observer extends NavigatorObserver {
  _Observer(this.names);
  final List<String?> names;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      names.add(route.settings.name);
}

/// Plays the clip to its end (5 s) so the book shows.
Future<void> _toBook(WidgetTester tester) async {
  await _advance(tester, 6500);
  expect(find.byKey(ShelfGame.bookKey), findsOneWidget);
}

/// Drags the book to the centre of place [i] and lets go.
Future<void> _dropOn(WidgetTester tester, int i, {Offset? at}) async {
  final g = await tester.startGesture(tester.getCenter(find.byKey(ShelfGame.bookKey)));
  await tester.pump(const Duration(milliseconds: 50));
  final target = at ?? tester.getCenter(find.byKey(ShelfGame.placeKey(i)));
  await g.moveTo(target);
  await tester.pump(const Duration(milliseconds: 50));
  // The shelf bobs: aim again at where the place is now.
  if (at == null) await g.moveTo(tester.getCenter(find.byKey(ShelfGame.placeKey(i))));
  await tester.pump(const Duration(milliseconds: 20));
  await g.up();
  await tester.pump(const Duration(milliseconds: 50));
}

/// The right drop, then the ghost's two lines, until the cards show.
Future<void> _toCards(WidgetTester tester) async {
  await _toBook(tester);
  await _dropOn(tester, _leaf);
  await _advance(tester, 16000);
  await _advance(tester, 2500);
  expect(find.byKey(CardTable.cardKey('recipe')), findsOneWidget);
}

Future<void> _take(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(CardTable.cardKey(id)));
  await _advance(tester, 600);
  await tester.tap(find.byKey(CardTable.takeKey));
  await _advance(tester, 200);
  // Back to the fan.
  await tester.tapAt(const Offset(30, 500));
  await _advance(tester, 600);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the clip plays first; after it the book appears', (tester) async {
    await quietFonts(() async {
      await _pump(tester);
      expect(find.byKey(const ValueKey('academy_alive_clip')), findsOneWidget);
      expect(find.byKey(ShelfGame.bookKey), findsNothing);
      await _advance(tester, 2000);
      expect(find.byKey(ShelfGame.bookKey), findsNothing);
      await _toBook(tester);
      // Four places, four plates.
      for (var i = 0; i < 4; i++) {
        expect(find.byKey(ShelfGame.plateKey(i)), findsOneWidget);
      }
    });
  });

  testWidgets('the shelves bob', (tester) async {
    await quietFonts(() async {
      await _pump(tester);
      await _toBook(tester);
      final a = tester.getCenter(find.byKey(ShelfGame.plateKey(0)));
      await _advance(tester, 1500);
      final b = tester.getCenter(find.byKey(ShelfGame.plateKey(0)));
      expect(a.dy, isNot(b.dy));
      expect((a.dy - b.dy).abs(), lessThan(0.05 * 800));
    });
  });

  testWidgets('a drop on a false plate: back to the start and -1',
      (tester) async {
    await quietFonts(() async {
      await _pump(tester, stars: 20);
      await _toBook(tester);
      final start = tester.getCenter(find.byKey(ShelfGame.bookKey));
      await _dropOn(tester, _fake);
      expect(JournalState.instance.score, 19);
      await _advance(tester, 700);
      expect(tester.getCenter(find.byKey(ShelfGame.bookKey)).dx,
          closeTo(start.dx, 1));
      expect(tester.getCenter(find.byKey(ShelfGame.bookKey)).dy,
          closeTo(start.dy, 1));
      expect(find.byKey(ShelfGame.spineKey), findsNothing);
    });
  });

  testWidgets('a drop elsewhere floats back with no penalty', (tester) async {
    await quietFonts(() async {
      await _pump(tester, stars: 20);
      await _toBook(tester);
      await _dropOn(tester, 0, at: const Offset(640, 700));
      await _advance(tester, 700);
      expect(JournalState.instance.score, 20);
      expect(find.byKey(ShelfGame.bookKey), findsOneWidget);
    });
  });

  testWidgets('over a place the book turns into the spine', (tester) async {
    await quietFonts(() async {
      await _pump(tester);
      await _toBook(tester);
      final g = await tester
          .startGesture(tester.getCenter(find.byKey(ShelfGame.bookKey)));
      await tester.pump(const Duration(milliseconds: 50));
      await g.moveTo(tester.getCenter(find.byKey(ShelfGame.placeKey(_fake))));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byKey(ShelfGame.spineKey), findsOneWidget);
      expect(find.byKey(ShelfGame.bookKey), findsNothing);
      await g.up();
      await _advance(tester, 700);
    });
  });

  testWidgets('a drop on the leaf: the spine stays on the shelf, +points',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 20);
      await _toBook(tester);
      await _dropOn(tester, _leaf);
      expect(JournalState.instance.score, 20 + rig.cfg.leafPoints);
      await _advance(tester, 600);
      expect(find.byKey(ShelfGame.spineKey), findsOneWidget);
      expect(find.byKey(ShelfGame.bookKey), findsNothing);
      // It sits in the place and bobs with it.
      final place = find.byKey(ShelfGame.placeKey(_leaf));
      for (var i = 0; i < 3; i++) {
        expect(tester.getCenter(find.byKey(ShelfGame.spineKey)).dy,
            closeTo(tester.getCenter(place).dy, 1));
        await _advance(tester, 700);
      }
      // The book cannot be dragged again.
      expect(find.byKey(ShelfGame.bookKey), findsNothing);
    });
  });

  testWidgets('the fan shows 7 cards, the recipe card with its label',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 290);
      await _toCards(tester);
      for (final c in rig.cfg.cards) {
        expect(find.byKey(CardTable.cardKey(c.id)), findsOneWidget);
      }
      expect(rig.cfg.cards.length, 7);
      expect(find.text("Vodyanoy's Morning Elixir"), findsOneWidget);
      // The stars the ghost counts are the score at that moment.
      expect(JournalState.instance.score, 300);
    });
  });

  testWidgets('taking a hero lowers the stars by its price', (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 290);
      await _toCards(tester);
      await _take(tester, 'recipe');
      expect(JournalState.instance.score, 200);
      expect(rig.cards.has('recipe'), isTrue);
      await _take(tester, 'vodyanoy');
      expect(JournalState.instance.score, 100);
      expect(rig.cards.has('vodyanoy'), isTrue);
    });
  });

  testWidgets('a hero cannot be taken without enough stars; the recipe is given',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 0);
      await _toCards(tester); // 10 stars from the leaf
      expect(JournalState.instance.score, 10);
      // A hero first: the recipe's price is kept back, so it is refused.
      await tester.tap(find.byKey(CardTable.cardKey('mage')));
      await _advance(tester, 600);
      expect(tester.widget<ElevatedButton>(find.byKey(CardTable.takeKey)).onPressed,
          isNull);
      await tester.tapAt(const Offset(30, 500));
      await _advance(tester, 600);
      // The recipe is given with the 10 stars there are; never below 0.
      await _take(tester, 'recipe');
      expect(rig.cards.has('recipe'), isTrue);
      expect(JournalState.instance.score, 0);
      await tester.tap(find.byKey(CardTable.cardKey('mage')));
      await _advance(tester, 600);
      expect(tester.widget<ElevatedButton>(find.byKey(CardTable.takeKey)).onPressed,
          isNull);
      expect(rig.cards.has('mage'), isFalse);
      expect(JournalState.instance.score, 0);
    });
  });

  testWidgets('Print my cards prints the taken cards, one page each',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 290);
      await _toCards(tester);
      await _take(tester, 'recipe');
      await _take(tester, 'dragon');
      await tester.tap(find.byKey(AcademyReturnScreen.printKey));
      await _advance(tester, 300);
      expect(rig.printed.length, 1);
      final html = rig.printed.single;
      expect('class="page"'.allMatches(html).length, 2);
      expect(html, contains('card_dragon.webp'));
      expect(html, isNot(contains('card_mage.webp')));
    });
  });

  testWidgets('Play again goes to the title screen', (tester) async {
    await quietFonts(() async {
      await _pump(tester, stars: 290);
      await _toCards(tester);
      await _take(tester, 'recipe');
      await tester.tap(find.byKey(AcademyReturnScreen.playAgainKey));
      for (var i = 0;
          i < 60 && find.byKey(const ValueKey('title_probe')).evaluate().isEmpty;
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byKey(const ValueKey('title_probe')), findsOneWidget);
    });
  });

  testWidgets('a phone in portrait: nothing overflows, 7 cards', (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, size: const Size(390, 844), stars: 290);
      await _toCards(tester);
      for (final c in rig.cfg.cards) {
        final r = tester.getRect(find.byKey(CardTable.cardKey(c.id)));
        expect(r.left, greaterThanOrEqualTo(-1));
        expect(r.right, lessThanOrEqualTo(391));
      }
      expect(tester.takeException(), isNull);
    });
  });
}
