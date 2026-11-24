import 'dart:math' as math;

import 'package:flutter/material.dart';

/// How a crystal moves with its pumpkin (Nataliia, 24 Nov).
enum StoneMove {
  /// The pumpkin stands still; the crystal hides behind it, jumps out above
  /// it and hides again. It can be tapped while it is up.
  peek,

  /// The crystal jumps out from behind the pumpkin and lands beside it; the
  /// pumpkin hops after it and covers it again. Then the next jump.
  chase,

  /// Both hop at once in opposite directions, crossing each other's path.
  dance,
}

/// The Wizard's stones (23 Nov): three pumpkins roll out from under the desk
/// and stand on the floor. One at a time a pumpkin hops in place, and its
/// crystal moves as its [StoneMove] says — never covered while it can be
/// tapped. A tap catches it ([onCaught], with the crystal's centre on
/// screen). After [hops] hops without a catch [onMissed] is called and the
/// same pumpkin tries again. After the last crystal [onAllDone] is called.
///
/// The pause button stops it (its tickers follow [TickerMode]).
class StoneCatch extends StatefulWidget {
  const StoneCatch({
    super.key,
    required this.stones,
    required this.onCaught,
    required this.onMissed,
    required this.onAllDone,
    this.moves = const [StoneMove.peek, StoneMove.chase, StoneMove.dance],
    this.floorY = 0.88,
  });

  /// One picture per crystal, in the order they are caught.
  final List<String> stones;
  final List<StoneMove> moves;
  final void Function(int index, Offset at) onCaught;
  final VoidCallback onMissed;
  final VoidCallback onAllDone;

  /// Where the pumpkins stand, as a fraction of the screen height.
  final double floorY;

  static const String pumpkinPicture =
      'assets/images/wizard_road/pumpkin_hop.webp';

  static Key stoneKey(int i) => ValueKey('lab_stone_$i');
  static Key pumpkinKey(int i) => ValueKey('lab_stone_pumpkin_$i');

  static const int rollMs = 1400;
  static const int hopMs = 1100;
  static const int hops = 4;

  @override
  State<StoneCatch> createState() => _StoneCatchState();
}

class _StoneCatchState extends State<StoneCatch> with TickerProviderStateMixin {
  late final AnimationController _roll = AnimationController(
      vsync: this, duration: const Duration(milliseconds: StoneCatch.rollMs))
    ..addListener(_tick)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _nextTurn();
    });
  late final AnimationController _turn = AnimationController(
      vsync: this,
      duration:
          const Duration(milliseconds: StoneCatch.hopMs * StoneCatch.hops))
    ..addListener(_tick)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _turnEnded();
    });

  int _active = -1;
  final Set<int> _caught = <int>{};

  static const List<double> _rest = [0.25, 0.5, 0.75];

  @override
  void initState() {
    super.initState();
    _roll.forward();
  }

  @override
  void dispose() {
    _roll.dispose();
    _turn.dispose();
    super.dispose();
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  StoneMove _move(int i) =>
      i < widget.moves.length ? widget.moves[i] : StoneMove.dance;

  void _nextTurn() {
    if (!mounted) return;
    for (var i = 0; i < widget.stones.length; i++) {
      if (!_caught.contains(i)) {
        _active = i;
        _turn.forward(from: 0);
        return;
      }
    }
    _active = -1;
    widget.onAllDone();
  }

  void _turnEnded() {
    if (!mounted || _active < 0) return;
    if (!_caught.contains(_active)) {
      widget.onMissed();
      _turn.forward(from: 0); // the same pumpkin tries again
    }
  }

  double _pumpkin(Size s) => math.min(s.height * 0.10, s.width * 0.2);
  double _stone(Size s) => _pumpkin(s) * 0.7;
  double _hopHeight(Size s) => _pumpkin(s) * 1.6;

  /// The hop now: its number and 0..1 inside it.
  ({int k, double t}) _phase() {
    final v = _turn.value * StoneCatch.hops;
    final k = math.min(v.floor(), StoneCatch.hops - 1);
    return (k: k, t: v - k);
  }

  Offset _restOf(int i, Size s) {
    final p = _pumpkin(s);
    return Offset(
        s.width * _rest[i % _rest.length], s.height * widget.floorY - p / 2);
  }

  // ── chase: the crystal jumps a step aside, the pumpkin follows ──────────
  // Steps right, right, left, left: after four hops it is home again.
  static const List<int> _chaseDir = [1, 1, -1, -1];
  double _step(Size s) => math.min(_pumpkin(s) * 1.4, s.width * 0.11);

  /// Where the pumpkin stands before chase hop [k] (an x offset from rest).
  double _chaseFrom(int k, Size s) {
    var x = 0.0;
    for (var j = 0; j < k; j++) {
      x += _chaseDir[j % _chaseDir.length] * _step(s);
    }
    return x;
  }

  static double _arc(double t) => math.sin(t.clamp(0.0, 1.0) * math.pi);

  /// The pumpkin [i]: centre and turn.
  ({Offset c, double angle}) _pumpkinAt(int i, Size s) {
    final p = _pumpkin(s);
    final rest = _restOf(i, s);
    if (_roll.value < 1) {
      final t = Curves.easeOut.transform(_roll.value);
      final x = -p + (rest.dx + p) * t;
      return (c: Offset(x, rest.dy), angle: t * math.pi * 4);
    }
    if (i != _active || _caught.contains(i)) return (c: rest, angle: 0);
    final ph = _phase();
    switch (_move(i)) {
      case StoneMove.peek:
        // Stands still; only a little wobble when the crystal jumps.
        return (c: rest, angle: math.sin(ph.t * math.pi * 2) * 0.06);
      case StoneMove.chase:
        final from = _chaseFrom(ph.k, s);
        final dir = _chaseDir[ph.k % _chaseDir.length];
        // The second half of the hop: the pumpkin jumps onto the crystal.
        final u = ((ph.t - 0.5) / 0.5).clamp(0.0, 1.0);
        final x = from + dir * _step(s) * Curves.easeInOut.transform(u);
        final h = _arc(u) * _hopHeight(s) * 0.7;
        return (c: rest + Offset(x, -h), angle: dir * _arc(u) * 0.3);
      case StoneMove.dance:
        final a = _step(s) * 1.2;
        final x = a * math.sin(_turn.value * math.pi * 2);
        final h = _arc(ph.t) * _hopHeight(s);
        return (c: rest + Offset(x, -h), angle: math.sin(ph.t * math.pi) * 0.25);
    }
  }

  /// Where crystal [i] is now.
  Offset _stoneAt(int i, Size s) {
    final p = _pumpkin(s), st = _stone(s);
    final rest = _restOf(i, s);
    final floor = rest + Offset(0, p / 2 - st / 2);
    final ph = _phase();
    switch (_move(i)) {
      case StoneMove.peek:
        // Up from behind the pumpkin and back down behind it.
        return rest - Offset(0, _arc(ph.t) * _hopHeight(s) * 1.1);
      case StoneMove.chase:
        final from = _chaseFrom(ph.k, s);
        final dir = _chaseDir[ph.k % _chaseDir.length];
        // The first half: it jumps out and lands one step aside.
        final u = (ph.t / 0.45).clamp(0.0, 1.0);
        final x = from + dir * _step(s) * u;
        return floor + Offset(x, -_arc(u) * _hopHeight(s) * 1.2);
      case StoneMove.dance:
        // The mirror path, half a hop behind: they cross twice a round.
        final a = _step(s) * 1.2;
        final x = -a * math.sin(_turn.value * math.pi * 2);
        final h = _arc((ph.t + 0.5) % 1) * _hopHeight(s) * 1.3;
        return floor + Offset(x, -h - p * 0.3);
    }
  }

  /// The crystal is out from behind its pumpkin.
  bool _out(int i) {
    final t = _phase().t;
    switch (_move(i)) {
      case StoneMove.peek:
        return _arc(t) > 0.45;
      case StoneMove.chase:
        return t > 0.08 && t < 0.88;
      case StoneMove.dance:
        return true;
    }
  }

  /// The crystal can be seen and tapped now.
  bool _open(int i) {
    if (i != _active || _caught.contains(i) || _roll.value < 1) return false;
    return _out(i);
  }

  void _tap(int i, Size s) {
    if (!_open(i)) return;
    final at = _stoneAt(i, s);
    setState(() => _caught.add(i));
    widget.onCaught(i, at);
    // Time for the Wizard's wave before the next pumpkin.
    _turn.stop();
    Future<void>.delayed(const Duration(milliseconds: 3200), () {
      if (mounted) _nextTurn();
    });
  }

  Widget _stoneArt(int i, double st) => SizedBox(
        width: st,
        height: st,
        child: Image.asset(widget.stones[i],
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => const SizedBox.shrink()),
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final s = Size(box.maxWidth, box.maxHeight);
      final p = _pumpkin(s), st = _stone(s);
      final hit = math.max(72.0, st * 1.8);
      final n = widget.stones.length;
      final children = <Widget>[];
      for (var i = 0; i < n; i++) {
        final stoneVisible =
            i == _active && !_caught.contains(i) && _roll.value >= 1;
        final stone = _stoneAt(i, s);
        // A crystal that hides behind its pumpkin is drawn first.
        final behind = _move(i) != StoneMove.dance;
        if (stoneVisible && behind) {
          children.add(Positioned(
            left: stone.dx - st / 2,
            top: stone.dy - st / 2,
            child: IgnorePointer(child: _stoneArt(i, st)),
          ));
        }
        final pk = _pumpkinAt(i, s);
        children.add(Positioned(
          left: pk.c.dx - p / 2,
          top: pk.c.dy - p / 2,
          width: p,
          height: p,
          child: IgnorePointer(
            child: Transform.rotate(
              angle: pk.angle,
              child: Image.asset(StoneCatch.pumpkinPicture,
                  key: StoneCatch.pumpkinKey(i),
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            ),
          ),
        ));
        if (stoneVisible && !behind) {
          children.add(Positioned(
            left: stone.dx - st / 2,
            top: stone.dy - st / 2,
            child: IgnorePointer(child: _stoneArt(i, st)),
          ));
        }
        // Where the crystal can be tapped (for tests to find); the catch
        // itself is the press below.
        if (_open(i)) {
          children.add(Positioned(
            left: stone.dx - hit / 2,
            top: stone.dy - hit / 2,
            width: hit,
            height: hit,
            child: SizedBox(key: StoneCatch.stoneKey(i)),
          ));
        }
      }
      // The catch is the press itself, near where the crystal is at that
      // moment (24 Nov: a tap on a moving crystal was lost when it moved
      // or hid before the finger came up). It does not block other taps.
      return Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) {
          final i = _active;
          if (i < 0 || !_open(i)) return;
          if ((e.localPosition - _stoneAt(i, s)).distance <= hit * 0.6) {
            _tap(i, s);
          }
        },
        child: Stack(clipBehavior: Clip.none, children: children),
      );
    });
  }
}
