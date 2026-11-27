// Spec points-balance, part C: the treasures plate tells how many stars were
// spent and how many are kept for the next journey.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/academy_return_config.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/widgets/academy/treasures_plate.dart';

import '../helpers/quiet_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in const [Size(390, 844), Size(844, 390), Size(1280, 800)]) {
    testWidgets(
        'stars_left shows spent and left at '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await quietFonts(() async {
        GoogleFonts.config.allowRuntimeFetching = false;
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final cfg = (await tester.runAsync(() => AcademyReturnConfig.load()))!;
        await tester.pumpWidget(LanguageScope(
          notifier: LanguageState(),
          child: MaterialApp(
            home: Scaffold(
              body: TreasuresPlate(
                config: cfg,
                recipeImage: null,
                cards: const [],
                spent: 200,
                left: 78,
                onSaveAll: () {},
                onPrintAll: () {},
                onPlayAgain: () {},
                onFinish: () {},
                onClose: () {},
              ),
            ),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 100));
        final want = cfg
            .text('stars_left')
            .replaceAll('{spent}', '200')
            .replaceAll('{left}', '78');
        expect(want, startsWith('You spent 200 ★ on cards. 78 ★ are left'));
        final line = find.byKey(TreasuresPlate.starsLeftKey);
        expect(line, findsOneWidget);
        expect(find.text(want), findsOneWidget);
        // The line sits inside the plate.
        final plate = tester.getRect(find.byKey(TreasuresPlate.plateKey));
        expect(plate.inflate(1).contains(tester.getCenter(line)), isTrue);
      });
    });
  }
}
