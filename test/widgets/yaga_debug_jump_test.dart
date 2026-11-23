// Task 7.7 (requirement 1.8): the debug jump icon on the title screen opens
// the Yaga road at the ropes stage.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/audio_state.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/main.dart' show Routes;
import 'package:hex_and_herb/screens/title_screen.dart';
import 'package:hex_and_herb/screens/yaga_road_screen.dart' show YagaRoadArgs;

void main() {
  // The full debug row (only three jumps show by default, 23 Nov).
  TitleScreen.allDebugJumps = true;
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('debug_jump_yaga_road opens Routes.yaga with startAtRopes',
      (tester) async {
    RouteSettings? opened;

    await tester.pumpWidget(LanguageScope(
      notifier: LanguageState(),
      child: AudioStateScope(
        notifier: AudioState(),
        child: MaterialApp(
          home: const TitleScreen(),
          onGenerateRoute: (settings) {
            if (settings.name == Routes.yaga) {
              opened = settings;
              return MaterialPageRoute<void>(
                settings: settings,
                builder: (_) => const Scaffold(body: SizedBox()),
              );
            }
            return null;
          },
        ),
      ),
    ));

    // The title screen loads dialogue and precaches an image before it is
    // ready, so give real async work time to finish.
    final key = find.byKey(const ValueKey('debug_jump_yaga_road'));
    for (var i = 0; i < 50 && key.evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }

    // Debug mode: the icon exists next to the rules jump.
    expect(key, findsOneWidget);
    expect(find.byKey(const ValueKey('debug_jump_rules')), findsOneWidget);

    await tester.tap(key);
    await tester.pump();

    expect(opened, isNotNull);
    expect(opened!.name, Routes.yaga);
    final args = opened!.arguments;
    expect(args, isA<YagaRoadArgs>());
    expect((args as YagaRoadArgs).startAtRopes, isTrue);
  });
}
