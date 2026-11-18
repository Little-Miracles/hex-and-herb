// MortarPanel play (author's playthrough 18.11): the circle counter shows
// and jumps, Baba Yaga's words show at half way, and a circle drawn too fast
// throws a leaf out and does not count (one more circle is owed).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/slot_config.dart';
import 'package:hex_and_herb/game/hut_steps.dart';
import 'package:hex_and_herb/widgets/play/mortar_panel.dart';
import 'package:hex_and_herb/widgets/play/pulse_glow.dart';

const Size _phone = Size(390, 844);

class _Host extends StatefulWidget {
  const _Host();
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final AnimationController clock = makePulseClock(this);
  int progress = 0;
  int tooFast = 0;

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
      counterText: 'Circle {n}/{max}',
      halfText: 'Faster, faster!',
      tooFastText: 'Easy, easy!',
      tooFastMs: 260,
      onTooFast: () => tooFast++,
      onGrindStep: () => setState(() => progress = math.min(10, progress + 1)),
    );
  }
}

Future<_HostState> _pump(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(_phone);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(const MaterialApp(home: Scaffold(body: _Host())));
  await tester.pump(const Duration(milliseconds: 500));
  return tester.state<_HostState>(find.byType(_Host));
}

/// One full circle whose last move is stamped [ms] after the press.
Future<void> _timedCircle(WidgetTester tester, int ms) async {
  final box = MortarPanel.mortarRect(_phone);
  final c = Offset(box.center.dx, box.top + box.height * MortarPanel.cavityY);
  final r = box.width * 0.2;
  Offset at(double deg) =>
      c + Offset(math.cos(deg * math.pi / 180), math.sin(deg * math.pi / 180)) * r;
  final g = await tester.startGesture(at(0));
  for (var d = 10.0; d <= 360; d += 10) {
    await g.moveTo(at(d), timeStamp: Duration(milliseconds: (ms * d / 360).round()));
  }
  await g.up();
  await tester.pump(const Duration(milliseconds: 50));
}

String _counter(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('mortar_counter'))).data!;

void main() {
  testWidgets('the counter shows the circles and the words come at half way',
      (tester) async {
    final host = await _pump(tester);
    expect(_counter(tester), 'Circle 0/10');
    expect(find.byKey(const Key('mortar_words')), findsNothing);
    for (var i = 0; i < 5; i++) {
      await _timedCircle(tester, 800);
    }
    expect(host.progress, 5);
    expect(_counter(tester), 'Circle 5/10');
    expect(find.text('Faster, faster!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a too fast circle does not count, the next slow one does',
      (tester) async {
    final host = await _pump(tester);
    await _timedCircle(tester, 120);
    expect(host.progress, 0);
    expect(host.tooFast, 1);
    expect(find.text('Easy, easy!'), findsOneWidget);
    await _timedCircle(tester, 800);
    expect(host.progress, 1);
    // Ten real circles still reach the end: the refused one was given back.
    for (var i = 0; i < 9; i++) {
      await _timedCircle(tester, 800);
    }
    expect(host.progress, 10);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpWidget(const SizedBox());
  });
}
