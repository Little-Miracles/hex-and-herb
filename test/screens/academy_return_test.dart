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
import 'package:hex_and_herb/widgets/academy/recipe_card_view.dart';
import 'package:hex_and_herb/widgets/academy/shelf_game.dart';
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
  bool printOk = true;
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
                  return rig.printOk;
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
      // Three places, three plates.
      for (var i = 0; i < 3; i++) {
        expect(find.byKey(ShelfGame.plateKey(i)), findsOneWidget);
      }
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
        expect(tester.getRect(find.byKey(ShelfGame.plateKey(i))).top,
            greaterThan(before[i].bottom - 1));
      }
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
      await _advance(tester, 300);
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
      expect(find.text('150 ★'), findsNWidgets(5));
      expect(find.text('50 ★'), findsOneWidget);
      expect(JournalState.instance.score, 300);
    });
  });

  testWidgets('a card the stars do not reach has a dimmed tag', (tester) async {
    await quietFonts(() async {
      await _pump(tester, stars: 90); // 100 in all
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
      expect(JournalState.instance.score, 150);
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
      final rig = await _pump(tester, stars: 90); // 100 stars in all
      await _toCards(tester);
      await tester.tap(find.byKey(CardTable.cardKey('mage')));
      await _advance(tester, 600);
      expect(
          tester
              .widget<ElevatedButton>(find.byKey(CardTable.takeKey))
              .onPressed,
          isNull);
      expect(rig.cards.has('mage'), isFalse);
      expect(JournalState.instance.score, 100);
      await tester.tapAt(const Offset(30, 500));
      await _advance(tester, 600);
      // The cheap Crossroads card can still be taken; the line is shown.
      await tester.tap(find.byKey(CardTable.cardKey('crossroads')));
      await _advance(tester, 600);
      expect(find.byKey(CardTable.crossroadsLineKey), findsOneWidget);
      await tester.tap(find.byKey(CardTable.takeKey));
      await _advance(tester, 1000);
      expect(JournalState.instance.score, 50);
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

  testWidgets('Play again shows after a card is taken and goes to the title',
      (tester) async {
    await quietFonts(() async {
      await _pump(tester, stars: 290);
      await _toCards(tester);
      expect(find.byKey(AcademyReturnScreen.playAgainKey), findsNothing);
      await _take(tester, 'dragon');
      await tester.tap(find.byKey(AcademyReturnScreen.playAgainKey));
      for (var i = 0;
          i < 60 &&
              find.byKey(const ValueKey('title_probe')).evaluate().isEmpty;
          i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byKey(const ValueKey('title_probe')), findsOneWidget);
    });
  });

  testWidgets('nothing affordable: the farewell and Play again',
      (tester) async {
    await quietFonts(() async {
      await _pump(tester, stars: 0); // 10 from the leaf: below every price
      await _toCards(tester);
      expect(find.byKey(AcademyReturnScreen.playAgainKey), findsOneWidget);
    });
  });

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
                  tester.getRect(find.byKey(ShelfGame.plateKey(i))), size),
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
        final sheet = tester.getRect(find.byKey(AcademyReturnScreen.recipeMiniKey));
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
}
