import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/yaga_road_config.dart';
import '../game/frame_cache.dart';
import 'cover_frames.dart';
import 'path_clip_player.dart';
import 'placeholder_asset.dart';
import 'spell_prompt.dart' show FirstTapGuard;

/// Lets the parent (YagaRoadScreen) start the hut turn, usually from the
/// spell bubble tap. [startTurn] is safe to call many times: only the first
/// call does anything.
class HutGladeController {
  _HutGladeState? _state;

  /// True after the first [startTurn].
  bool get turnStarted => _state?._guard.fired ?? _pendingStart;

  /// True once the turn clip has reached its last frame.
  bool get turnEnded => _state?._ended ?? false;

  bool _pendingStart = false;

  /// Shakes the picture a little for a moment (a wrong spell). Does nothing
  /// once the hut has started to turn.
  void wobble() => _state?._wobbleNow();

  /// Starts the `hut_turn` clip once. If its frames are still loading, the
  /// loop and a loading indicator stay until they are ready.
  void startTurn() {
    final s = _state;
    if (s == null) {
      _pendingStart = true;
      return;
    }
    s._startTurn();
  }

  void _attach(_HutGladeState s) {
    _state = s;
    if (_pendingStart) {
      _pendingStart = false;
      s._startTurn();
    }
  }

  void _detach(_HutGladeState s) {
    if (identical(_state, s)) _state = null;
  }
}

/// The glade: the `hut_wait` loop, a 300 ms crossfade into `hut_turn` that
/// stays on its last frame, and a pulsing door glow. All numbers come from
/// [config]. Frames fill the screen with BoxFit.cover; the door is placed
/// with [CoverMapper], so it stays glued to the picture.
class HutGlade extends StatefulWidget {
  const HutGlade({
    super.key,
    required this.config,
    this.controller,
    this.onTurnStart,
    this.onTurnEnded,
    this.onDoorTap,
    this.frameProbe,
  });

  final GladeCfg config;
  final HutGladeController? controller;

  /// Called once, together with the first `hut_turn` frame. Start the
  /// `hut_stomp` sound here (for example with `RoadSfx.play('hut_stomp')`).
  final VoidCallback? onTurnStart;

  /// Called once when the turn clip reaches its last frame.
  final VoidCallback? onTurnEnded;

  /// Called once when the glowing door is tapped (after the turn ended).
  final VoidCallback? onDoorTap;

  /// Tests replace the "does this frame decode" check (see [decodableFrames]).
  final Future<bool> Function(String path)? frameProbe;

  @override
  State<HutGlade> createState() => _HutGladeState();
}

class _HutGladeState extends State<HutGlade>
    with TickerProviderStateMixin {
  final FirstTapGuard _guard = FirstTapGuard();
  final FirstTapGuard _doorGuard = FirstTapGuard();

  late final AnimationController _pulse;
  late final AnimationController _wobble;
  Timer? _turnTimer;

  List<String> _wait = const [];
  final List<String> _turn = []; // grows while the frames decode
  List<String> _turnPlay = const []; // what is played (a snapshot)
  bool _waitReady = false;
  Future<void>? _turnLoad;
  bool _turnLoaded = false;

  bool _turnShown = false; // the turn layer is in the tree
  bool _crossfaded = false; // the loop below is no longer needed
  bool _ended = false;

  @override
  void initState() {
    super.initState();
    final pulseMs = (widget.config.door.pulseSec * 1000).round();
    // One pulse cycle = up and down.
    _pulse = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: (pulseMs ~/ 2).clamp(100, 100000)),
    );
    _wobble = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.config.spellCards.wobbleMs),
    );
    widget.controller?._attach(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(HutGlade old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._detach(this);
      widget.controller?._attach(this);
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(this);
    _pulse.dispose();
    _wobble.dispose();
    _turnTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    final w = widget.config.wait;
    final t = widget.config.turn;
    // The turn preload starts as soon as the glade is shown (R5.11).
    _turnLoad = _loadTurn(t);
    final wait = await decodableFrames(
      context,
      numberedFrames(w.dir, w.prefix, w.count),
      probe: widget.frameProbe,
    );
    if (!mounted) return;
    setState(() {
      _wait = wait;
      _waitReady = true;
    });
  }

  /// Decodes the turn frames one by one into [_turn], so a start that has to
  /// go on without the last ones can still play what is ready.
  Future<void> _loadTurn(ClipCfg t) async {
    for (final f in numberedFrames(t.dir, t.prefix, t.count)) {
      if (!mounted) return;
      final ok = await decodableFrames(context, [f], probe: widget.frameProbe);
      if (ok.isNotEmpty) _turn.add(f);
    }
    _turnLoaded = true;
    if (mounted) setState(() {});
  }

  void _wobbleNow() {
    if (!mounted || _guard.fired) return;
    _wobble.forward(from: 0);
  }

  Future<void> _startTurn() async {
    if (!_guard.tryFire()) return;
    if (mounted) setState(() {}); // shows the loading state if needed
    // Wait for the loading started in initState (it may not have started yet
    // when the very first frame is not built).
    while (_turnLoad == null) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
      if (!mounted) return;
    }
    // A frame whose decode never finishes must not freeze the hut: after
    // turnWaitMaxMs it turns with the frames that are ready.
    final timeout = Completer<void>();
    _turnTimer = Timer(Duration(milliseconds: widget.config.turnWaitMaxMs),
        () => timeout.complete());
    await Future.any<void>([_turnLoad!, timeout.future]);
    _turnTimer?.cancel();
    if (!mounted) return;
    _turnPlay = List<String>.of(_turn);
    if (_turnPlay.isEmpty) {
      // No turn frame can be decoded: stay on the loop, but let the story go on.
      setState(() => _crossfaded = true);
      _finishTurn();
      return;
    }
    setState(() => _turnShown = true);
    // The first turn frame is painted in this frame: stomp starts with it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onTurnStart?.call();
    });
  }

  void _finishTurn() {
    if (_ended) return;
    _ended = true;
    _pulse.repeat(reverse: true);
    widget.onTurnEnded?.call();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final loading = _guard.fired && !_turnShown && !_turnLoaded;
    return LayoutBuilder(builder: (context, box) {
      final size = Size(box.maxWidth, box.maxHeight);
      return _wobbling(size, Stack(
        fit: StackFit.expand,
        children: [
          if (!_waitReady)
            const ColoredBox(color: Colors.black)
          else if (_wait.isEmpty)
            const PlaceholderWidget(
              label: 'hut_wait frames',
              color: Color(0xFF2A2236),
            )
          else if (!_crossfaded)
            CoverFrames(
              key: const ValueKey('hut_wait'),
              frames: _wait,
              fps: cfg.wait.fps.toDouble(),
              loop: true,
            ),
          if (_turnShown)
            TweenAnimationBuilder<double>(
              key: const ValueKey('hut_turn_fade'),
              tween: Tween<double>(begin: 0, end: 1),
              duration: Duration(milliseconds: cfg.crossfadeMs),
              onEnd: () {
                if (mounted) setState(() => _crossfaded = true);
              },
              builder: (_, v, child) => Opacity(opacity: v, child: child),
              child: CoverFrames(
                key: const ValueKey('hut_turn'),
                frames: _turnPlay,
                fps: cfg.turn.fps.toDouble(),
                loop: false,
                onComplete: _finishTurn,
              ),
            ),
          if (loading)
            const Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          if (_ended) _door(size),
        ],
      ));
    });
  }

  /// A small horizontal shake of the whole picture. It is scaled up a hair
  /// so no black edge shows while it moves.
  Widget _wobbling(Size size, Widget child) {
    final px = widget.config.spellCards.wobblePx;
    return AnimatedBuilder(
      animation: _wobble,
      child: child,
      builder: (context, child) {
        final t = _wobble.value;
        if (t <= 0 || t >= 1 || size.width <= 0) return child!;
        final dx = px * (1 - t) * math.sin(t * math.pi * 6);
        final scale = 1 + 2 * px / size.width;
        return ClipRect(
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..translate(dx)
              ..scale(scale),
            child: child,
          ),
        );
      },
    );
  }

  Widget _door(Size size) {
    final door = widget.config.door;
    final mapper = CoverMapper(size);
    final centre = mapper.toScreen(door.x, door.y);
    final glow = door.size * mapper.side;
    final target = glow < 44 ? 44.0 : glow;
    return Positioned(
      left: centre.dx - target / 2,
      top: centre.dy - target / 2,
      width: target,
      height: target,
      child: Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('hut_door'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (_doorGuard.tryFire()) widget.onDoorTap?.call();
          },
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (_, __) {
              final v = Curves.easeInOut.transform(_pulse.value);
              return DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFFD27A).withOpacity(0.25 + 0.45 * v),
                      const Color(0xFFFFD27A).withOpacity(0.0),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
