import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'data/dialogue_service.dart';
import 'data/progress_reset.dart';
import 'data/replay_mode.dart';
import 'data/session_flag.dart';
import 'game/audio_service.dart';
import 'data/wizard_road_config.dart';
import 'game/audio_state.dart';
import 'game/journal_state.dart';
import 'game/language_state.dart';
import 'game/place_store.dart';
import 'game/visit_store.dart';
import 'screens/academy_return_screen.dart';
import 'screens/academy_screen.dart';
import 'screens/crossroads_screen.dart';
import 'screens/intro_screen.dart';
import 'screens/the_end_screen.dart';
import 'screens/title_screen.dart';
import 'screens/wizard_lab_screen.dart';
import 'screens/wizard_road_screen.dart';
import 'screens/yaga_hut_screen.dart';
import 'screens/yaga_road_screen.dart';
import 'theme.dart';
import 'widgets/pause_host.dart';

/// Named route constants for the entire game-start flow.
abstract class Routes {
  static const String title      = '/';
  static const String academy    = '/academy';
  static const String academyReturn = '/academy-return';
  static const String intro      = '/intro';
  static const String crossroads = '/crossroads';
  static const String wizard     = '/wizard';
  static const String yaga       = '/yaga';
  static const String yagaHut    = '/yaga-hut';
  static const String wizardLab  = '/wizard-lab';
  static const String theEnd     = '/the-end';
}

/// Fade-in page transition (500 ms unless [duration] is given) used by the
/// Baba Yaga road and hut and the Wizard's road and laboratory.
class FadeRoute<T> extends PageRouteBuilder<T> {
  FadeRoute({
    required WidgetBuilder builder,
    RouteSettings? settings,
    Duration duration = const Duration(milliseconds: 500),
  }) : super(
          settings: settings,
          transitionDuration: duration,
          reverseTransitionDuration: duration,
          pageBuilder: (context, _, __) => builder(context),
          transitionsBuilder: (_, animation, __, child) =>
              FadeTransition(opacity: animation, child: child),
        );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Debug builds: the title's "Keep progress" switch (default ON) decides
  // whether the saved progress is erased at start. Release builds never erase.
  if (kDebugMode && !await DebugKeepProgress.read()) {
    await resetSavedProgress();
  }
  await PlaceStore.instance.load();
  await VisitStore.instance.load();
  await DialogueService.instance.load();
  await JournalState.instance.load();
  await ReplayMode.isOn(); // the grey demo stars know it at once
  final audioState = AudioState();
  await audioState.init();
  final languageState = LanguageState();
  await languageState.init();
  runApp(
    AudioStateScope(
      notifier: audioState,
      child: LanguageScope(
        notifier: languageState,
        child: const HexAndHerbApp(),
      ),
    ),
  );
}

/// The app's navigator, for leaving the game from the exit door's question
/// (it is shown above the navigator, by the pause host).
final GlobalKey<NavigatorState> appNavigator = GlobalKey<NavigatorState>();

/// The exit door: keep the progress (it is saved as the game goes, so the
/// title shows Continue) or erase it; then the title screen.
Future<void> leaveGame({required bool keepProgress}) async {
  AudioService.instance.stopLayer().ignore();
  // Left by the door: not an interruption (2 Dec).
  await SessionFlag.close();
  if (!keepProgress) await resetAll();
  appNavigator.currentState
      ?.pushNamedAndRemoveUntil(Routes.title, (_) => false);
}

/// Root application widget.
class HexAndHerbApp extends StatelessWidget {
  const HexAndHerbApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hex & Herb',
      theme: hexTheme(context),
      navigatorKey: appNavigator,
      builder: (context, child) => PauseHost(
          onLeave: leaveGame, child: child ?? const SizedBox.shrink()),
      initialRoute: Routes.title,
      routes: {
        Routes.title:      (_) => const TitleScreen(),
        Routes.academy:    (_) => const AcademyScreen(),
        Routes.theEnd:     (_) => const TheEndScreen(),
        Routes.intro:      (_) => const IntroScreen(),
        Routes.crossroads: (_) => const CrossroadsScreen(),
      },
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case Routes.academyReturn:
            // No transition: the crossroads drop already shows the
            // Academy's first frame, and this screen starts on it.
            return FadeRoute<void>(
              settings: settings,
              duration: Duration.zero,
              builder: (_) => const AcademyReturnScreen(),
            );
          case Routes.yaga:
            final args = settings.arguments;
            return FadeRoute<void>(
              settings: settings,
              builder: (_) => YagaRoadScreen(
                args: args is YagaRoadArgs ? args : const YagaRoadArgs(),
              ),
            );
          case Routes.wizard:
            final wizardArgs = settings.arguments;
            return FadeRoute<Object?>(
              settings: settings,
              builder: (_) => WizardRoadScreen(
                args: wizardArgs is WizardRoadArgs ? wizardArgs : null,
              ),
            );
          case Routes.wizardLab:
            // The fade length is data (open.fadeMs); 700 ms until it is read.
            final fadeMs =
                WizardRoadConfig.lastGood?.open.fadeMs ?? 700;
            final labArgs = settings.arguments;
            return FadeRoute<void>(
              settings: settings,
              duration: Duration(milliseconds: fadeMs),
              builder: (_) => WizardLabScreen(
                skipGreeting: labArgs is LabArgs && labArgs.skipGreeting,
              ),
            );
          case Routes.yagaHut:
            return FadeRoute<void>(
              settings: settings,
              builder: (_) => const YagaHutScreen(),
            );
        }
        return null;
      },
      onUnknownRoute: (settings) => MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: Center(child: Text('Unknown route: ${settings.name}')),
        ),
      ),
    );
  }
}
