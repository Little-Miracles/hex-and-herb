// Task 7.4: the Wizard's laboratory. The picture, the mist and the Wizard
// fading in, the two bubbles one after the other, the drag and the automatic
// pan, the hint, the Top_Bar as the only control, no automatic navigation, the
// life layer letting touches through, a missing picture and the bubble never
// covering the Wizard on the four layouts.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/wizard_road_config.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/widgets/book_button.dart';
import 'package:hex_and_herb/widgets/glow_mist.dart';
import 'package:hex_and_herb/widgets/hut_inside_effects.dart' show coverPoint;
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

/// Screen centre of bat [i] when it hangs from its anchor.
Offset _hangCentre(WidgetTester tester, WizardRig rig, Size size, int i) {
  final lab = rig.cfg.lab;
  final aspect = lab.imageAspect;
  final align = Alignment(_viewX(tester), 0);
  final top = coverPoint(size, aspect, align, lab.life.batAnchors[i]);
  final pictureH = max(size.height, size.width / aspect);
  return top + Offset(0, lab.life.batHeight * pictureH / 2);
}

Finder _bat(int i) => find.byKey(ValueKey('lab_bat_$i'));
String _batFile(WidgetTester tester, int i) =>
    (tester.widget<Image>(_bat(i)).image as AssetImage).assetName;

/// The transform right around bat [i]'s picture (sway, mirror or flap).
Matrix4 _batTransform(WidgetTester tester, int i) => tester
    .widget<Transform>(
        find.ancestor(of: _bat(i), matching: find.byType(Transform)).first)
    .transform;

Finder _jack(int k) => find.byKey(ValueKey('lab_jack_$k'));

String _jackFile(WidgetTester tester, int k) =>
    (tester.widget<Image>(_jack(k)).image as AssetImage).assetName;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('two bats hang head down by their top edge and sway',
      (tester) async {
    final rig = await _pumpLab(tester, _laptop);
    await tester.pump(const Duration(milliseconds: 500));
    final h = rig.cfg.lab.life.batHeight * max(800.0, 1280 / rig.cfg.lab.imageAspect);
    expect(rig.cfg.lab.life.batAnchors, hasLength(2));
    expect(_bat(0), findsOneWidget);
    expect(_bat(1), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      final want = _hangCentre(tester, rig, _laptop, i);
      final got = tester.getCenter(_bat(i));
      expect((got - want).distance, lessThan(h * 0.15),
          reason: 'bat $i hangs at its anchor');
      // The picture is already head down: it is not turned over.
      expect(_batFile(tester, i), rig.cfg.lab.life.batHangImage);
      expect(_batTransform(tester, i).storage[0], greaterThan(0.9));
      expect(tester.getSize(_bat(i)).height, closeTo(h, 0.5));
    }
    // The left anchor is left of the chandelier, the right one is right of it.
    expect(rig.cfg.lab.life.batAnchors[0].x, lessThan(0.5));
    expect(rig.cfg.lab.life.batAnchors[1].x, greaterThan(0.5));
    // Slow sway: the position changes a little.
    final a = tester.getCenter(_bat(0));
    await tester.pump(const Duration(milliseconds: 900));
    final b = tester.getCenter(_bat(0));
    expect((a - b).distance, greaterThan(0));
    expect((a - b).distance, lessThan(h * 0.15));
    await leaveWizard(tester);
  });

  testWidgets('one bat at a time drops, flies with open wings and returns',
      (tester) async {
    final rig = await _pumpLab(tester, _laptop);
    final life = rig.cfg.lab.life;
    // The greeting bubbles are done first: no bat drops while one is open.
    await _skipBubbles(tester, () => bubbleEntries(tester).isEmpty);
    var flights = 0;
    var wasFlying = false;
    var maxAtOnce = 0;
    var sawSide = false;
    var sawFront = false;
    var flapLow = 1.0;
    final prev = <int, Offset>{};
    final wizard = tester.getRect(find.byKey(const Key('lab_wizard_sprite')));
    for (var t = 0; t < 75000; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
      var flying = 0;
      for (var i = 0; i < 2; i++) {
        final file = _batFile(tester, i);
        final m = _batTransform(tester, i);
        final centre = tester.getCenter(_bat(i));
        if (file == life.batHangImage) {
          // Hanging: head down, folded, never turned over.
          expect(m.storage[0], greaterThan(0.9));
          prev.remove(i);
          continue;
        }
        flying++;
        // Flying: wings open, right way up, never over the Wizard's face.
        expect([life.batFlySideImage, life.batFlyImage], contains(file));
        expect(m.storage[5], inInclusiveRange(life.batFlapMin - 1e-6, 1.0 + 1e-6),
            reason: 'wing height');
        flapLow = min(flapLow, m.storage[5]);
        expect(m.storage[1].abs(), lessThan(1e-9), reason: 'not turned');
        expect(tester.getRect(_bat(i)).overlaps(wizard.deflate(2)), isFalse,
            reason: 'a bat flew over the Wizard');
        if (file == life.batFlyImage) {
          sawFront = true;
          expect(m.storage[0], greaterThan(0), reason: 'front view not mirrored');
        } else {
          sawSide = true;
          // The picture faces left: mirrored when the bat flies right.
          final before = prev[i];
          if (before != null && (centre.dx - before.dx).abs() > 6) {
            expect(m.storage[0] < 0, centre.dx > before.dx,
                reason: 'mirrored by the flight direction');
          }
        }
        prev[i] = centre;
      }
      maxAtOnce = max(maxAtOnce, flying);
      if (flying > 0 && !wasFlying) flights++;
      wasFlying = flying > 0;
    }
    expect(maxAtOnce, lessThanOrEqualTo(1), reason: 'one bat at a time');
    expect(flights, greaterThanOrEqualTo(2), reason: '8 to 15 s apart');
    expect(sawSide, isTrue);
    expect(sawFront, isTrue, reason: 'it turns towards the viewer');
    expect(flapLow, lessThan(0.95), reason: 'the wings flap');
    // And they are back on their hooks.
    await pumpFor(tester, 6000, step: 100);
    for (var i = 0; i < 2; i++) {
      expect(_batFile(tester, i), life.batHangImage);
    }
    await leaveWizard(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('pumpkins play the jack frames, hop one at a time and keep out '
      'of the Wizard area', (tester) async {
    final rig = await _pumpLab(tester, _laptop);
    final lab = rig.cfg.lab;
    final spots = lab.life.spots;
    expect(spots.length, inInclusiveRange(2, 3));
    expect(find.byType(PlaceholderWidget), findsNothing);
    final aspect = lab.imageAspect;
    final pictureH = max(800.0, 1280 / aspect);
    final h = lab.life.hopperHeight * pictureH;
    expect(h / pictureH, closeTo(0.07, 0.001), reason: 'about 7% of the height');

    final frames = RegExp(r'^assets/images/wizard_road/jack_(\d\d)\.webp$');
    final seenFrames = <int, Set<String>>{};
    final startFrames = <String>{};
    var hopsSeen = 0;
    var wasHopping = false;
    var maxHopping = 0;
    final wizard = tester.getRect(find.byKey(const Key('lab_wizard_sprite')));
    for (var t = 0; t < 30000; t += 100) {
      await tester.pump(const Duration(milliseconds: 100));
      final align = Alignment(_viewX(tester), 0);
      var hopping = 0;
      for (var k = 0; k < spots.length; k++) {
        expect(_jack(k), findsOneWidget);
        final file = _jackFile(tester, k);
        expect(frames.hasMatch(file), isTrue, reason: file);
        seenFrames.putIfAbsent(k, () => {}).add(file);
        if (t == 0) startFrames.add(file);
        final rect = tester.getRect(_jack(k));
        // Never inside the Wizard's area, hop included.
        expect(rect.overlaps(wizard.inflate(2)), isFalse,
            reason: 'pumpkin $k is inside the Wizard area at $t ms');
        final foot = coverPoint(_laptop, aspect, align, spots[k]);
        if (foot.dy - rect.bottom > 3) hopping++;
      }
      maxHopping = max(maxHopping, hopping);
      if (hopping > 0 && !wasHopping) hopsSeen++;
      wasHopping = hopping > 0;
    }
    expect(maxHopping, lessThanOrEqualTo(1), reason: 'never two at once');
    expect(hopsSeen, greaterThanOrEqualTo(3));
    // The candle keeps flickering: every pumpkin shows many frames, also
    // across hops.
    for (final k in seenFrames.keys) {
      expect(seenFrames[k]!.length, greaterThan(20));
    }
    await leaveWizard(tester);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('the real pumpkin spots are on the floor at the sides, outside the '
      'Wizard area', () {
    final lab = WizardRoadConfig.fromJson(
            jsonDecode(File(WizardRoadConfig.assetPath).readAsStringSync()))
        .config!
        .lab;
    final area = lab.wizardArea;
    for (final s in lab.life.spots) {
      expect(lab.jackKeepsOut(s), isTrue);
      expect(lab.jackBox(s).overlaps(area), isFalse);
      expect(s.y, greaterThan(0.75), reason: 'on the floor');
      expect(s.x < area.left || s.x > area.right, isTrue);
    }
    expect(lab.life.spots.any((s) => s.x < 0.4), isTrue, reason: 'left side');
    expect(lab.life.spots.any((s) => s.x > 0.6), isTrue, reason: 'right side');
    expect(lab.life.jackCount, 70);
    expect(lab.life.jackFps, 12);
  });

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

  // 23 Nov: the room swinging to and fro while the Wizard talked looked
  // aimless; on a portrait screen too the camera moves only on purpose
  // (glides to the speaker or the book, the arrows, a drag).
  testWidgets('on a portrait screen the picture does not swing by itself',
      (tester) async {
    await _pumpLab(tester, _phone);
    await _skipBubbles(tester, () => _bubbleText(tester) == null);
    await pumpFor(tester, 2000, step: 100); // a glide on purpose ends
    final still = _viewX(tester);
    await pumpFor(tester, 3000, step: 100);
    expect(_viewX(tester), still, reason: 'no look-around pan');

    // A drag leaves the view where the finger let go.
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
