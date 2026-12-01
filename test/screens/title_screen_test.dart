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
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/main.dart' show Routes;
import 'package:hex_and_herb/screens/title_screen.dart';
import 'package:hex_and_herb/widgets/placeholder_asset.dart';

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
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    DialogueService.instance.resetForTesting();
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
    for (var i = 0; i < 20 && find.byType(PlaceholderWidget).evaluate().isEmpty;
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
    await tester.tap(find.byKey(const ValueKey('title_cover')));
    await tester.pump();
    expect(routes.names.last, Routes.academy);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('after the demo: a golden line, no Play and no Continue '
      '(1 Dec)', (tester) async {
    SharedPreferences.setMockInitialValues({DemoDone.prefsKey: true});
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await loadTexts(tester);
    await tester.pumpWidget(_app(const TitleScreen(), _Routes()));
    final line = find.byKey(TitleScreen.demoDoneKey);
    for (var i = 0; i < 100 && line.evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(line, findsOneWidget);
    expect(find.text('Play'), findsNothing);
    expect(find.text('Continue'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
