import 'dart:math' as math;

import 'package:flutter/material.dart';

/// How a crystal moves with its pumpkin (Nataliia, 23 Nov: try all three and
/// see which reads best).
enum StoneMove {
  /// The crystal lies on the floor under the pumpkin; the pumpkin hops up
  /// above it and only then the crystal shows and can be tapped.
  under,

  /// The crystal rides above the pumpkin and hops with it.
  rides,

  /// The crystal hops after the pumpkin, a little to its side and later.
  follows,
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
    this.moves = const [StoneMove.under, StoneMove.rides, StoneMove.follows],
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
      i < widget.moves.length ? widget.moves[i] : StoneMove.rides;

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

  /// 0..1 height of the hop now; [lag] (in hops) for the following crystal.
  double _hop({double lag = 0}) {
    final t = _turn.value * StoneCatch.hops - lag;
    if (t < 0) return 0;
    return math.sin((t % 1) * math.pi);
  }

  Offset _restOf(int i, Size s) {
    final p = _pumpkin(s);
    return Offset(
        s.width * _rest[i % _rest.length], s.height * widget.floorY - p / 2);
  }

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
    final h = _hop();
    return (
      c: rest - Offset(0, h * _hopHeight(s)),
      angle: math.sin(h * math.pi) * 0.25
    );
  }

  /// Where crystal [i] is now.
  Offset _stoneAt(int i, Size s) {
    final p = _pumpkin(s), st = _stone(s);
    final rest = _restOf(i, s);
    switch (_move(i)) {
      case StoneMove.under:
        // On the floor where the pumpkin stands.
        return rest + Offset(0, p / 2 - st / 2);
      case StoneMove.rides:
        return _pumpkinAt(i, s).c - Offset(0, p / 2 + st * 0.7);
      case StoneMove.follows:
        final h = _hop(lag: 0.35);
        return rest +
            Offset(p * 0.95, p / 2 - st / 2 - h * _hopHeight(s) * 0.9);
    }
  }

  /// The crystal can be seen and tapped now.
  bool _open(int i) {
    if (i != _active || _caught.contains(i) || _roll.value < 1) return false;
    if (_move(i) == StoneMove.under) return _hop() > 0.6;
    return true;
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
      final hit = math.max(56.0, st * 1.4);
      final n = widget.stones.length;
      final children = <Widget>[];
      for (var i = 0; i < n; i++) {
        final stoneVisible =
            i == _active && !_caught.contains(i) && _roll.value >= 1;
        final stone = _stoneAt(i, s);
        // A crystal lying under its pumpkin is drawn first (behind it).
        if (stoneVisible && _move(i) == StoneMove.under) {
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
        if (stoneVisible && _move(i) != StoneMove.under) {
          children.add(Positioned(
            left: stone.dx - st / 2,
            top: stone.dy - st / 2,
            child: IgnorePointer(child: _stoneArt(i, st)),
          ));
        }
        // The tap zone, only while the crystal is open.
        if (_open(i)) {
          children.add(Positioned(
            left: stone.dx - hit / 2,
            top: stone.dy - hit / 2,
            width: hit,
            height: hit,
            child: GestureDetector(
              key: StoneCatch.stoneKey(i),
              behavior: HitTestBehavior.opaque,
              onTap: () => _tap(i, s),
            ),
          ));
        }
      }
      return Stack(clipBehavior: Clip.none, children: children);
    });
  }
}
