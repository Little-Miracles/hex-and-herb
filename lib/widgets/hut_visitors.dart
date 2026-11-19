import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/hut_hit.dart';
import '../game/pause_controller.dart';

/// Who crosses Baba Yaga's hut now and then (19 Nov: "make the hut a little
/// alive"): a bat under the ceiling, a hopping pumpkin on the floor, a ghost
/// floating through, the thief cat running past. One at a time, every 6 to
/// 14 seconds. It takes no taps; the pause stops it like everything else.
enum HutVisitor { bat, pumpkin, ghost, cat }

class HutVisitors extends StatefulWidget {
  const HutVisitors({super.key, required this.map, this.random});

  final PictureMap map;
  final math.Random? random;

  static const String batPicture = 'assets/images/wizard_road/bat_fly_side.webp';
  static const String pumpkinPicture =
      'assets/images/wizard_road/pumpkin_hop.webp';
  static const String ghostPicture = 'assets/images/yaga_road/creature_ghost.webp';
  static List<String> get catFrames => [
        for (var i = 1; i <= 10; i++)
          'assets/images/yaga_road/cat_run_${i.toString().padLeft(2, '0')}.webp'
      ];

  /// How long each one takes to cross the screen.
  static Duration crossing(HutVisitor v) => switch (v) {
        HutVisitor.bat => const Duration(milliseconds: 4200),
        HutVisitor.pumpkin => const Duration(milliseconds: 5200),
        HutVisitor.ghost => const Duration(milliseconds: 6500),
        HutVisitor.cat => const Duration(milliseconds: 2600),
      };

  @override
  State<HutVisitors> createState() => _HutVisitorsState();
}

class _HutVisitorsState extends State<HutVisitors>
    with SingleTickerProviderStateMixin {
  late final math.Random _random = widget.random ?? math.Random();
  late final AnimationController _run;
  PausableTimer? _timer;
  HutVisitor? _who;
  HutVisitor? _last;
  bool _toRight = true;

  @override
  void initState() {
    super.initState();
    _run = AnimationController(vsync: this);
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _run.dispose();
    super.dispose();
  }

  void _schedule() {
    if (!mounted) return;
    final pause = Duration(milliseconds: 6000 + _random.nextInt(8001));
    _timer = PausableTimer(pause, _go);
  }

  void _go() {
    if (!mounted) return;
    final all = HutVisitor.values.where((v) => v != _last).toList();
    final who = all[_random.nextInt(all.length)];
    setState(() {
      _who = who;
      _last = who;
      _toRight = _random.nextBool();
    });
    _run.duration = HutVisitors.crossing(who);
    _run.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() => _who = null);
      _schedule();
    });
  }

  @override
  Widget build(BuildContext context) {
    final who = _who;
    if (who == null) return const SizedBox.shrink();
    final m = widget.map;
    final w = m.screen.width;
    final h = m.screen.height;
    // Picture rows of the hut: the ceiling, the middle of the room, the floor.
    final ceilY = m.toScreen(const Offset(0, 120)).dy;
    final midY = m.toScreen(const Offset(0, 380)).dy;
    final floorY = m.toScreen(const Offset(0, 690)).dy;
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _run,
          builder: (_, __) {
            final t = _run.value;
            final p = _toRight ? t : 1 - t;
            switch (who) {
              case HutVisitor.bat:
                final s = h * 0.08;
                final x = -s + (w + 2 * s) * p;
                final y = ceilY + math.sin(t * math.pi * 3) * h * 0.03;
                final flap = 0.65 + 0.35 * math.sin(t * math.pi * 22).abs();
                return _at(
                    x,
                    y,
                    s * 1.15,
                    s,
                    Transform(
                      alignment: Alignment.center,
                      // The picture faces left; it is mirrored when it flies
                      // to the right. The wings beat by squashing it.
                      transform: Matrix4.identity()
                        ..scale(_toRight ? -1.0 : 1.0, flap, 1.0),
                      child: Image.asset(HutVisitors.batPicture,
                          key: const Key('hut_visitor_bat')),
                    ));
              case HutVisitor.pumpkin:
                final s = h * 0.09;
                final x = -s + (w + 2 * s) * p;
                final hop = math.sin(t * math.pi * 7).abs();
                final y = floorY - s / 2 - hop * h * 0.07;
                return _at(
                    x,
                    y,
                    s,
                    s,
                    Transform.rotate(
                      angle: (_toRight ? 1 : -1) * t * math.pi * 3,
                      child: Image.asset(HutVisitors.pumpkinPicture,
                          key: const Key('hut_visitor_pumpkin')),
                    ));
              case HutVisitor.ghost:
                final s = h * 0.17;
                final x = -s + (w + 2 * s) * p;
                final y = midY + math.sin(t * math.pi * 2.5) * h * 0.04;
                return _at(
                    x,
                    y,
                    s * 0.9,
                    s,
                    Opacity(
                      opacity: 0.8 * math.sin(t * math.pi).clamp(0.0, 1.0),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..scale(_toRight ? 1.0 : -1.0, 1.0, 1.0),
                        child: Image.asset(HutVisitors.ghostPicture,
                            key: const Key('hut_visitor_ghost')),
                      ),
                    ));
              case HutVisitor.cat:
                final s = h * 0.13;
                final x = -s + (w + 2 * s) * p;
                final frames = HutVisitors.catFrames;
                final i = ((_run.value * _run.duration!.inMilliseconds) ~/ 70) %
                    frames.length;
                return _at(
                    x,
                    floorY - s / 2,
                    s,
                    s,
                    Transform(
                      alignment: Alignment.center,
                      // The cat runs to the right in its frames.
                      transform: Matrix4.identity()
                        ..scale(_toRight ? 1.0 : -1.0, 1.0, 1.0),
                      child: Image.asset(frames[i],
                          key: const Key('hut_visitor_cat'),
                          gaplessPlayback: true),
                    ));
            }
          },
        ),
      ),
    );
  }

  /// [child] centred at ([x], [y]) in a [w] x [h] box.
  Widget _at(double x, double y, double w, double h, Widget child) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: x - w / 2,
            top: y - h / 2,
            width: w,
            height: h,
            child: child,
          ),
        ],
      );
}
