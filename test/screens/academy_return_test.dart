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
import 'package:hex_and_herb/game/star_bank.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/voice_service.dart';
import 'package:hex_and_herb/screens/academy_return_screen.dart';
import 'package:hex_and_herb/widgets/academy/card_table.dart';
import 'package:hex_and_herb/widgets/academy/recipe_card_view.dart';
import 'package:hex_and_herb/widgets/academy/shelf_game.dart';
import 'package:hex_and_herb/widgets/academy/treasures_plate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/quiet_fonts.dart';
import '../helpers/wizard_rig.dart' show RecordingVoice;

const int _seed = 4;
const Size _laptop = Size(1280, 800);

int get _leaf => assignSigns(Random(_seed), count: 3).indexOf(ShelfSign.leaf);
int get _fake => (_leaf + 1) % 3;

class _Rig {
  _Rig(this.cfg, this.cards, this.printed);
  final AcademyReturnConfig cfg;
  final AcademyCardsStore cards;
  final List<String> printed;
  final List<String?> routes = [];
  final List<String> saved = [];
  bool printOk = true;
  bool saveOk = true;
}

Future<void> _advance(WidgetTester tester, int ms) async {
  for (var t = 0; t < ms; t += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Waits for real async work (the card is drawn off screen, pictures are
/// decoded) until [done], pumping between the waits.
Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 80 && !done(); i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(done(), isTrue);
}

Future<_Rig> _pump(WidgetTester tester,
    {Size size = _laptop,
    int stars = 0,
    bool deskButtons = false,
    bool playAgain = false,
    bool treasuresOnly = false,
    bool? replay,
    Set<String>? vault}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  VoiceService.instance.backend = RecordingVoice();
  final loaded = (await tester.runAsync(() => AcademyReturnConfig.load()))!;
  final desk = deskButtons ? loaded.withDeskButtons(true) : loaded;
  final cfg = playAgain ? desk.withPlayAgain(true) : desk;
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
                treasuresOnly: treasuresOnly,
                replay: replay,
                vault: vault,
                printer: (html) async {
                  rig.printed.add(html);
                  return rig.printOk;
                },
                saver: (name, url) async {
                  expect(url, startsWith('data:image/png;base64,'));
                  rig.saved.add(name);
                  return rig.saveOk;
                },
              ),
          '/': (_) => const Scaffold(key: ValueKey('title_probe')),
          '/the-end': (_) => const Scaffold(key: ValueKey('the_end_probe')),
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
  final g = await tester
      .startGesture(tester.getCenter(find.byKey(ShelfGame.bookKey)));
  await tester.pump(const Duration(milliseconds: 50));
  final target = at ?? tester.getCenter(find.byKey(ShelfGame.placeKey(i)));
  await g.moveTo(target);
  await tester.pump(const Duration(milliseconds: 50));
  await g.up();
  await tester.pump(const Duration(milliseconds: 50));
}

/// The right drop; then the ghost's lines until the recipe sheet shows.
Future<void> _toSheet(WidgetTester tester) async {
  await _toBook(tester);
  await _dropOn(tester, _leaf);
  await _advance(tester, 7000);
  expect(find.byKey(AcademyReturnScreen.recipeMiniKey), findsOneWidget);
}

/// Opens the large recipe card from the small one.
Future<void> _openCard(WidgetTester tester) async {
  await tester.tap(find.byKey(AcademyReturnScreen.recipeMiniKey));
  await _advance(tester, 300);
  expect(find.byKey(RecipeCardView.cardKey), findsOneWidget);
}

/// ... and on until the cards are dealt.
Future<void> _toCards(WidgetTester tester) async {
  await _toSheet(tester);
  await _advance(tester, 20000);
  await _advance(tester, 2500);
  expect(find.byKey(CardTable.cardKey('crossroads')), findsOneWidget);
}

Future<void> _take(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(CardTable.cardKey(id)));
  await _advance(tester, 600);
  await tester.tap(find.byKey(CardTable.takeKey));
  await _advance(tester, 1000);
}

const _ids = ['crossroads', 'vodyanoy', 'leshy', 'dragon', 'mage', 'yaga'];

bool _onScreen(Rect r, Size s) =>
    r.left >= -1 &&
    r.top >= -1 &&
    r.right <= s.width + 1 &&
    r.bottom <= s.height + 1;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the clip plays first; after it the book appears',
      (tester) async {
    await quietFonts(() async {
      await _pump(tester);
      expect(find.byKey(const ValueKey('academy_alive_clip')), findsOneWidget);
      expect(find.byKey(ShelfGame.bookKey), findsNothing);
      await _advance(tester, 2000);
      expect(find.byKey(ShelfGame.bookKey), findsNothing);
      await _toBook(tester);
      // Three places, three glowing frames, the caption; no signs.
      for (var i = 0; i < 3; i++) {
        expect(find.byKey(ShelfGame.frameKey(i)), findsOneWidget);
      }
      expect(find.byKey(AcademyReturnScreen.findPlaceKey), findsOneWidget);
      expect(find.byKey(ShelfGame.placeKey(3)), findsNothing);
    });
  });

  testWidgets('the three places stand at the measured spots and never move',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester);
      await _toBook(tester);
      final side = _laptop.width; // the square picture is as wide as the screen
      final top = (_laptop.height - side) / 2;
      final before = <Rect>[];
      for (var i = 0; i < 3; i++) {
        final p = rig.cfg.places[i];
        final r = tester.getRect(find.byKey(ShelfGame.placeKey(i)));
        expect(r.center.dx, closeTo(p.x * side, 0.5));
        expect(r.center.dy, closeTo(top + p.y * side, 0.5));
        before.add(r);
      }
      await _advance(tester, 2000);
      for (var i = 0; i < 3; i++) {
        expect(tester.getRect(find.byKey(ShelfGame.placeKey(i))), before[i]);
        expect(
            tester
                .getRect(find.byKey(ShelfGame.frameKey(i)))
                .contains(before[i].center),
            isTrue);
      }
    });
  });

  testWidgets('a drop on a false plate: back to the start and -10',
      (tester) async {
    await quietFonts(() async {
      await _pump(tester, stars: 20);
      await _toBook(tester);
      final start = tester.getCenter(find.byKey(ShelfGame.bookKey));
      await _dropOn(tester, _fake);
      expect(JournalState.instance.score, 10);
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
      // It sits in the place and the place does not move.
      final place = find.byKey(ShelfGame.placeKey(_leaf));
      for (var i = 0; i < 3; i++) {
        expect(tester.getCenter(find.byKey(ShelfGame.spineKey)).dy,
            closeTo(tester.getCenter(place).dy, 1));
        await _advance(tester, 700);
      }
      expect(find.byKey(ShelfGame.bookKey), findsNothing);
    });
  });

  testWidgets('the recipe sheet floats in as a gift: no purchase, no cost',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 0);
      await _toBook(tester);
      await _dropOn(tester, _leaf);
      final after = JournalState.instance.score; // 10 from the leaf
      await _advance(tester, 7000);
      expect(find.byKey(AcademyReturnScreen.recipeMiniKey), findsOneWidget);
      await _openCard(tester);
      expect(find.byKey(RecipeCardView.printKey), findsOneWidget);
      // The title, the ingredient pictures and the human recipe text.
      final recipe = RecipeData.instance.recipe('vodyanoy_elixir')!;
      expect(find.text("Vodyanoy's Morning Elixir"), findsOneWidget);
      for (final ing in recipe.allIngredients) {
        expect(find.byKey(RecipeCardView.iconKey(ing.id)), findsOneWidget,
            reason: ing.id);
      }
      expect(JournalState.instance.score, after);
      expect(rig.cards.taken, isEmpty);
      // Not a card: the fan has no recipe card.
      expect(find.byKey(CardTable.cardKey('recipe')), findsNothing);
    });
  });

  testWidgets('Print the recipe prints the illustrated card as a picture',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 0);
      await _toSheet(tester);
      await _openCard(tester);
      await tester.tap(find.byKey(RecipeCardView.printKey));
      // The card is drawn off screen and saved as a PNG: real async work.
      for (var i = 0; i < 20 && rig.printed.isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(rig.printed.length, 1);
      expect(rig.printed.single, contains('data:image/png;base64,'));
      expect(JournalState.instance.score, 10);
    });
  });

  testWidgets('print unavailable: a message that fits, not the book sentence',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 0);
      await _toSheet(tester);
      // The page cannot be printed here.
      rig.printOk = false;
      await _openCard(tester);
      await tester.tap(find.byKey(RecipeCardView.printKey));
      // The card is drawn off screen first: real async work.
      await _until(
          tester,
          () => find
              .byKey(AcademyReturnScreen.printMessageKey)
              .evaluate()
              .isNotEmpty);
      expect(find.byKey(AcademyReturnScreen.printMessageKey), findsOneWidget);
      expect(
          find.text(
              'Printing is not available here — open the game in a browser to print.'),
          findsOneWidget);
      expect(find.textContaining('save your book'), findsNothing);
    });
  });

  testWidgets('the fan has the 6 cards, each with its price tag',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 290);
      await _toCards(tester);
      expect(rig.cfg.cards.length, 6);
      for (final id in _ids) {
        expect(find.byKey(CardTable.cardKey(id)), findsOneWidget);
        expect(find.byKey(CardTable.tagKey(id)), findsOneWidget);
      }
      expect(find.text('100 ★'), findsNWidgets(5));
      expect(find.text('40 ★'), findsOneWidget);
      expect(JournalState.instance.score, 300);
    });
  });

  testWidgets('a card the stars do not reach has a dimmed tag', (tester) async {
    await quietFonts(() async {
      await _pump(tester, stars: 40); // 50 in all
      await _toCards(tester);
      double opacityOf(String id) => tester
          .widget<Opacity>(find.descendant(
              of: find.byKey(CardTable.tagKey(id)),
              matching: find.byType(Opacity)))
          .opacity;
      expect(opacityOf('crossroads'), 1);
      expect(opacityOf('mage'), lessThan(1));
    });
  });

  testWidgets('a taken card pays its price, slides to My cards, the fan closes',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 290);
      await _toCards(tester);
      await _take(tester, 'vodyanoy');
      expect(JournalState.instance.score, 200);
      expect(rig.cards.has('vodyanoy'), isTrue);
      expect(find.byKey(CardTable.stackedKey('vodyanoy')), findsOneWidget);
      expect(find.byKey(CardTable.cardKey('vodyanoy')), findsNothing);
      expect(find.byKey(CardTable.tagKey('vodyanoy')), findsNothing);
      for (final id in _ids.where((i) => i != 'vodyanoy')) {
        expect(find.byKey(CardTable.cardKey(id)), findsOneWidget);
      }
      // The gap is closed: the five cards sit evenly around the middle.
      final xs = [
        for (final id in _ids.where((i) => i != 'vodyanoy'))
          tester.getCenter(find.byKey(CardTable.cardKey(id))).dx
      ];
      final step = xs[1] - xs[0];
      for (var i = 1; i < xs.length; i++) {
        expect(xs[i] - xs[i - 1], closeTo(step, 0.5));
      }
    });
  });

  testWidgets('the taken card moves while it slides', (tester) async {
    await quietFonts(() async {
      await _pump(tester, stars: 290);
      await _toCards(tester);
      await tester.tap(find.byKey(CardTable.cardKey('dragon')));
      await _advance(tester, 600);
      await tester.tap(find.byKey(CardTable.takeKey));
      await tester.pump(const Duration(milliseconds: 100));
      final a = tester.getCenter(find.byKey(CardTable.cardKey('dragon')));
      await tester.pump(const Duration(milliseconds: 200));
      final b = tester.getCenter(find.byKey(CardTable.cardKey('dragon')));
      expect(a, isNot(b));
      await _advance(tester, 800);
      expect(find.byKey(CardTable.stackedKey('dragon')), findsOneWidget);
    });
  });

  testWidgets('a card that costs more than the stars cannot be taken',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 40); // 50 stars in all
      await _toCards(tester);
      await tester.tap(find.byKey(CardTable.cardKey('mage')));
      await _advance(tester, 600);
      expect(
          tester
              .widget<ElevatedButton>(find.byKey(CardTable.takeKey))
              .onPressed,
          isNull);
      expect(rig.cards.has('mage'), isFalse);
      expect(JournalState.instance.score, 50);
      await tester.tapAt(const Offset(30, 500));
      await _advance(tester, 600);
      // The cheap Crossroads card can still be taken; the line is shown.
      await tester.tap(find.byKey(CardTable.cardKey('crossroads')));
      await _advance(tester, 600);
      expect(find.byKey(CardTable.crossroadsLineKey), findsOneWidget);
      await tester.tap(find.byKey(CardTable.takeKey));
      await _advance(tester, 1000);
      expect(JournalState.instance.score, 10);
      expect(rig.cards.has('crossroads'), isTrue);
    });
  });

  testWidgets('the stack shows the taken cards large; the Crossroads line',
      (tester) async {
    await quietFonts(() async {
      await _pump(tester, stars: 290);
      await _toCards(tester);
      await _take(tester, 'dragon');
      await _take(tester, 'crossroads');
      await tester.tap(find.byKey(CardTable.stackKey));
      await _advance(tester, 300);
      expect(find.byKey(CardTable.viewerKey), findsOneWidget);
      expect(find.byKey(CardTable.crossroadsLineKey), findsNothing);
      expect(
          find.text(
              'A magic travel card. Lay the yarn ball, the clear crystal key and the labradorite on it, look into the card — and the crossroads will take you back.'),
          findsOneWidget);
      expect(find.byKey(CardTable.printKey), findsOneWidget);
      await tester.tap(find.byKey(CardTable.viewerCloseKey));
      await _advance(tester, 300);
      expect(find.byKey(CardTable.viewerKey), findsNothing);
    });
  });

  testWidgets('Print my cards prints the taken cards, one page each',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 290);
      await _toCards(tester);
      await _take(tester, 'dragon');
      await _take(tester, 'crossroads');
      await tester.tap(find.byKey(CardTable.stackKey));
      await _advance(tester, 300);
      await tester.tap(find.byKey(AcademyReturnScreen.printKey));
      await _advance(tester, 300);
      expect(rig.printed.length, 1);
      final html = rig.printed.single;
      expect('class="page"'.allMatches(html).length, 2);
      expect(html, contains('card_dragon.webp'));
      expect(html, contains('card_crossroads.webp'));
      expect(html, isNot(contains('card_mage.webp')));
    });
  });

  testWidgets(
      'the recipe has Print and Save always; My cards only after a card',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 290, deskButtons: true);
      await _toCards(tester);
      expect(find.byKey(CardTable.sheetPrintKey), findsOneWidget);
      expect(find.byKey(CardTable.sheetSaveKey), findsOneWidget);
      expect(find.text('Print'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.byKey(CardTable.stackPrintKey), findsNothing);
      expect(find.byKey(CardTable.stackSaveKey), findsNothing);
      // Save under the recipe: the captured card as a PNG file.
      await tester.tap(find.byKey(CardTable.sheetSaveKey));
      await _until(tester, () => rig.saved.isNotEmpty);
      expect(rig.saved, ['vodyanoy_morning_elixir.png']);
      // Print under the recipe: the same picture, printed.
      await tester.tap(find.byKey(CardTable.sheetPrintKey));
      await _until(tester, () => rig.printed.isNotEmpty);
      expect(rig.printed.single, contains('data:image/png;base64,'));
      await _take(tester, 'dragon');
      expect(find.byKey(CardTable.stackPrintKey), findsOneWidget);
      expect(find.byKey(CardTable.stackSaveKey), findsOneWidget);
    });
  });

  testWidgets('Save under My cards saves one PNG per taken card',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 290, deskButtons: true);
      await _toCards(tester);
      await _take(tester, 'dragon');
      await _take(tester, 'crossroads');
      await tester.tap(find.byKey(CardTable.stackSaveKey));
      await _until(tester, () => rig.saved.length >= 2);
      expect(rig.saved.toSet(),
          {'hex_and_herb_dragon.png', 'hex_and_herb_crossroads.png'});
      // Print under My cards: the taken cards, one page each.
      await tester.tap(find.byKey(CardTable.stackPrintKey));
      await _advance(tester, 300);
      expect('class="page"'.allMatches(rig.printed.single).length, 2);
    });
  });

  testWidgets(
      'by default no Print/Save on the desk: the treasures plate does it',
      (tester) async {
    await quietFonts(() async {
      await _pump(tester, stars: 290);
      await _toCards(tester);
      await _take(tester, 'dragon');
      for (final k in [
        CardTable.sheetPrintKey,
        CardTable.sheetSaveKey,
        CardTable.stackPrintKey,
        CardTable.stackSaveKey,
      ]) {
        expect(find.byKey(k), findsNothing);
      }
    });
  });

  testWidgets('saving fails: a message that fits, shown like the print one',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 290, deskButtons: true);
      await _toCards(tester);
      rig.saveOk = false;
      await tester.tap(find.byKey(CardTable.sheetSaveKey));
      await _until(
          tester,
          () => find
              .byKey(AcademyReturnScreen.printMessageKey)
              .evaluate()
              .isNotEmpty);
      expect(find.text(rig.cfg.text('save_unavailable')), findsOneWidget);
    });
  });

  testWidgets(
      "I'm done shows after the deal; the farewell, then 2 s, then the plate",
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 290);
      await _toSheet(tester);
      expect(find.byKey(AcademyReturnScreen.imDoneKey), findsNothing);
      await _advance(tester, 20000);
      await _advance(tester, 2500);
      expect(find.byKey(AcademyReturnScreen.imDoneKey), findsOneWidget);
      expect(find.text("I'm done"), findsOneWidget);
      expect(find.byKey(AcademyReturnScreen.playAgainKey), findsNothing);
      final farewell = find.text(rig.cfg.text('farewell'));
      await tester.tap(find.byKey(AcademyReturnScreen.imDoneKey));
      // The text types out letter by letter.
      var ms = 0;
      while (farewell.evaluate().isEmpty && ms < 10000) {
        await _advance(tester, 100);
        ms += 100;
      }
      expect(farewell, findsOneWidget);
      // No timer before the bubble closes: the player decides.
      ms = 0;
      while (farewell.evaluate().isNotEmpty && ms < 30000) {
        await _advance(tester, 100);
        ms += 100;
        expect(find.byKey(TreasuresPlate.plateKey), findsNothing);
      }
      expect(farewell, findsNothing);
      await _advance(tester, 1500);
      expect(find.byKey(TreasuresPlate.plateKey), findsNothing);
      await _advance(tester, 900);
      expect(find.byKey(TreasuresPlate.plateKey), findsOneWidget);
      // The stars were not needed: nothing was spent.
      expect(JournalState.instance.score, 300);
    });
  });

  testWidgets(
      'nothing affordable: the plate comes by itself after the farewell',
      (tester) async {
    await quietFonts(() async {
      final rig = await _pump(tester, stars: 0); // 10 from the leaf
      await _toSheet(tester);
      final farewell = find.text(rig.cfg.text('farewell'));
      var ms = 0;
      var seen = false;
      while (find.byKey(TreasuresPlate.plateKey).evaluate().isEmpty &&
          ms < 90000) {
        await _advance(tester, 100);
        ms += 100;
        if (farewell.evaluate().isNotEmpty) seen = true;
      }
      expect(seen, isTrue);
      expect(farewell, findsNothing);
      expect(find.byKey(TreasuresPlate.plateKey), findsOneWidget);
      // Only the recipe: no card was taken.
      expect(find.byKey(TreasuresPlate.recipeThumbKey), findsOneWidget);
      expect(find.byKey(TreasuresPlate.cardThumbKey('dragon')), findsNothing);
    });
  });

  /// Two cards taken, "I'm done" tapped, the plate on screen.
  Future<_Rig> toPlate(WidgetTester tester,
      {Size size = _laptop, bool playAgain = false}) async {
    final rig =
        await _pump(tester, size: size, stars: 290, playAgain: playAgain);
    if (size.width < 600 || size.height < 600) {
      await _toBook(tester);
      await _dropOn(tester, _leaf);
      await _advance(tester, 7000);
      await _advance(tester, 20000);
      await _advance(tester, 2500);
    } else {
      await _toCards(tester);
    }
    await _take(tester, 'dragon');
    await _take(tester, 'crossroads');
    await tester.tap(find.byKey(AcademyReturnScreen.imDoneKey));
    await _advance(tester, 300);
    // The farewell may be long on a narrow screen: wait for the plate.
    var ms = 0;
    while (
        find.byKey(TreasuresPlate.plateKey).evaluate().isEmpty && ms < 40000) {
      await _advance(tester, 100);
      ms += 100;
    }
    await _advance(tester, 800);
    expect(find.byKey(TreasuresPlate.plateKey), findsOneWidget);
    return rig;
  }

  testWidgets('the plate shows the recipe and each taken card', (tester) async {
    await quietFonts(() async {
      await toPlate(tester);
      expect(find.text('Your treasures'), findsOneWidget);
      expect(find.textContaining('Everything you earned on the road'),
          findsOneWidget);
      expect(find.byKey(TreasuresPlate.recipeThumbKey), findsOneWidget);
      expect(find.byKey(TreasuresPlate.cardThumbKey('dragon')), findsOneWidget);
      expect(find.byKey(TreasuresPlate.cardThumbKey('crossroads')),
          findsOneWidget);
      expect(find.byKey(TreasuresPlate.cardThumbKey('mage')), findsNothing);
      // The demo is one run (1 Dec): no "Play again", only "Finish".
      expect(find.text('The night is over. Shall we close the book?'),
          findsOneWidget);
      expect(find.byKey(TreasuresPlate.playAgainKey), findsNothing);
      expect(find.byKey(TreasuresPlate.finishKey), findsOneWidget);
    });
  });

  testWidgets('Save all saves the recipe and every taken card', (tester) async {
    await quietFonts(() async {
      final rig = await toPlate(tester);
      await tester.tap(find.byKey(TreasuresPlate.saveAllKey));
      await _until(tester, () => rig.saved.length >= 3);
      expect(rig.saved.toSet(), {
        'vodyanoy_morning_elixir.png',
        'hex_and_herb_dragon.png',
        'hex_and_herb_crossroads.png',
      });
    });
  });

  testWidgets('Print all prints one page per item, the recipe first',
      (tester) async {
    await quietFonts(() async {
      final rig = await toPlate(tester);
      await tester.tap(find.byKey(TreasuresPlate.printAllKey));
      await _until(tester, () => rig.printed.isNotEmpty);
      expect(rig.printed.length, 1);
      final html = rig.printed.single;
      expect('class="page"'.allMatches(html).length, 3);
      expect(html.indexOf('data:image/png;base64,'),
          lessThan(html.indexOf('card_')));
      expect(html, contains('card_dragon.webp'));
      expect(html, contains('card_crossroads.webp'));
    });
  });

  testWidgets("the cross closes the plate; I'm done opens it again at once",
      (tester) async {
    await quietFonts(() async {
      await toPlate(tester);
      await tester.tap(find.byKey(TreasuresPlate.closeKey));
      await _advance(tester, 300);
      expect(find.byKey(TreasuresPlate.plateKey), findsNothing);
      // The desk and the cards can still be looked at.
      expect(find.byKey(CardTable.stackKey), findsOneWidget);
      await tester.tap(find.byKey(AcademyReturnScreen.imDoneKey));
      await _advance(tester, 300);
      expect(find.byKey(TreasuresPlate.plateKey), findsOneWidget);
      // And no second plate arrives later by itself.
      await _advance(tester, 3000);
      expect(find.byKey(TreasuresPlate.plateKey), findsOneWidget);
    });
  });

  testWidgets(
      'Play again on the plate (when switched on) resets and goes '
      'to the title', (tester) async {
    await quietFonts(() async {
      await toPlate(tester, playAgain: true);
      expect(find.text('Will you walk the road again for more cards?'),
          findsOneWidget);
      await tester.tap(find.byKey(AcademyReturnScreen.playAgainKey));
      await _until(
          tester,
          () =>
              find.byKey(const ValueKey('title_probe')).evaluate().isNotEmpty);
      expect(find.byKey(const ValueKey('title_probe')), findsOneWidget);
      // The stars were forgotten (the progress was reset).
      expect(JournalState.instance.score, 0);
    });
  });

  testWidgets('Finish on the plate opens the last scene', (tester) async {
    await quietFonts(() async {
      final rig = await toPlate(tester);
      await tester.tap(find.byKey(TreasuresPlate.finishKey));
      await _advance(tester, 500);
      expect(rig.routes, contains('/the-end'));
      expect(find.byKey(const ValueKey('the_end_probe')), findsOneWidget);
      // Nothing was reset: the cards are still taken.
      expect(rig.cards.taken, isNotEmpty);
    });
  });

  for (final size in const [Size(390, 844), Size(844, 390), Size(1280, 800)]) {
    testWidgets(
        'rubber ${size.width.toInt()}x${size.height.toInt()}: plate, buttons, Print/Save fit',
        (tester) async {
      await quietFonts(() async {
        await _pump(tester, size: size, stars: 220, deskButtons: true);
        await _toBook(tester);
        await _dropOn(tester, _leaf);
        await _advance(tester, 7000);
        await _advance(tester, 20000);
        await _advance(tester, 2500);
        await _take(tester, 'dragon');
        await _take(tester, 'crossroads');
        // Print and Save under the recipe and under My cards.
        for (final k in [
          CardTable.sheetPrintKey,
          CardTable.sheetSaveKey,
          CardTable.stackPrintKey,
          CardTable.stackSaveKey,
        ]) {
          final r = tester.getRect(find.byKey(k));
          expect(_onScreen(r, size), isTrue, reason: '$k $r');
          expect(r.width, greaterThanOrEqualTo(43.5), reason: '$k');
          expect(r.height, greaterThanOrEqualTo(43.5), reason: '$k');
        }
        expect(
            tester
                .getRect(find.byKey(CardTable.sheetPrintKey))
                .overlaps(tester.getRect(find.byKey(CardTable.stackPrintKey))),
            isFalse);
        expect(
            _onScreen(tester.getRect(find.byKey(AcademyReturnScreen.imDoneKey)),
                size),
            isTrue);
        // Nothing is affordable now: the plate comes by itself.
        var ms = 0;
        while (find.byKey(TreasuresPlate.plateKey).evaluate().isEmpty &&
            ms < 40000) {
          await _advance(tester, 100);
          ms += 100;
        }
        await _advance(tester, 800);
        final plate = tester.getRect(find.byKey(TreasuresPlate.plateKey));
        expect(_onScreen(plate, size), isTrue, reason: 'plate $plate');
        for (final k in [
          TreasuresPlate.saveAllKey,
          TreasuresPlate.printAllKey,
          TreasuresPlate.finishKey,
          TreasuresPlate.closeKey,
        ]) {
          final r = tester.getRect(find.byKey(k));
          expect(_onScreen(r, size), isTrue, reason: '$k $r');
          expect(plate.inflate(1).contains(r.center), isTrue, reason: '$k');
          expect(r.width, greaterThanOrEqualTo(43.5), reason: '$k $r');
          expect(r.height, greaterThanOrEqualTo(43.5), reason: '$k $r');
        }
        for (final k in [
          TreasuresPlate.recipeThumbKey,
          TreasuresPlate.cardThumbKey('dragon'),
          TreasuresPlate.cardThumbKey('crossroads'),
        ]) {
          expect(_onScreen(tester.getRect(find.byKey(k)), size), isTrue);
        }
        expect(tester.takeException(), isNull);
      });
    });
  }

  for (final size in const [Size(390, 844), Size(844, 390)]) {
    final phone = size.width < size.height ? 'portrait' : 'landscape';
    testWidgets('a phone in $phone: places, arrows, fan and tags fit',
        (tester) async {
      await quietFonts(() async {
        final rig = await _pump(tester, size: size, stars: 290);
        await _toBook(tester);
        // The view starts on the shelves: all three places are on screen.
        for (var i = 0; i < 3; i++) {
          expect(
              _onScreen(
                  tester.getRect(find.byKey(ShelfGame.placeKey(i))), size),
              isTrue,
              reason: 'place $i');
          expect(
              _onScreen(
                  tester.getRect(find.byKey(ShelfGame.frameKey(i))), size),
              isTrue,
              reason: 'plate $i');
        }
        // The arrows show only where there is more picture.
        final narrow = size.width < size.height;
        expect(find.byKey(AcademyReturnScreen.arrowRightKey),
            narrow ? findsOneWidget : findsNothing);
        expect(find.byKey(AcademyReturnScreen.arrowLeftKey), findsNothing);
        expect(find.byKey(AcademyReturnScreen.arrowLeftKey), findsNothing);

        await _dropOn(tester, _leaf);
        await _advance(tester, 7000);
        final sheet =
            tester.getRect(find.byKey(AcademyReturnScreen.recipeMiniKey));
        expect(_onScreen(sheet, size), isTrue, reason: 'sheet $sheet');
        await _advance(tester, 20000);
        await _advance(tester, 2500);
        for (final c in rig.cfg.cards) {
          final r = tester.getRect(find.byKey(CardTable.cardKey(c.id)));
          expect(_onScreen(r, size), isTrue, reason: '${c.id} $r');
          final t = tester.getRect(find.byKey(CardTable.tagKey(c.id)));
          expect(_onScreen(t, size), isTrue, reason: 'tag ${c.id} $t');
        }
        final stack = tester.getRect(find.byKey(CardTable.stackKey));
        expect(_onScreen(stack, size), isTrue);
        expect(stack.overlaps(sheet), isFalse);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('on a narrow screen the arrow pans the picture, places follow',
      (tester) async {
    await quietFonts(() async {
      await _pump(tester, size: const Size(390, 844));
      await _toBook(tester);
      final before = tester.getCenter(find.byKey(ShelfGame.placeKey(0)));
      final g = await tester.startGesture(
          tester.getCenter(find.byKey(AcademyReturnScreen.arrowRightKey)));
      await _advance(tester, 600);
      await g.up();
      final after = tester.getCenter(find.byKey(ShelfGame.placeKey(0)));
      expect(after.dx, lessThan(before.dx - 50));
      expect(after.dy, closeTo(before.dy, 0.5));
      expect(find.byKey(AcademyReturnScreen.arrowLeftKey), findsOneWidget);
    });
  });

  // ── The end of the demo (1 Dec) ──────────────────────────────────────────

  group('My treasures', () {
    testWidgets('shows exactly the vault cards and the recipe', (tester) async {
      await quietFonts(() async {
        final rig =
            await _pump(tester, treasuresOnly: true, vault: {'dragon', 'yaga'});
        await _advance(tester, 1000);
        expect(find.byKey(TreasuresPlate.plateKey), findsOneWidget);
        expect(find.byKey(TreasuresPlate.recipeThumbKey), findsOneWidget);
        for (final id in _ids) {
          expect(find.byKey(TreasuresPlate.cardThumbKey(id)),
              {'dragon', 'yaga'}.contains(id) ? findsOneWidget : findsNothing,
              reason: id);
        }
        // One button instead of the question and "Finish"; nothing to buy.
        expect(find.byKey(TreasuresPlate.backKey), findsOneWidget);
        expect(find.byKey(TreasuresPlate.finishKey), findsNothing);
        expect(find.byKey(TreasuresPlate.playAgainKey), findsNothing);
        expect(find.text(rig.cfg.text('end_question')), findsNothing);
        expect(find.byKey(TreasuresPlate.starsLeftKey), findsNothing);
        expect(find.byKey(CardTable.takeKey), findsNothing);
        expect(find.byKey(ShelfGame.bookKey), findsNothing);
      });
    });

    testWidgets('an empty vault shows the recipe only', (tester) async {
      await quietFonts(() async {
        await _pump(tester, treasuresOnly: true, vault: <String>{});
        await _advance(tester, 1000);
        expect(find.byKey(TreasuresPlate.recipeThumbKey), findsOneWidget);
        for (final id in _ids) {
          expect(find.byKey(TreasuresPlate.cardThumbKey(id)), findsNothing);
        }
      });
    });

    testWidgets('Back to title goes to the title', (tester) async {
      await quietFonts(() async {
        await _pump(tester, treasuresOnly: true, vault: {'mage'});
        await _advance(tester, 1000);
        await tester.tap(find.byKey(TreasuresPlate.backKey));
        await _advance(tester, 500);
        expect(find.byKey(const ValueKey('title_probe')), findsOneWidget);
      });
    });

    testWidgets('the cross goes to the title too', (tester) async {
      await quietFonts(() async {
        await _pump(tester, treasuresOnly: true, vault: {'mage'});
        await _advance(tester, 1000);
        await tester.tap(find.byKey(TreasuresPlate.closeKey));
        await _advance(tester, 500);
        expect(find.byKey(const ValueKey('title_probe')), findsOneWidget);
      });
    });

    testWidgets('Save all saves the recipe and the vault cards',
        (tester) async {
      await quietFonts(() async {
        final rig =
            await _pump(tester, treasuresOnly: true, vault: {'dragon', 'yaga'});
        await _advance(tester, 1000);
        await tester.tap(find.byKey(TreasuresPlate.saveAllKey));
        await _until(tester, () => rig.saved.length >= 3);
        expect(rig.saved.toSet(), {
          'vodyanoy_morning_elixir.png',
          'hex_and_herb_dragon.png',
          'hex_and_herb_yaga.png',
        });
      });
    });

    for (final size in const [
      Size(360, 640),
      Size(390, 844),
      Size(844, 390),
      Size(1280, 800)
    ]) {
      testWidgets('rubber ${size.width.toInt()}x${size.height.toInt()}',
          (tester) async {
        await quietFonts(() async {
          await _pump(tester,
              size: size,
              treasuresOnly: true,
              vault: {'crossroads', 'dragon', 'mage', 'yaga'});
          await _advance(tester, 1000);
          final plate = tester.getRect(find.byKey(TreasuresPlate.plateKey));
          expect(_onScreen(plate, size), isTrue, reason: 'plate $plate');
          for (final k in [
            TreasuresPlate.saveAllKey,
            TreasuresPlate.printAllKey,
            TreasuresPlate.backKey,
            TreasuresPlate.closeKey,
          ]) {
            final r = tester.getRect(find.byKey(k));
            expect(_onScreen(r, size), isTrue, reason: '$k $r');
            expect(r.width, greaterThanOrEqualTo(43.5), reason: '$k $r');
            expect(r.height, greaterThanOrEqualTo(43.5), reason: '$k $r');
          }
          expect(tester.takeException(), isNull);
        });
      });
    }
  });

  group('Replay of the demo: the shop is closed', () {
    /// Plays to the dealt fan of a replay and returns the rig.
    Future<_Rig> toReplayFan(WidgetTester tester,
        {Size size = _laptop, int stars = 290}) async {
      final rig = await _pump(tester,
          size: size, stars: stars, replay: true, vault: {'dragon', 'mage'});
      await _toBook(tester);
      await _dropOn(tester, _leaf);
      final said = find.textContaining('The Academy has already paid you');
      var ms = 0, seen = false;
      while (find.byKey(CardTable.tagKey('dragon')).evaluate().isEmpty &&
          ms < 60000) {
        await _advance(tester, 100);
        ms += 100;
        if (said.evaluate().isNotEmpty) seen = true;
        // The count line of the open shop must never be said.
        expect(find.textContaining('You earned'), findsNothing);
      }
      expect(seen, isTrue, reason: 'the shop_closed line was said');
      await _advance(tester, 1500); // the last card lands
      expect(find.byKey(CardTable.tagKey('dragon')), findsOneWidget);
      return rig;
    }

    testWidgets('the fan shows every card; the vault ones are owned, no price',
        (tester) async {
      await quietFonts(() async {
        final rig = await toReplayFan(tester);
        for (final id in _ids) {
          expect(find.byKey(CardTable.cardKey(id)), findsOneWidget, reason: id);
        }
        for (final id in ['dragon', 'mage']) {
          expect(find.byKey(CardTable.tagKey(id)), findsOneWidget);
          expect(
              find.descendant(
                  of: find.byKey(CardTable.tagKey(id)),
                  matching: find.text(rig.cfg.text('owned'))),
              findsOneWidget);
        }
        for (final id in ['crossroads', 'vodyanoy', 'leshy', 'yaga']) {
          expect(find.byKey(CardTable.tagKey(id)), findsNothing, reason: id);
        }
        expect(find.textContaining('★'), findsNothing);
        expect(rig.cards.taken, isEmpty);
      });
    });

    testWidgets('no card can be taken: there is no take button',
        (tester) async {
      await quietFonts(() async {
        final rig = await toReplayFan(tester);
        for (final id in ['dragon', 'crossroads']) {
          await tester.tap(find.byKey(CardTable.cardKey(id)));
          await _advance(tester, 600);
          expect(find.byKey(CardTable.takeKey), findsNothing, reason: id);
          await tester.tapAt(const Offset(20, 780)); // the dim puts it back
          await _advance(tester, 600);
        }
        expect(rig.cards.taken, isEmpty);
        for (final c in rig.cfg.cards) {
          expect(
              canTakeCard(c, rig.cards.taken, JournalState.instance.score,
                  shopClosed: true),
              isFalse);
        }
      });
    });

    testWidgets(
        'the visit ends at once: farewell, then the plate with the '
        'vault cards, the question and Finish; no stars are carried',
        (tester) async {
      await quietFonts(() async {
        final rig = await toReplayFan(tester);
        final farewell = find.text(rig.cfg.text('farewell'));
        var ms = 0, seen = false;
        while (find.byKey(TreasuresPlate.plateKey).evaluate().isEmpty &&
            ms < 60000) {
          await _advance(tester, 100);
          ms += 100;
          if (farewell.evaluate().isNotEmpty) seen = true;
        }
        await _advance(tester, 800);
        expect(seen, isTrue);
        expect(find.byKey(TreasuresPlate.recipeThumbKey), findsOneWidget);
        for (final id in _ids) {
          expect(find.byKey(TreasuresPlate.cardThumbKey(id)),
              {'dragon', 'mage'}.contains(id) ? findsOneWidget : findsNothing,
              reason: id);
        }
        expect(find.text(rig.cfg.text('end_question')), findsOneWidget);
        expect(find.byKey(TreasuresPlate.finishKey), findsOneWidget);
        expect(find.byKey(TreasuresPlate.backKey), findsNothing);
        expect(find.byKey(TreasuresPlate.starsLeftKey), findsNothing);
        final prefs = await tester.runAsync(SharedPreferences.getInstance);
        expect(prefs!.getInt(StarBank.prefsKey), isNull);
        await tester.tap(find.byKey(TreasuresPlate.finishKey));
        await _advance(tester, 500);
        expect(rig.routes, contains('/the-end'));
      });
    });

    testWidgets('the same journey with the shop open still keeps the stars',
        (tester) async {
      await quietFonts(() async {
        await toPlate(tester);
        final prefs = await tester.runAsync(SharedPreferences.getInstance);
        expect(prefs!.getInt(StarBank.prefsKey), isNotNull);
      });
    });

    testWidgets('property: any vault and stars, a replay takes no card',
        (tester) async {
      await quietFonts(() async {
        final random = Random(1201);
        for (var run = 0; run < 3; run++) {
          final vault = {
            for (final id in _ids)
              if (random.nextBool()) id
          };
          final rig = await _pump(tester,
              stars: random.nextInt(600), replay: true, vault: vault);
          await _toBook(tester);
          await _dropOn(tester, _leaf);
          var ms = 0;
          while (find.byKey(TreasuresPlate.plateKey).evaluate().isEmpty &&
              ms < 90000) {
            await _advance(tester, 100);
            ms += 100;
            expect(find.byKey(CardTable.takeKey), findsNothing);
          }
          expect(find.byKey(TreasuresPlate.plateKey), findsOneWidget);
          expect(rig.cards.taken, isEmpty);
          for (final id in _ids) {
            expect(find.byKey(TreasuresPlate.cardThumbKey(id)),
                vault.contains(id) ? findsOneWidget : findsNothing);
          }
          await tester.pumpWidget(const SizedBox());
        }
      });
    });
  });
}
