import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/pause_controller.dart';
import '../data/yaga_kitchen_config.dart';
import '../game/hut_hit.dart';
import '../game/hut_life_plan.dart';
import 'code_spider.dart';

/// Light life in the hut, all of it ignoring taps: the spider in the top right
/// web goes down on a thread and climbs back; now and then a skeleton peeks
/// from behind the stove edge or the door; sometimes another one hobbles
/// across the floor and leaves.
class HutLife extends StatefulWidget {
  const HutLife({
    super.key,
    required this.map,
    required this.cfg,
    this.random,
  });

  final PictureMap map;
  final YagaKitchenConfig cfg;
  final math.Random? random;

  @override
  State<HutLife> createState() => _HutLifeState();
}

class _HutLifeState extends State<HutLife> with TickerProviderStateMixin {
  late final math.Random _random = widget.random ?? math.Random();
  late final AnimationController _spider = AnimationController(
      vsync: this,
      duration:
          Duration(seconds: widget.cfg.timings.ms('spiderPeriodSec')))
    ..repeat();
  late final AnimationController _peek = AnimationController(
      vsync: this,
      duration: Duration(
          milliseconds: widget.cfg.timings.ms('peekSlideMs') * 2 +
              widget.cfg.timings.ms('peekStayMs')));
  late final AnimationController _walk = AnimationController(
      vsync: this,
      duration:
          Duration(milliseconds: (widget.cfg.walk.seconds * 1000).round()));
  Timer? _timer;
  int _peekIndex = 0;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _spider.dispose();
    _peek.dispose();
    _walk.dispose();
    super.dispose();
  }

  void _schedule() {
    if (!mounted) return;
    final t = widget.cfg.timings;
    // The walk is rarer than the peek, so its pause is longer.
    final step = nextLifeStep(_random, widget.cfg.peeks.length);
    final pause = step.kind == LifeKind.walk
        ? lifePause(_random, t.ms('walkMinSec'), t.ms('walkMaxSec'))
        : lifePause(_random, t.ms('peekMinSec'), t.ms('peekMaxSec'));
    _timer = PausableTimer(pause, () {
      if (!mounted) return;
      if (step.kind == LifeKind.walk) {
        _walk.forward(from: 0).whenComplete(_schedule);
      } else {
        setState(() => _peekIndex = step.peekIndex);
        _peek.forward(from: 0).whenComplete(_schedule);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final map = widget.map;
    final cfg = widget.cfg;
    return IgnorePointer(
      child: Stack(fit: StackFit.expand, children: [
        _spiderLayer(map, cfg),
        _peekLayer(map, cfg),
        _walkLayer(map, cfg),
      ]),
    );
  }

  Widget _spiderLayer(PictureMap map, YagaKitchenConfig cfg) {
    final sp = cfg.spider;
    return AnimatedBuilder(
      animation: _spider,
      builder: (context, _) {
        // One period: rest, down, hang, up, rest.
        final t = _spider.value;
        double y;
        var down = false;
        if (t < .25) {
          y = 0;
        } else if (t < .42) {
          y = Curves.easeInOut.transform((t - .25) / .17);
          down = true;
        } else if (t < .56) {
          y = 1;
          down = true;
        } else if (t < .73) {
          y = 1 - Curves.easeInOut.transform((t - .56) / .17);
        } else {
          y = 0;
        }
        final pic = Offset(sp.x, sp.restY + (sp.dropY - sp.restY) * y);
        final c = map.toScreen(pic);
        final top = map.toScreen(Offset(sp.x, sp.rect.top));
        final size = sp.size * map.scale;
        return Stack(fit: StackFit.expand, children: [
          Positioned.fill(
            child: CustomPaint(painter: _ThreadPainter(top, c)),
          ),
          Positioned(
            left: c.dx - size / 2,
            top: c.dy - size / 2,
            width: size,
            height: size,
            child: Transform.rotate(
              angle: down ? math.pi : 0,
              child: CodeSpider(size: size),
            ),
          ),
        ]);
      },
    );
  }

  Widget _peekLayer(PictureMap map, YagaKitchenConfig cfg) {
    final p = cfg.peeks[_peekIndex % cfg.peeks.length];
    final slide = cfg.timings.ms('peekSlideMs');
    final stay = cfg.timings.ms('peekStayMs');
    return AnimatedBuilder(
      animation: _peek,
      builder: (context, _) {
        final ms = (_peek.value * _peek.duration!.inMilliseconds).round();
        final out = Curves.easeOut.transform(peekOut(ms, slide, stay));
        if (out <= 0) return const SizedBox.shrink();
        final h = p.height;
        final w = h * 400 / 684;
        final clip = map.rectToScreen(p.dir < 0
            ? Rect.fromLTRB(p.edgeX - w * 1.2, p.feetY - h, p.edgeX, p.feetY)
            : Rect.fromLTRB(p.edgeX, p.feetY - h, p.edgeX + w * 1.2, p.feetY));
        final left = p.dir < 0
            ? p.edgeX - out * w * .8
            : p.edgeX - w + out * w * .8;
        final skel = map.rectToScreen(
            Rect.fromLTWH(left, p.feetY - h, w, h));
        return Positioned.fromRect(
          rect: clip,
          child: ClipRect(
            child: Stack(clipBehavior: Clip.hardEdge, children: [
              Positioned(
                left: skel.left - clip.left,
                top: 0,
                width: skel.width,
                height: skel.height,
                child: Transform.rotate(
                  angle: -p.dir * .08 * out,
                  child: Image.asset(p.image,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }

  Widget _walkLayer(PictureMap map, YagaKitchenConfig cfg) {
    final wk = cfg.walk;
    return AnimatedBuilder(
      animation: _walk,
      builder: (context, _) {
        if (!_walk.isAnimating) return const SizedBox.shrink();
        final p = _walk.value;
        final h = wk.height;
        final w = h * 400 / 584;
        final x = wk.fromX + (wk.toX - wk.fromX) * p;
        // A tired hobble: a small bob with every step.
        final bob = (math.sin(p * wk.seconds * 5.5 * math.pi).abs()) * 6;
        final r = map.rectToScreen(
            Rect.fromLTWH(x, wk.feetY - h - bob, w, h));
        return Positioned.fromRect(
          rect: r,
          child: Image.asset(wk.image,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink()),
        );
      },
    );
  }
}

class _ThreadPainter extends CustomPainter {
  _ThreadPainter(this.from, this.to);
  final Offset from;
  final Offset to;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
        from,
        to,
        Paint()
          ..color = const Color(0xAAE8E0F0)
          ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(_ThreadPainter old) => old.from != from || old.to != to;
}
