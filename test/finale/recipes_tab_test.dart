// The Recipes tab: nine ingredients grey until found, full colour with a tick
// once found, and the recipe card text in whole paragraphs, unchanged.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/recipe_data.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/widgets/finale/recipes_tab.dart';

import 'recipe_card_test.dart' show kExpectedCard;

const _ids = [
  'aloe_gel',
  'ginger',
  'turmeric',
  'thyme',
  'marjoram',
  'rosemary',
  'lemon',
  'flaxseed_oil',
  'honey',
];

RecipeDef _recipe() => RecipeDef(
      id: 'vodyanoy_elixir',
      title: 'T',
      separator: ' · ',
      card: kExpectedCard,
      groups: [
        RecipeGroup(source: 'yaga', heading: 'A', ingredients: [
          for (final i in _ids.take(6)) RecipeIngredient(id: i, name: i),
        ]),
        RecipeGroup(source: 'magician', heading: 'B', ingredients: [
          for (final i in _ids.skip(6)) RecipeIngredient(id: i, name: i),
        ]),
      ],
    );

/// A store that cannot be read.
class _BrokenStore extends RecipeStore {
  _BrokenStore() : super.forTesting();
  @override
  bool isTicked(String recipeId, String ingredientId) =>
      throw StateError('unreadable');
}

Widget _app(Widget child) => LanguageScope(
      notifier: LanguageState(),
      child: MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 600, height: 900, child: child),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('splitCardParagraphs', () {
    test('cuts on blank lines and before N. markers only', () {
      final p = splitCardParagraphs(kExpectedCard);
      expect(p.first, "Vodyanoy's Morning Elixir");
      expect(p[1], startsWith('A home recipe, not a medicine.'));
      expect(p[2], startsWith('Room-temperature or warm water'));
      expect(p[3], 'No boiling \u2014 a cold-blended elixir.');
      expect(p[4], startsWith('0. Prepare the aloe'));
      expect(p[8], startsWith('4. Turmeric'));
      expect(p.last, startsWith('Tip: keep rosemary'));
      expect(p.length, 10);
    });

    test('no word is changed: the paragraphs rejoin to the card', () {
      final rejoined = splitCardParagraphs(kExpectedCard).join(' ');
      final flat = kExpectedCard.replaceAll(RegExp(r'\s+'), ' ').trim();
      expect(rejoined.replaceAll(RegExp(r'\s+'), ' '), flat);
    });
  });

  testWidgets('empty store: all nine grey and faint, no ticks',
      (tester) async {
    final store = RecipeStore.forTesting();
    await tester.pumpWidget(_app(RecipesTab(
      recipe: _recipe(),
      store: store,
      progress: FinaleProgress.forTesting(),
    )));
    for (final id in _ids) {
      expect(find.byKey(RecipesTab.iconKey(id)), findsOneWidget);
      expect(find.byKey(RecipesTab.greyKey(id)), findsOneWidget);
      expect(find.byKey(RecipesTab.tickKey(id)), findsNothing);
    }
    final faint = tester.widget<Opacity>(
        find.byKey(RecipesTab.greyKey('lemon')));
    expect(faint.opacity, lessThanOrEqualTo(0.4));
    // The card is a reward of the finale: not shown yet.
    expect(find.byKey(RecipesTab.cardKey), findsNothing);
  });

  testWidgets('one tick turns exactly one ingredient to colour',
      (tester) async {
    final store = RecipeStore.forTesting();
    await tester.pumpWidget(_app(RecipesTab(
      recipe: _recipe(),
      store: store,
      progress: FinaleProgress.forTesting(),
    )));
    store.setTicked('vodyanoy_elixir', 'honey', true);
    await tester.pump();
    expect(find.byKey(RecipesTab.tickKey('honey')), findsOneWidget);
    expect(find.byKey(RecipesTab.greyKey('honey')), findsNothing);
    expect(find.byKey(RecipesTab.greyKey('lemon')), findsOneWidget);
    expect(find.byKey(RecipesTab.tickKey('lemon')), findsNothing);
  });

  testWidgets('all nine ticked: all full colour with a tick', (tester) async {
    final store = RecipeStore.forTesting();
    for (final id in _ids) {
      store.setTicked('vodyanoy_elixir', id, true);
    }
    await tester.pumpWidget(_app(RecipesTab(
      recipe: _recipe(),
      store: store,
      progress: FinaleProgress.forTesting(),
    )));
    for (final id in _ids) {
      expect(find.byKey(RecipesTab.tickKey(id)), findsOneWidget);
      expect(find.byKey(RecipesTab.greyKey(id)), findsNothing);
    }
  });

  testWidgets('a store that cannot be read: all grey, no error',
      (tester) async {
    await tester.pumpWidget(_app(RecipesTab(
      recipe: _recipe(),
      store: _BrokenStore(),
      progress: FinaleProgress.forTesting(),
    )));
    expect(tester.takeException(), isNull);
    for (final id in _ids) {
      expect(find.byKey(RecipesTab.greyKey(id)), findsOneWidget);
    }
  });

  testWidgets('at the finale the card text shows in whole paragraphs',
      (tester) async {
    final progress = FinaleProgress.forTesting()..advance(FinalePhase.finale);
    await tester.pumpWidget(_app(RecipesTab(
      recipe: _recipe(),
      store: RecipeStore.forTesting(),
      progress: progress,
    )));
    expect(find.byKey(RecipesTab.cardKey), findsOneWidget);
    expect(find.text("Vodyanoy's Morning Elixir"), findsOneWidget);
    expect(find.text('No boiling \u2014 a cold-blended elixir.'),
        findsOneWidget);
    expect(
        find.text(
            '2. Let it rest for 10\u201315 minutes.'),
        findsOneWidget);
  });
}
