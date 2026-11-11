// Right gate -> laboratory: the light inside the chosen gate swells in the
// gate's own colour and the laboratory fades in through it. No black, grey or
// white sheet at any moment.
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/game/round_logic.dart';
import 'package:hex_and_herb/screens/wizard_lab_screen.dart';
import 'package:hex_and_herb/widgets/gate_light_swell.dart';
import 'package:hex_and_herb/widgets/gate_stage.dart';

import '../helpers/wizard_rig.dart';

const Size _laptop = Size(1280, 800);

/// What the whole screen looks like: share of the most common colour (colours
/// closer than 16/255 per channel count as one) and that colour's luminance.
class _Frame {
  _Frame(this.share, this.luminance, this.grey);
  final double share;
  final double luminance;

  /// The common colour has almost equal red, green and blue.
  final bool grey;
}

Future<_Frame> _look(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(kScreenBoundary));
  late Uint8List bytes;
  late int w;
  late int h;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 0.1);
    w = image.width;
    h = image.height;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    bytes = data!.buffer.asUint8List();
    image.dispose();
  });
  final counts = <int, int>{};
  final sums = <int, List<int>>{};
  for (var i = 0; i < w * h; i++) {
    final r = bytes[i * 4], g = bytes[i * 4 + 1], b = bytes[i * 4 + 2];
    final key = (r >> 4) << 8 | (g >> 4) << 4 | (b >> 4);
    counts[key] = (counts[key] ?? 0) + 1;
    final s = sums.putIfAbsent(key, () => [0, 0, 0]);
    s[0] += r;
    s[1] += g;
    s[2] += b;
  }
  var best = counts.keys.first;
  for (final k in counts.keys) {
    if (counts[k]! > counts[best]!) best = k;
  }
  final n = counts[best]!;
  final s = sums[best]!;
  final r = s[0] / n / 255, g = s[1] / n / 255, b = s[2] / n / 255;
  final lum = 0.2126 * r + 0.7152 * g + 0.0722 * b;
  final spread = [r, g, b].reduce((a, c) => a > c ? a : c) -
      [r, g, b].reduce((a, c) => a < c ? a : c);
  return _Frame(n / (w * h), lum, spread < 0.08);
}

/// Reading pixels needs the real event loop (runAsync). That also lets the
/// google_fonts loads that the fake clock left pending finish, and they fail
/// (fonts are not fetched in tests). Those failures do not matter here, so
/// they are dropped; every other error still fails the test.
Future<void> _ignoringFontLoads(Future<void> Function() body) async {
  final result = Completer<void>();
  runZonedGuarded(() {
    body().then(result.complete, onError: result.completeError);
  }, (error, stack) {
    if ('$error'.contains('allowRuntimeFetching')) return;
    if (!result.isCompleted) result.completeError(error, stack);
  });
  await result.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final gate in Gate.values) {
    testWidgets('the ${gate.name} gate: coloured light, no flat sheet',
        (tester) => _ignoringFontLoads(() async {
      final seed = seedFor(gate, GateOutcome.crossroads);
      final rig = await pumpWizard(tester, _laptop,
          seed: seed, startAtStarSpace: true);
      final stage = find.byType(GateStage);
      await pumpUntil(
          tester,
          () =>
              stage.evaluate().isNotEmpty &&
              tester.widget<GateStage>(stage).round.phase == GatePhase.running,
          5000,
          step: 50);
      final round = tester.widget<GateStage>(stage).round;
      expect(round.rightGate, gate);

      final g = await tester.startGesture(
          tester.getCenter(find.byKey(GateStage.hitKey(gate.index))));
      await pumpUntil(tester, () => round.phase == GatePhase.opened, 4000,
          step: 20);
      expect(round.phase, GatePhase.opened);
      await g.up();

      final colour = Color(rig.cfg.starSpace.gates[gate.index].color);
      final open = rig.cfg.open;
      expect(open.glowPeak, lessThanOrEqualTo(0.7));
      var sawLight = false;
      var labSeen = false;
      final total = open.glowMs + open.fadeMs + 600;
      for (var t = 0; t < total; t += 50) {
        await tester.pump(const Duration(milliseconds: 50));
        final f = await _look(tester);
        final flat = f.share > 0.9;
        expect(flat && f.luminance > 0.7, isFalse,
            reason: 'a flat bright sheet at $t ms (share ${f.share}, '
                'luminance ${f.luminance})');
        expect(flat && f.grey && f.luminance > 0.12, isFalse,
            reason: 'a flat grey sheet at $t ms');
        expect(f.share > 0.97 && f.luminance < 0.03, isFalse,
            reason: 'a black frame at $t ms');
        if (find.byKey(const Key('wizard_gate_light')).evaluate().isNotEmpty) {
          sawLight = true;
          final paint = tester.widget<CustomPaint>(find.descendant(
              of: find.byKey(const Key('wizard_gate_light')),
              matching: find.byType(CustomPaint)));
          final painter = paint.painter! as GateLightPainter;
          expect(painter.color, colour);
          expect(
              GateLightPainter.strengthAt(painter.progress.value, painter.peak),
              lessThanOrEqualTo(0.7 + 1e-9));
        }
        if (find.byType(WizardLabScreen).evaluate().isNotEmpty) labSeen = true;
      }
      expect(sawLight, isTrue);
      expect(labSeen, isTrue);
      expect(rig.routes.names, contains(kLabRoute));
      await leaveWizard(tester);
    }), timeout: const Timeout(Duration(minutes: 2)));
  }
}
