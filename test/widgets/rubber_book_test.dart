// Rubber panels (25 Nov): the book pages and the windows over the Academy
// scale with their width and never overflow on a 320 px phone or a 1280 px
// laptop.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/academy_texts.dart';
import 'package:hex_and_herb/data/recipe_data.dart';
import 'package:hex_and_herb/data/story_data.dart';
import 'package:hex_and_herb/data/yaga_kitchen_config.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/game/storeroom_state.dart';
import 'package:hex_and_herb/widgets/artifacts_page.dart';
import 'package:hex_and_herb/widgets/book_overlay.dart';
import 'package:hex_and_herb/widgets/finale/recipes_tab.dart';
import 'package:hex_and_herb/widgets/journal_page.dart';
import 'package:hex_and_herb/widgets/play/herbarium_page.dart';
import 'package:hex_and_herb/widgets/recipe_section.dart';
import 'package:hex_and_herb/widgets/satchel_pick.dart';
import 'package:hex_and_herb/widgets/scroll_text.dart';
import 'package:hex_and_herb/widgets/storeroom_window.dart';

import '../helpers/no_overflow.dart';
import '../helpers/quiet_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> loadAll(WidgetTester t) => t.runAsync(() async {
        await StoreroomState.instance.load();
        await ArtifactsState.instance.load();
        await RecipeData.instance.load();
        await RecipeStore.instance.load();
        await StoryData.instance.load();
        await AcademyTexts.instance.load();
        await JournalState.instance.load();
      });

  testWidgets('StoreroomWindow does not overflow', (t) async {
    await expectNoOverflow(t, const StoreroomWindow(),
        prepare: () => loadAll(t));
  });

  testWidgets('SatchelPickWindow does not overflow', (t) async {
    await expectNoOverflow(
        t, SatchelPickWindow(title: 'Pick one', onPick: (_) => 'Not that.'),
        prepare: () async {
      await loadAll(t);
      final st = StoreroomState.instance..reset();
      for (final item in st.items.take(5)) {
        st.tap(item.id, 5000 + item.id.length);
      }
    });
  });

  testWidgets('ScrollTextWindow does not overflow', (t) async {
    await expectNoOverflow(
        t,
        Center(
          child: ScrollTextWindow(heading: 'A heading', lines: [
            for (var i = 0; i < 4; i++)
              'A long line of the scroll that has to wrap on a narrow phone.'
          ]),
        ));
  });

  testWidgets('ArtifactsPage does not overflow', (t) async {
    await expectNoOverflow(t, const ArtifactsPage(), prepare: () => loadAll(t));
  });

  testWidgets('JournalPage does not overflow', (t) async {
    await expectNoOverflow(
        t, const JournalPage(greeting: 'A greeting for the first page.'),
        prepare: () => loadAll(t));
  });

  testWidgets('RecipeSection does not overflow', (t) async {
    await expectNoOverflow(
        t,
        Builder(
            builder: (_) => SingleChildScrollView(
                child: RecipeSection(
                    recipe: RecipeData.instance.recipe('vodyanoy_elixir')!,
                    store: RecipeStore.instance))),
        prepare: () => loadAll(t));
  });

  testWidgets('RecipesTab does not overflow', (t) async {
    await expectNoOverflow(
        t,
        RecipesTab(
            recipe: RecipeData.instance.recipe('vodyanoy_elixir')!,
            store: RecipeStore.instance,
            showCard: true),
        prepare: () => loadAll(t));
  });

  testWidgets('HerbariumPage does not overflow', (t) async {
    late YagaKitchenConfig kc;
    await expectNoOverflow(
        t,
        Builder(
            builder: (_) => HerbariumPage(
                kitchen: kc,
                backdropPath: 'unused',
                onFind: () {})), prepare: () async {
      kc = (await t.runAsync(() => YagaKitchenConfig.load()))!;
    });
  });

  testWidgets('BookOverlay does not overflow', (t) async {
    await quietFonts(() async {
      addTearDown(t.view.reset);
      late BuildContext ctx;
      BookOverlay.resetForTesting();
      for (final size in const [Size(320, 640), Size(1280, 800)]) {
        t.view
          ..devicePixelRatio = 1
          ..physicalSize = size;
        await t.pumpWidget(
            withScopes(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
          ctx = c;
          return const SizedBox.expand();
        })))));
        BookOverlay.open(ctx);
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 300)));
        await t.pump(const Duration(seconds: 1));
        await t.pump(const Duration(seconds: 1));
        expect(t.takeException(), isNull, reason: 'at ${size.width}');
        BookOverlay.close(ctx);
        await t.pump(const Duration(seconds: 1));
        BookOverlay.resetForTesting();
      }
    });
  });
}
