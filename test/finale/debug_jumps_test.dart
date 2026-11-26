// The finale debug jumps on the title screen and the FinaleDebug helper.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/data/recipe_data.dart';
import 'package:hex_and_herb/game/artifacts_state.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/finale/finale_debug.dart';
import 'package:hex_and_herb/game/finale/finale_progress.dart';
import 'package:hex_and_herb/game/journal_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/recipe_store.dart';
import 'package:hex_and_herb/main.dart' show Routes;
import 'package:hex_and_herb/screens/title_screen.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart' show LabArgs;
import 'package:shared_preferences/shared_preferences.dart';

class _Routes extends NavigatorObserver {
  final List<String?> names = [];
  final List<Object?> args = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    names.add(route.settings.name);
    args.add(route.settings.arguments);
  }
}

Widget _app(_Routes routes) => LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(
          home: const TitleScreen(),
          navigatorObservers: [routes],
          onGenerateRoute: (s) => MaterialPageRoute<void>(
              settings: s, builder: (_) => const Scaffold()),
        ),
      ),
    );

Future<void> _ready(WidgetTester tester) async {
  final key = find.byKey(const ValueKey('debug_jump_final_book'));
  for (var i = 0; i < 100 && key.evaluate().isEmpty; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

const _jumps = {
  'debug_jump_lab_gathering': 'Lab: gathering',
  'debug_jump_brew': 'Crossroads: both halves in, the arrival and the brew',
  'debug_jump_give': 'Vodyanoy: give the elixir, then the farewell',
  'debug_jump_final_book': 'Final book',
  'debug_jump_academy_return':
      'Academy after the quest: the shelf and the cards, 300 stars',
};

const _existing = [
  'debug_jump_rules',
  'debug_jump_yaga_road',
  'debug_jump_wizard_road',
  'debug_jump_wizard_yaga',
  'debug_jump_wizard_castle',
  'debug_jump_wizard_lab',
];

ArtifactsState _satchel({List<String> collected = const []}) =>
    ArtifactsState.fromItems([
      for (final id in [
        'herbal_base',
        'magician_part',
        'elixir',
        'flaxseed_oil_spoon'
      ])
        ArtifactItem(
            id: id,
            label: id,
            image: '',
            collected: collected.contains(id),
            gather: false),
    ]);

JournalState _journal() => JournalState.fromDefs(const [
      JournalEntryDef(id: 'guest_vodyanoy', text: 'Guest', points: [30]),
      JournalEntryDef(id: 'yaga_base', text: 'Base', points: [20]),
      JournalEntryDef(id: 'magician_essence', text: 'Essence', points: [20]),
    ]);

class _BrokenSatchel extends ArtifactsState {
  @override
  Future<void> load() => Future<void>.error(StateError('no data'));
}

void main() {
  // The full debug row (only three jumps show by default, 23 Nov).
  TitleScreen.allDebugJumps = true;
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DialogueService.instance.resetForTesting();
  });

  group('title screen', () {
    testWidgets('exact tooltips, old jumps remain, new jumps open screens',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final routes = _Routes();
      await tester.pumpWidget(_app(routes));
      await _ready(tester);
      _jumps.forEach((key, tip) {
        final finder = find.byKey(ValueKey(key));
        expect(finder, findsOneWidget, reason: key);
        expect(tester.widget<IconButton>(finder).tooltip, tip);
      });
      for (final key in _existing) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }

      // Each new jump opens its screen (one test: the title loads its data
      // from the bundle once per isolate).
      Future<void> tapAndWait(String key, String route) async {
        final before = routes.names.length;
        await tester.tap(find.byKey(ValueKey(key)));
        for (var i = 0; i < 60 && routes.names.length == before; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 50)));
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(routes.names.last, route, reason: key);
        // Back to the title for the next tap.
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump(const Duration(seconds: 1));
      }

      await tapAndWait('debug_jump_lab_gathering', Routes.wizardLab);
      final labArgs = routes.args.last;
      expect(labArgs, isA<LabArgs>());
      expect((labArgs as LabArgs).skipGreeting, isTrue);
      await tapAndWait('debug_jump_brew', Routes.crossroads);
      await tapAndWait('debug_jump_give', Routes.crossroads);
      await tapAndWait('debug_jump_final_book', Routes.crossroads);
      await tapAndWait('debug_jump_academy_return', Routes.academyReturn);
      expect(JournalState.instance.score, 300);
    });
  });

  group('FinaleDebug', () {
    test('prepareBrew: both parts, nine ticks, tasks open, phase none',
        () async {
      await RecipeData.instance.load();
      final satchel = _satchel();
      final recipes = RecipeStore.forTesting();
      final progress = FinaleProgress.forTesting();
      final journal = _journal();
      await FinaleDebug(
        journal: journal,
        satchel: satchel,
        recipes: recipes,
        progress: progress,
      ).prepareBrew();
      expect(satchel.carried.map((i) => i.id),
          containsAll(['herbal_base', 'magician_part']));
      expect(recipes.tickedOf(FinaleDebug.recipeId),
          FinaleDebug.allIngredients.toSet());
      expect(journal.has('guest_vodyanoy'), isTrue);
      expect(journal.entry('yaga_base')!.done, isFalse);
      expect(progress.phase, FinalePhase.none);
    });

    test('prepareGive: elixir and spoon, phase mixed', () async {
      final satchel = _satchel();
      final progress = FinaleProgress.forTesting();
      await FinaleDebug(
        journal: _journal(),
        satchel: satchel,
        recipes: RecipeStore.forTesting(),
        progress: progress,
      ).prepareGive();
      expect(satchel.carried.map((i) => i.id),
          containsAll(['elixir', 'flaxseed_oil_spoon']));
      expect(progress.phase, FinalePhase.mixed);
    });

    test('prepareFinal: every task done, nine ticks, finale phase', () async {
      final recipes = RecipeStore.forTesting();
      final progress = FinaleProgress.forTesting();
      final journal = _journal();
      await FinaleDebug(
        journal: journal,
        satchel: _satchel(),
        recipes: recipes,
        progress: progress,
      ).prepareFinal();
      for (final id in FinaleDebug.tasks) {
        expect(journal.entry(id)!.done, isTrue, reason: id);
      }
      expect(recipes.tickedOf(FinaleDebug.recipeId).length, 9);
      expect(progress.phase, FinalePhase.finale);
    });

    test('prepareLab: the three ticks go, the Magician part is not carried',
        () async {
      final recipes = RecipeStore.forTesting();
      for (final id in FinaleDebug.allIngredients) {
        recipes.setTicked(FinaleDebug.recipeId, id, true);
      }
      final progress = FinaleProgress.forTesting()
        ..advance(FinalePhase.labDone);
      await FinaleDebug(
        journal: _journal(),
        satchel: _satchel(collected: ['magician_part']),
        recipes: recipes,
        progress: progress,
      ).prepareLab();
      expect(recipes.isTicked(FinaleDebug.recipeId, 'lemon'), isFalse);
      expect(recipes.isTicked(FinaleDebug.recipeId, 'aloe_gel'), isTrue);
      expect(progress.phase, FinalePhase.none);
    });

    test('a failure leaves the progress as it was', () async {
      final progress = FinaleProgress.forTesting()..advance(FinalePhase.warm);
      final journal = _journal();
      final debug = FinaleDebug(
        journal: journal,
        satchel: _BrokenSatchel(),
        recipes: RecipeStore.forTesting(),
        progress: progress,
      );
      await expectLater(debug.prepareFinal(), throwsA(isA<StateError>()));
      expect(progress.phase, FinalePhase.warm);
      expect(journal.entries, isEmpty);
    });
  });
}
