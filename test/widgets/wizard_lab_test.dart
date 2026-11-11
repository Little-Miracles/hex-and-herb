// Task 7.4: the Wizard's laboratory. The picture, the mist and the Wizard
// fading in, the two bubbles one after the other, the drag and the automatic
// pan, the hint, the Top_Bar as the only control, no automatic navigation, the
// life layer letting touches through, a missing picture and the bubble never
// covering the Wizard on the four layouts.
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/widgets/book_button.dart';
import 'package:hex_and_herb/widgets/glow_mist.dart';
import 'package:hex_and_herb/widgets/lab_life.dart';
import 'package:hex_and_herb/widgets/placeholder_asset.dart';
import 'package:hex_and_herb/widgets/top_bar.dart';

import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);
const Size _phone = Size(360, 780);

const Map<String, Size> _layouts = {
  'phonePortrait': Size(360, 780),
  'tabletPortrait': Size(768, 1024),
  'landscape': Size(1280, 800),
  'phoneLandscape': Size(844, 390),
};

/// Puts the laboratory on screen at [size].
Future<WizardRig> _pumpLab(WidgetTester tester, Size size,
    {WizardRoadConfig? config, bool soundOn = true}) async {
  final rig = await makeWizardRig(tester, size, soundOn: soundOn);
  final cfg = config ?? rig.cfg;
  await tester.pumpWidget(wizardApp(
      WizardLabScreen(config: cfg, random: Random(1)), rig));
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 16));
  return rig;
}

Finder _picture() => find.byKey(const Key('lab_picture'));

/// The horizontal alignment of the picture (-1 = left edge, 1 = right edge).
double _viewX(WidgetTester tester) =>
    (tester.widget<Image>(_picture()).alignment as Alignment).x;

double _hintOpacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(find.byKey(const Key('lab_drag_hint')))
    .opacity;

double _wizardOpacity(WidgetTester tester) => tester
    .widget<Opacity>(find.ancestor(
        of: find.byKey(const Key('lab_wizard_sprite')),
        matching: find.byType(Opacity)))
    .opacity;

/// The text of the bubble on screen (null when there is none).
String? _bubbleText(WidgetTester tester) {
  final e = bubbleEntries(tester);
  return e.isEmpty ? null : e.first.text;
}

/// Taps the bubble away, one at a time, until [done].
Future<void> _skipBubbles(WidgetTester tester, bool Function() done) =>
    tapThroughUntil(tester, done, maxSteps: 120);

/// The same config with the picture of the laboratory replaced.
WizardRoadConfig _withBackdrop(WizardRoadConfig cfg, String path) {
  final map = jsonDecode(cfg.toJsonString()) as Map<String, dynamic>;
  (map['lab'] as Map<String, dynamic>)['backdrop'] = path;
  final result = WizardRoadConfig.fromJson(map);
  expect(result.issues, isEmpty);
  return result.config!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the picture with no placeholder, then mist and the Wizard',
      (tester) async {
    await _pumpLab(tester, _laptop);
    expect(_picture(), findsOneWidget);
    expect(find.byType(PlaceholderWidget), findsNothing);

    // The mist is up within 500 ms; the Wizard is still clear.
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(GlowMist), findsOneWidget);
    expect(_wizardOpacity(tester), lessThan(0.5));

    // The Wizard fades in, then the mist thins away.
    await pumpFor(tester, 1600, step: 50);
    expect(_wizardOpacity(tester), 1.0);
    expect(find.byType(PlaceholderWidget), findsNothing);
    await leaveWizard(tester);
  });

  testWidgets('two bubbles, one after the other, one voice at a time',
      (tester) async {
    final rig = await _pumpLab(tester, _laptop);
    await pumpUntil(tester, () => _bubbleText(tester) != null, 5000, step: 50);
    expect(_bubbleText(tester), rig.cfg.texts['lab_wizard']);
    expect(rig.voice.plays.where((p) => p.contains('voice_wizard')).length, 1);
    expect(rig.voice.plays.where((p) => p.contains('apprentice_oh')), isEmpty);

    // Tap it away: the apprentice speaks next, never two bubbles at once.
    var most = 0;
    await tapThroughUntil(tester, () {
      most = max(most, bubbleEntries(tester).length);
      return _bubbleText(tester) == rig.cfg.texts['lab_apprentice'];
    });
    await pumpFor(tester, 300, step: 50);
    expect(bubbleEntries(tester).length, 1);
    expect(most, lessThanOrEqualTo(1));
    expect(rig.voice.plays.where((p) => p.contains('apprentice_oh')).length, 1);
    expect(rig.voice.plays.where((p) => p.contains('voice_wizard')).length, 1);
    await leaveWizard(tester);
  });

  testWidgets('with the sound off the text still types and the story goes on',
      (tester) async {
    final rig = await _pumpLab(tester, _laptop, soundOn: false);
    await pumpUntil(tester, () => _bubbleText(tester) != null, 5000, step: 50);
    expect(_bubbleText(tester), rig.cfg.texts['lab_wizard']);
    await tapThroughUntil(tester,
        () => _bubbleText(tester) == rig.cfg.texts['lab_apprentice']);
    expect(rig.voice.plays, isEmpty);
    await leaveWizard(tester);
  });

  testWidgets('dragging pans the picture and stops at both edges',
      (tester) async {
    await _pumpLab(tester, _laptop);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_viewX(tester), closeTo(0, 1e-6)); // starts in the middle

    await tester.drag(_picture(), const Offset(5000, 0), warnIfMissed: false);
    await tester.pump();
    expect(_viewX(tester), -1.0); // dragged right: left edge of the picture
    await tester.drag(_picture(), const Offset(-5000, 0), warnIfMissed: false);
    await tester.pump();
    expect(_viewX(tester), 1.0);

    // A short drag leaves the view where the finger let go.
    await tester.drag(_picture(), const Offset(100, 0), warnIfMissed: false);
    await tester.pump();
    final x = _viewX(tester);
    expect(x, inExclusiveRange(-1.0, 1.0));
    await pumpFor(tester, 1000, step: 100);
    expect(_viewX(tester), x);
    await leaveWizard(tester);
  });

  testWidgets('the hint shows, and goes at the first drag', (tester) async {
    await _pumpLab(tester, _laptop);
    await tester.pump(const Duration(milliseconds: 600));
    expect(_hintOpacity(tester), 1.0);
    expect(find.text('‹ drag to look around ›'), findsOneWidget);
    await tester.drag(_picture(), const Offset(-50, 0), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 600));
    expect(_hintOpacity(tester), 0.0);
    await leaveWizard(tester);
  });

  testWidgets('the hint fades by itself after its time', (tester) async {
    final rig = await _pumpLab(tester, _laptop);
    await pumpFor(tester, rig.cfg.lab.hintMs + 1500, step: 100);
    expect(_hintOpacity(tester), 0.0);
    await leaveWizard(tester);
  });

  testWidgets('on a portrait screen the picture pans by itself until a drag',
      (tester) async {
    final rig = await _pumpLab(tester, _phone);
    // Not before the greeting is over.
    await pumpFor(tester, 800, step: 100);
    final start = _viewX(tester);
    await _skipBubbles(tester, () => _bubbleText(tester) == null &&
        _viewX(tester) != start);
    await pumpFor(tester, 2000, step: 100);
    final moving = _viewX(tester);
    await pumpFor(tester, 1000, step: 100);
    expect(_viewX(tester), isNot(moving), reason: 'it keeps panning');
    expect(rig.cfg.lab.pan.startAfterGreeting, isTrue);

    // The first drag takes over for good.
    await tester.drag(_picture(), const Offset(10, 0), warnIfMissed: false);
    await tester.pump();
    final held = _viewX(tester);
    await pumpFor(tester, 4000, step: 100);
    expect(_viewX(tester), held);
    await leaveWizard(tester);
  });

  testWidgets('on a wide screen the picture does not pan by itself',
      (tester) async {
    await _pumpLab(tester, _laptop);
    final start = _viewX(tester);
    await pumpFor(tester, 9000, step: 100);
    await _skipBubbles(tester, () => bubbleEntries(tester).isEmpty);
    await pumpFor(tester, 4000, step: 100);
    expect(_viewX(tester), start);
    await leaveWizard(tester);
  });

  testWidgets('the Top_Bar is the only control and nothing navigates by itself',
      (tester) async {
    final rig = await _pumpLab(tester, _laptop);
    expect(find.byType(TopBar), findsOneWidget);
    expect(find.byType(BookButton), findsOneWidget);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(TextButton), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    final before = List<String?>.of(rig.routes.names);
    await pumpFor(tester, 60000, step: 500);
    expect(rig.routes.names, before);
    expect(find.byType(WizardLabScreen), findsOneWidget);
    await leaveWizard(tester);
  });

  testWidgets('the life layer lets touches through', (tester) async {
    await _pumpLab(tester, _laptop);
    await pumpFor(tester, 500, step: 100);
    final life = find.byType(LabLife);
    expect(life, findsOneWidget);
    expect(
        find.descendant(of: life, matching: find.byType(IgnorePointer)),
        findsWidgets);
    // A drag that starts on the life layer still pans the picture.
    final before = _viewX(tester);
    await tester.dragFrom(tester.getCenter(life), const Offset(-200, 0));
    await tester.pump();
    expect(_viewX(tester), isNot(before));
    await leaveWizard(tester);
  });

  testWidgets('a missing picture shows one placeholder and the screen stays',
      (tester) async {
    final rig = await makeWizardRig(tester, _laptop);
    final cfg = _withBackdrop(rig.cfg, 'assets/images/wizard_road/missing.webp');
    await tester.pumpWidget(wizardApp(
        WizardLabScreen(config: cfg, random: Random(1)), rig));
    await pumpFor(tester, 2000, step: 100);
    expect(find.byKey(const Key('lab_picture_placeholder')), findsOneWidget);
    expect(find.byType(TopBar), findsOneWidget);
    expect(find.byType(WizardLabScreen), findsOneWidget);
    await pumpFor(tester, 10000, step: 500);
    expect(find.byType(WizardLabScreen), findsOneWidget);
    await leaveWizard(tester);
  });

  for (final entry in _layouts.entries) {
    testWidgets('the Wizard bubble keeps off the Wizard: ${entry.key}',
        (tester) async {
      final rig = await _pumpLab(tester, entry.value);
      await pumpUntil(tester, () => _bubbleText(tester) != null, 5000,
          step: 50);
      expect(_bubbleText(tester), rig.cfg.texts['lab_wizard']);
      await pumpFor(tester, 1500, step: 100); // let the bubble settle
      final bubble = tester.getRect(bubbleRects.first);
      final wizard = tester.getRect(find.byKey(const Key('lab_wizard_sprite')));
      expect(bubble.overlaps(wizard), isFalse,
          reason: 'bubble $bubble covers the Wizard $wizard');
      expect(bubble.overlaps(Offset.zero & entry.value), isTrue);
      await leaveWizard(tester);
    });
  }
}
