// Spec game-start, task 7.7: the title screen.
//
// Changes since the first version of the spec: Play now opens the Academy
// (not the intro), and the sound toggle lives in the shared corner controls.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hex_and_herb/data/demo_done.dart';
import 'package:hex_and_herb/data/dialogue_service.dart';
import 'package:hex_and_herb/game/academy_cards.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/star_bank.dart';
import 'package:hex_and_herb/game/treasure_vault.dart';
import 'package:hex_and_herb/data/replay_mode.dart';
import 'package:hex_and_herb/data/session_flag.dart';
import 'package:hex_and_herb/game/place_store.dart';
import 'package:hex_and_herb/widgets/exit_question.dart';
import 'package:hex_and_herb/screens/academy_return_screen.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/main.dart' show Routes;
import 'package:hex_and_herb/screens/title_screen.dart';
import 'package:hex_and_herb/widgets/placeholder_asset.dart';

import '../helpers/quiet_fonts.dart';

/// An asset bundle that cannot find the cover picture.
class _NoCoverBundle extends PlatformAssetBundle {
  @override
  Future<ByteData> load(String key) {
    if (key.contains('cover')) {
      throw FlutterError('Unable to load asset: "$key".');
    }
    return super.load(key);
  }
}

class _Routes extends NavigatorObserver {
  final List<String?> names = [];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      names.add(route.settings.name);
}

Widget _app(Widget home, _Routes routes, {AssetBundle? bundle}) {
  Widget app = MaterialApp(
    home: home,
    navigatorObservers: [routes],
    onGenerateRoute: (s) =>
        MaterialPageRoute<void>(settings: s, builder: (_) => const Scaffold()),
  );
  if (bundle != null) {
    app = DefaultAssetBundle(bundle: bundle, child: app);
  }
  return LanguageScope(
    notifier: LanguageState(),
    child: AudioStateScope(notifier: AudioState(), child: app),
  );
}

/// Lets the real asset loading of the title screen finish.
Future<void> _waitUntilReady(WidgetTester tester) async {
  final play = find.text('Play');
  for (var i = 0; i < 100 && play.evaluate().isEmpty; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    DialogueService.instance.resetForTesting();
    PlaceStore.instance.forgetForTesting();
    SessionFlag.checkedThisLaunch = false;
  });

  // The texts are read with real file access (the screen then finds them
  // already loaded, as in the other widget tests).
  Future<void> loadTexts(WidgetTester tester) =>
      tester.runAsync(() => DialogueService.instance.load()).then((_) {});

  testWidgets('shows a progress indicator while the assets load',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await loadTexts(tester);
    await tester.pumpWidget(_app(const TitleScreen(), _Routes()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Play'), findsNothing);
    await _waitUntilReady(tester);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows the cover picture, the Play button and the sound toggle',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await loadTexts(tester);
    await tester.pumpWidget(_app(const TitleScreen(), _Routes()));
    await _waitUntilReady(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Play'), findsOneWidget);
    expect(find.byIcon(Icons.volume_up), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a missing cover picture shows the "Cover Art" placeholder',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
        _app(const TitleScreen(), _Routes(), bundle: _NoCoverBundle()));
    await _waitUntilReady(tester);
    for (var i = 0;
        i < 20 && find.byType(PlaceholderWidget).evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    final placeholder = find.byType(PlaceholderWidget);
    expect(placeholder, findsOneWidget);
    expect(tester.widget<PlaceholderWidget>(placeholder).label, 'Cover Art');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping Play opens the Academy', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final routes = _Routes();
    await loadTexts(tester);
    await tester.pumpWidget(_app(const TitleScreen(), routes));
    await _waitUntilReady(tester);
    await tester.tap(find.text('Play'));
    await tester.pump();
    // The cover comes alive first (5 s), then the Academy.
    expect(routes.names.last, isNot(Routes.academy));
    for (var i = 0; i < 26; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(routes.names.last, Routes.academy);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });

  // 2 Dec: a saved run is never erased by one tap, and an interrupted run
  // is offered back from its last finished step.
  Future<void> pumpWithSave(WidgetTester tester, _Routes routes,
      {bool sessionOpen = false}) async {
    SharedPreferences.setMockInitialValues({
      PlaceStore.prefsKey: '{"route":"/crossroads","args":{}}',
      if (sessionOpen) SessionFlag.prefsKey: true,
    });
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await loadTexts(tester);
    await tester.runAsync(() => PlaceStore.instance.load());
    await tester.pumpWidget(_app(const TitleScreen(), routes));
    await _waitUntilReady(tester);
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets(
      'Play with a saved run asks first; Back keeps the run',
      (tester) => quietFonts(() async {
            final routes = _Routes();
            await pumpWithSave(tester, routes);
            expect(find.byKey(ExitQuestion.questionKey), findsNothing);
            await tester.tap(find.text('Play'));
            await tester.pump();
            expect(
                find.text(
                    'Start a new game? Your saved progress will be erased.'),
                findsOneWidget);
            tester.widget<ExitQuestion>(find.byType(ExitQuestion)).onCancel();
            await tester.pump();
            expect(find.byKey(ExitQuestion.questionKey), findsNothing);
            expect(PlaceStore.instance.place, isNotNull);
            expect(find.text('Continue'), findsOneWidget);
            for (var i = 0; i < 10; i++) {
              await tester.pump(const Duration(milliseconds: 200));
            }
            expect(routes.names.contains(Routes.academy), isFalse);
            await tester.pumpWidget(const SizedBox());
          }));

  testWidgets(
      'an interrupted run: the plate offers to continue; Not now closes it',
      (tester) => quietFonts(() async {
            await pumpWithSave(tester, _Routes(), sessionOpen: true);
            expect(find.textContaining('Your last game was interrupted'),
                findsOneWidget);
            expect(find.byKey(ExitQuestion.yesKey), findsOneWidget);
            tester.widget<ExitQuestion>(find.byType(ExitQuestion)).onCancel();
            await tester.pump();
            expect(find.byKey(ExitQuestion.questionKey), findsNothing);
            expect(find.text('Continue'), findsOneWidget);
            await tester.pumpWidget(const SizedBox());
          }));

  testWidgets(
      'a run left by the door (no open mark): no plate',
      (tester) => quietFonts(() async {
            await pumpWithSave(tester, _Routes());
            expect(find.textContaining('interrupted'), findsNothing);
            await tester.pumpWidget(const SizedBox());
          }));

  testWidgets('a tap on the living cover skips to the Academy', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final routes = _Routes();
    await loadTexts(tester);
    await tester.pumpWidget(_app(const TitleScreen(), routes));
    await _waitUntilReady(tester);
    await tester.tap(find.text('Play'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(routes.names.last, isNot(Routes.academy));
    // A player taps the picture once it is on screen. A frame that is still
    // decoding has no size, so the cover has no width (2 Dec).
    final cover = find.byKey(const ValueKey('title_cover'));
    for (var i = 0;
        i < 50 &&
            tester.getSize(cover).width == 0 &&
            !routes.names.contains(Routes.academy);
        i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(tester.getSize(cover).width, greaterThan(0));
    expect(routes.names.last, isNot(Routes.academy));
    await tester.tap(cover);
    await tester.pump();
    expect(routes.names.last, Routes.academy);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });

  Future<void> pumpAfterDemo(WidgetTester tester, _Routes routes,
      {Size size = const Size(1280, 800)}) async {
    SharedPreferences.setMockInitialValues({DemoDone.prefsKey: true});
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await loadTexts(tester);
    await tester.pumpWidget(_app(const TitleScreen(), routes));
    final line = find.byKey(TitleScreen.demoDoneKey);
    for (var i = 0; i < 100 && line.evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets(
      'after the demo: "My treasures" and "Replay the demo", no Play '
      'and no Continue (1 Dec)', (tester) async {
    await pumpAfterDemo(tester, _Routes());
    expect(find.byKey(TitleScreen.demoDoneKey), findsOneWidget);
    expect(find.text('My treasures'), findsOneWidget);
    expect(find.text('Replay the demo'), findsOneWidget);
    expect(find.text('Play'), findsNothing);
    expect(find.text('Continue'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('before the demo: Play as before, no treasures buttons',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await loadTexts(tester);
    await tester.pumpWidget(_app(const TitleScreen(), _Routes()));
    await _waitUntilReady(tester);
    expect(find.text('Play'), findsOneWidget);
    expect(find.text('My treasures'), findsNothing);
    expect(find.text('Replay the demo'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      '"Replay the demo": progress reset, stars 0, replay flag on, '
      'the vault kept, then the Academy', (tester) async {
    final routes = _Routes();
    await pumpAfterDemo(tester, routes);
    SharedPreferences.setMockInitialValues({
      DemoDone.prefsKey: true,
      TreasureVault.prefsKey: '["dragon"]',
      StarBank.prefsKey: 77,
      AcademyCardsStore.prefsKey: '["mage"]',
    });
    await tester.runAsync(() => AcademyCardsStore.instance.add('mage'));
    await tester.tap(find.byKey(TitleScreen.replayKey));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    for (var i = 0; i < 26; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(routes.names.last, Routes.academy);
    expect(AcademyCardsStore.instance.taken, isEmpty);
    final prefs = await tester.runAsync(SharedPreferences.getInstance);
    expect(prefs!.getInt(StarBank.prefsKey), 0);
    expect(prefs.getBool(ReplayMode.prefsKey), isTrue);
    expect(prefs.getString(TreasureVault.prefsKey), '["dragon"]');
    expect(prefs.getString(AcademyCardsStore.prefsKey), isNull);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('"My treasures" opens the treasures view', (tester) async {
    final routes = _Routes();
    await pumpAfterDemo(tester, routes);
    await tester.tap(find.byKey(TitleScreen.myTreasuresKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(routes.names.length, 2);
    expect(find.byType(AcademyReturnScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final size in const [
    Size(360, 640),
    Size(390, 844),
    Size(844, 390),
    Size(1280, 800),
  ]) {
    testWidgets(
        'after the demo: rubber at ${size.width.toInt()}x'
        '${size.height.toInt()}', (tester) async {
      await pumpAfterDemo(tester, _Routes(), size: size);
      for (final key in [
        TitleScreen.demoDoneKey,
        TitleScreen.myTreasuresKey,
        TitleScreen.replayKey,
      ]) {
        final r = tester.getRect(find.byKey(key));
        expect(r.left, greaterThanOrEqualTo(-0.5), reason: '$key');
        expect(r.top, greaterThanOrEqualTo(-0.5), reason: '$key');
        expect(r.right, lessThanOrEqualTo(size.width + 0.5), reason: '$key');
        expect(r.bottom, lessThanOrEqualTo(size.height + 0.5), reason: '$key');
      }
      expect(tester.getSize(find.byKey(TitleScreen.myTreasuresKey)).height,
          greaterThanOrEqualTo(44));
      expect(tester.getSize(find.byKey(TitleScreen.replayKey)).height,
          greaterThanOrEqualTo(44));
      // The cover keeps a real share of the screen.
      expect(tester.getSize(find.byKey(const ValueKey('title_cover'))).height,
          greaterThan(size.height * 0.3));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
