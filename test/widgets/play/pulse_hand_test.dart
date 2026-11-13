// PulseGlow and HandPointer: timing of the glow, no glow on unusable things,
// the hand follows its target and hides on request.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hex_and_herb/data/slot_config.dart';
import 'package:hex_and_herb/widgets/play/hand_pointer.dart';
import 'package:hex_and_herb/widgets/play/pulse_glow.dart';

class _Host extends StatefulWidget {
  const _Host({required this.builder});
  final Widget Function(Animation<double> clock) builder;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with SingleTickerProviderStateMixin {
  late final AnimationController clock = makePulseClock(this);
  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(clock);
}

Finder get _painter => find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is PulseGlowPainter);

double _fade(WidgetTester t) =>
    (t.widget<CustomPaint>(_painter).painter as PulseGlowPainter).fade;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  Widget glow(bool active) => MaterialApp(
        home: _Host(
          builder: (clock) => Center(
            child: PulseGlow(
                clock: clock, active: active, size: const Size(80, 80)),
          ),
        ),
      );

  testWidgets('the glow is at full strength within 300 ms of starting',
      (tester) async {
    await tester.pumpWidget(glow(true));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_painter, findsOneWidget);
    expect(_fade(tester), 1.0);
    // Stop the repeating clock before the test ends.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the glow is gone within 300 ms of stopping', (tester) async {
    await tester.pumpWidget(glow(true));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(glow(false));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_painter, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a thing that is not usable has no glow at all', (tester) async {
    await tester.pumpWidget(glow(false));
    await tester.pump(const Duration(milliseconds: 600));
    expect(_painter, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the glow never takes taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: _Host(
        builder: (clock) => Stack(children: [
          Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const SizedBox(width: 80, height: 80),
            ),
          ),
          Center(
            child: PulseGlow(
                clock: clock, active: true, size: const Size(80, 80)),
          ),
        ]),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tapAt(tester.getCenter(find.byType(GestureDetector)));
    expect(taps, 1);
    await tester.pumpWidget(const SizedBox());
  });

  group('HandPointer', () {
    const slots = SlotConfig({});
    Widget hand(Rect? target, bool visible) => MaterialApp(
          home: Stack(children: [
            Positioned.fill(
              child: HandPointer(
                  target: target, visible: visible, slots: slots),
            ),
          ]),
        );

    double opacity(WidgetTester t) =>
        t.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;

    testWidgets('goes to the target with its finger tip', (tester) async {
      await tester.pumpWidget(
          hand(const Rect.fromLTWH(100, 200, 40, 40), true));
      await tester.pump(const Duration(milliseconds: 600));
      final r = tester.getTopLeft(find.byType(AnimatedPositioned));
      expect(r.dx + HandPointer.handSize.width * HandPointer.tip.dx,
          closeTo(120, 1));
      expect(r.dy, closeTo(220, 1));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('moves when the target moves', (tester) async {
      await tester.pumpWidget(
          hand(const Rect.fromLTWH(100, 200, 40, 40), true));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpWidget(
          hand(const Rect.fromLTWH(300, 300, 40, 40), true));
      await tester.pump(const Duration(milliseconds: 600));
      final r = tester.getTopLeft(find.byType(AnimatedPositioned));
      expect(r.dx + HandPointer.handSize.width * HandPointer.tip.dx,
          closeTo(320, 1));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('hides within 300 ms when asked', (tester) async {
      await tester.pumpWidget(
          hand(const Rect.fromLTWH(100, 200, 40, 40), true));
      await tester.pump(const Duration(milliseconds: 600));
      expect(opacity(tester), 1);
      await tester.pumpWidget(
          hand(const Rect.fromLTWH(100, 200, 40, 40), false));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity))
          .opacity, 0);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('shows nothing without a target and never takes taps',
        (tester) async {
      await tester.pumpWidget(hand(null, true));
      expect(find.byType(AnimatedPositioned), findsNothing);
      var taps = 0;
      await tester.pumpWidget(MaterialApp(
        home: Stack(children: [
          Center(
            child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const SizedBox(width: 80, height: 80)),
          ),
          const Positioned.fill(
            child: HandPointer(
                target: Rect.fromLTWH(360, 260, 80, 80),
                visible: true,
                slots: slots),
          ),
        ]),
      ));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tapAt(const Offset(400, 300));
      expect(taps, 1);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
