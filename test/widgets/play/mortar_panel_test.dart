// MortarPanel: a circle in either direction is one grind step, a partial
// circle none, a tap one, ten steps stop the input, and no more than 30 leaf
// bits are ever on screen.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/slot_config.dart';
import 'package:hex_and_herb/game/hut_steps.dart';
import 'package:hex_and_herb/widgets/play/mortar_panel.dart';
import 'package:hex_and_herb/widgets/play/pulse_glow.dart';

const Size _laptop = Size(1280, 800);
const Size _phone = Size(390, 844);

class _Host extends StatefulWidget {
  const _Host();
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final AnimationController clock = makePulseClock(this);
  int progress = 0;
  int calls = 0;

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MortarPanel(
      progress: progress,
      pulseClock: clock,
      cfg: HuntConfig.forTesting(),
      slots: const SlotConfig({}),
      onGrindStep: () => setState(() {
        calls++;
        progress = math.min(10, progress + 1);
      }),
    );
  }
}

Future<_HostState> _pump(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(const MaterialApp(home: Scaffold(body: _Host())));
  await tester.pump(const Duration(milliseconds: 500));
  return tester.state<_HostState>(find.byType(_Host));
}

Rect _mortar(Size size) => MortarPanel.mortarRect(size);
Offset _spin(Size size) {
  final r = _mortar(size);
  return Offset(r.center.dx, r.top + r.height * MortarPanel.cavityY);
}

/// Draws [degrees] around the bowl opening, in steps of 10 degrees.
Future<void> _circle(WidgetTester tester, Size size, double degrees,
    {bool clockwise = true}) async {
  final c = _spin(size);
  final r = _mortar(size).width * 0.2;
  Offset at(double deg) {
    final a = deg * math.pi / 180 * (clockwise ? 1 : -1);
    return c + Offset(math.cos(a), math.sin(a)) * r;
  }

  final g = await tester.startGesture(at(0));
  for (var d = 10.0; d <= degrees; d += 10) {
    await g.moveTo(at(d));
  }
  await g.up();
  await tester.pump(const Duration(milliseconds: 50));
}

MortarFxPainter _fx(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byKey(const Key('mortar_fx'))).painter!
        as MortarFxPainter;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  for (final size in [_laptop, _phone]) {
    testWidgets(
        'the mortar is at least 30 percent of the shorter side at '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await _pump(tester, size);
      final box = tester.getSize(find.byKey(const Key('mortar_box')));
      expect(box.width, greaterThanOrEqualTo(size.shortestSide * 0.3));
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a full circle gives one step, in either direction',
      (tester) async {
    final host = await _pump(tester, _laptop);
    await _circle(tester, _laptop, 360);
    expect(host.progress, 1);
    await _circle(tester, _laptop, 360, clockwise: false);
    expect(host.progress, 2);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a partial circle gives nothing and is dropped', (tester) async {
    final host = await _pump(tester, _phone);
    await _circle(tester, _phone, 200);
    expect(host.progress, 0);
    // The dropped partial does not add up to the next one.
    await _circle(tester, _phone, 200);
    expect(host.progress, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a tap is one step (the tap fallback), a long press is not',
      (tester) async {
    final host = await _pump(tester, _laptop);
    await tester.tapAt(_mortar(_laptop).center);
    await tester.pump(const Duration(milliseconds: 50));
    expect(host.progress, 1);

    final g = await tester.startGesture(_mortar(_laptop).center);
    await g.up(timeStamp: const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 50));
    expect(host.progress, 1);

    // A tap outside the mortar does nothing.
    await tester.tapAt(const Offset(20, 400));
    await tester.pump(const Duration(milliseconds: 50));
    expect(host.progress, 1);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the ring follows the progress and ten steps stop the input',
      (tester) async {
    final host = await _pump(tester, _laptop);
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(_mortar(_laptop).center);
      await tester.pump(const Duration(milliseconds: 20));
    }
    final ring = tester
        .widget<CustomPaint>(find.byKey(const Key('mortar_ring')))
        .painter! as MortarRingPainter;
    expect(ring.fraction, closeTo(0.3, 1e-9));
    for (var i = 0; i < 12; i++) {
      await tester.tapAt(_mortar(_laptop).center);
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(host.progress, 10);
    expect(host.calls, 10, reason: 'nothing is reported after the tenth');
    await _circle(tester, _laptop, 360);
    expect(host.calls, 10);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('never more than 30 leaf bits and smoke, each gone within 2 s',
      (tester) async {
    await _pump(tester, _laptop);
    var most = 0;
    for (var i = 0; i < 10; i++) {
      await tester.tapAt(_mortar(_laptop).center);
      await tester.pump(const Duration(milliseconds: 100));
      most = math.max(most, _fx(tester).liveCount);
    }
    expect(most, greaterThan(0));
    expect(most, lessThanOrEqualTo(30));
    await tester.pump(const Duration(milliseconds: 2100));
    expect(_fx(tester).liveCount, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the pestle follows the pointer and stays inside the mortar',
      (tester) async {
    await _pump(tester, _laptop);
    final c = _spin(_laptop);
    final w = _mortar(_laptop).width;
    final g = await tester.startGesture(c + Offset(w * 0.1, 0));
    await g.moveTo(c + Offset(w * 0.2, w * 0.05));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    var tip = tester.getRect(find.byKey(const Key('mortar_pestle'))).bottomCenter;
    expect((tip - (c + Offset(w * 0.2, w * 0.05))).distance, lessThan(1));

    // Far outside: the tip stays within the mortar.
    await g.moveTo(c + Offset(w * 0.9, 0));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    tip = tester.getRect(find.byKey(const Key('mortar_pestle'))).bottomCenter;
    expect((tip - c).distance, lessThanOrEqualTo(w * 0.5));
    await g.up();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });
}
