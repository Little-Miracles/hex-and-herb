// The flame must sit on the wick of its picture for any size, because both
// live in one box with the picture's exact aspect ratio.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hex_and_herb/data/image_anchors.dart';
import 'package:hex_and_herb/widgets/candle_timer.dart';
import 'package:hex_and_herb/widgets/wick_flame.dart';

class _Clock extends StatefulWidget {
  const _Clock({required this.builder});
  final Widget Function(Animation<double>) builder;
  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> with SingleTickerProviderStateMixin {
  late final AnimationController c =
      AnimationController(vsync: this, duration: const Duration(seconds: 1));
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(c);
}

Offset _flameBase(WidgetTester tester) {
  final r = tester.getRect(find.byKey(const ValueKey('wick-flame')));
  return r.bottomCenter;
}

void main() {
  const screens = [Size(1280, 800), Size(390, 844), Size(844, 390), Size(768, 1024)];

  for (final screen in screens) {
    testWidgets('hands candle: flame on the wick at $screen', (tester) async {
      await tester.binding.setSurfaceSize(screen);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final anchor = ImageAnchors.instance.wick('hands_candle');
      final side = screen.shortestSide * 0.8;
      await tester.pumpWidget(MaterialApp(
        home: _Clock(
          builder: (clock) => Center(
            // Moved as a whole, like the rise / lower of the hands.
            child: Transform.translate(
              offset: const Offset(0, 37),
              child: SizedBox(
                width: side,
                child: ImageWithFlame(
                  key: const ValueKey('pic'),
                  asset: 'assets/images/crossroads/hands_candle.webp',
                  anchor: anchor,
                  flicker: clock,
                ),
              ),
            ),
          ),
        ),
      ));
      final box = tester.getRect(find.byKey(const ValueKey('pic')));
      final wick = Offset(box.left + box.width * 0.495, box.top + box.height * 0.1775);
      expect((_flameBase(tester) - wick).distance, lessThan(3));
    });

    testWidgets('timer candle: flame follows the melting wax at $screen',
        (tester) async {
      await tester.binding.setSurfaceSize(screen);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final anchor = ImageAnchors.instance.wick('candle');
      for (final f in [1.0, 0.7, 0.4, 0.1]) {
        await tester.pumpWidget(MaterialApp(
          home: _Clock(
            builder: (clock) => Center(
              child: CandleTimer(
                key: const ValueKey('timer'),
                fraction: f,
                flicker: clock,
                size: screen.shortestSide * 0.3,
              ),
            ),
          ),
        ));
        final box = tester.getRect(find.byKey(const ValueKey('timer')));
        final wick = Offset(
          box.left + box.width * 0.485,
          box.top +
              box.height * CandleTimer.wickFractionY(anchor.fy, f),
        );
        expect((_flameBase(tester) - wick).distance, lessThan(3), reason: 'f=$f');
      }
    });
  }
}
