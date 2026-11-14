// The crossroads want the candle (14 Nov): the satchel in the top bar glows
// and opens the satchel window; a wrong thing says why and keeps the window
// open, the candle closes it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/game/language_state.dart';
import 'package:hex_and_herb/game/storeroom_state.dart';
import 'package:hex_and_herb/widgets/satchel_button.dart';
import 'package:hex_and_herb/widgets/satchel_pick.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/quiet_fonts.dart';

void main() {
  testWidgets('the satchel window: wrong things say why, the candle closes it',
      (tester) async {
    await quietFonts(() async {
      SharedPreferences.setMockInitialValues({});
      await tester.binding.setSurfaceSize(const Size(1000, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final st = StoreroomState.instance;
      await tester.runAsync(st.load);
      st.reset();
      for (final id in [
        'crossroads_spell',
        'scroll_2',
        'candle',
        'teddy_bear'
      ]) {
        st.toggle(id);
      }
      final picks = <String>[];
      late BuildContext ctx;
      await tester.pumpWidget(LanguageScope(
        notifier: LanguageState(),
        child: MaterialApp(
          home: Scaffold(body: Builder(builder: (c) {
            ctx = c;
            return const Align(
                alignment: Alignment.topRight, child: SatchelButton());
          })),
        ),
      ));
      await tester.pump();
      // The packed satchel is in the bar; a scene takes it over.
      expect(find.byKey(SatchelButton.buttonKey), findsOneWidget);
      SatchelButton.takeOver.value = () => showSatchelPick(
            ctx,
            title: 'What will light the crossroads?',
            onPick: (id) {
              picks.add(id);
              return id == 'candle' ? null : 'No, not that.';
            },
          );
      addTearDown(() => SatchelButton.takeOver.value = null);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(SatchelButton.buttonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Everything packed lies inside, the useless bear too.
      for (final id in [
        'book',
        'crossroads_spell',
        'scroll_2',
        'candle',
        'teddy_bear'
      ]) {
        expect(find.byKey(SatchelPickWindow.itemKey(id)), findsOneWidget,
            reason: id);
      }
      await tester.tap(find.byKey(SatchelPickWindow.itemKey('teddy_bear')));
      await tester.pump();
      expect(find.byKey(SatchelPickWindow.noteKey), findsOneWidget);
      expect(find.byType(SatchelPickWindow), findsOneWidget);

      await tester.tap(find.byKey(SatchelPickWindow.itemKey('candle')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SatchelPickWindow), findsNothing);
      expect(picks, ['teddy_bear', 'candle']);

      // Without a scene the glow stops.
      SatchelButton.takeOver.value = null;
      await tester.pump(const Duration(seconds: 1));
      tester.takeException();
    });
  });
}
