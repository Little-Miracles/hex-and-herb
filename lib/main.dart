import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'data/dialogue_service.dart';
import 'data/progress_reset.dart';
import 'game/audio_state.dart';
import 'game/journal_state.dart';
import 'game/language_state.dart';
import 'screens/academy_screen.dart';
import 'screens/crossroads_screen.dart';
import 'screens/intro_screen.dart';
import 'screens/title_screen.dart';
import 'screens/wizard_placeholder_screen.dart';
import 'screens/yaga_placeholder_screen.dart';
import 'theme.dart';

/// Named route constants for the entire game-start flow.
abstract class Routes {
  static const String title      = '/';
  static const String academy    = '/academy';
  static const String intro      = '/intro';
  static const String crossroads = '/crossroads';
  static const String wizard     = '/wizard';
  static const String yaga       = '/yaga';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Development mode: debug builds forget all saved progress on every start, so each run begins at the title; release builds keep it.
  if (kDebugMode) await resetSavedProgress();
  await DialogueService.instance.load();
  await JournalState.instance.load();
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

/// Root application widget.
class HexAndHerbApp extends StatelessWidget {
  const HexAndHerbApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hex & Herb',
      theme: hexTheme(context),
      initialRoute: Routes.title,
      routes: {
        Routes.title:      (_) => const TitleScreen(),
        Routes.academy:    (_) => const AcademyScreen(),
        Routes.intro:      (_) => const IntroScreen(),
        Routes.crossroads: (_) => const CrossroadsScreen(),
        Routes.wizard:     (_) => const WizardPlaceholderScreen(),
        Routes.yaga:       (_) => const YagaPlaceholderScreen(),
      },
      onUnknownRoute: (settings) => MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: Center(child: Text('Unknown route: ${settings.name}')),
        ),
      ),
    );
  }
}
