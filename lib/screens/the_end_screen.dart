import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w show Text;

import '../data/demo_done.dart';
import '../data/session_flag.dart';
import '../data/progress_reset.dart';
import '../data/the_end_config.dart';
import '../game/academy_cards.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/frame_cache.dart';
import '../game/language_state.dart';
import '../services/translation_service.dart';
import '../game/pause_controller.dart';
import '../game/treasure_vault.dart';
import '../main.dart' show Routes;
import '../theme.dart';
import '../widgets/bevel_button.dart';
import '../widgets/cover_frames.dart';
import '../widgets/tr_text.dart';

enum _EndPhase { loading, video, scroll, collapse, point, ending }

/// The last scene (27 Nov): the quill writes, the manuscript tells of the
/// journeys to come, the page collapses into a point like a universe, and
/// "To be continued…" fades in. It is a cinema moment, so there is no top
/// bar.
class TheEndScreen extends StatefulWidget {
  const TheEndScreen({
    super.key,
    this.config,
    this.preload = true,
    this.resetter,
  });

  final TheEndConfig? config;

  /// False in tests: the frames are not decoded ahead.
  final bool preload;

  /// Forgets the progress for "Play again"; the app uses [resetAll].
  final Future<void> Function()? resetter;

  static const Key clipKey = ValueKey('the_end_clip');
  static const Key parchmentKey = ValueKey('the_end_parchment');
  static const Key textBoxKey = ValueKey('the_end_text_box');
  static Key lineKey(int i) => ValueKey('the_end_line_$i');

  /// Present once line [i] is fully typed.
  static Key lineDoneKey(int i) => ValueKey('the_end_line_done_$i');
  static const Key collapseKey = ValueKey('the_end_collapse');
  static const Key pointKey = ValueKey('the_end_point');
  static const Key toBeKey = ValueKey('the_end_to_be_continued');
  static Key dotKey(int i) => ValueKey('the_end_dot_$i');
  static const Key playAgainKey = ValueKey('the_end_play_again');
  static const Key backKey = ValueKey('the_end_back_to_title');

  @override
  State<TheEndScreen> createState() => _TheEndScreenState();
}

class _TheEndScreenState extends State<TheEndScreen>
    with TickerProviderStateMixin {
  _EndPhase _phase = _EndPhase.loading;
  TheEndConfig? _cfg;
  List<String> _frames = const [];

  bool _canSkip = false;
  bool _videoGone = false;
  int _dots = 0;

  /// The manuscript lines in the player's language (typed word by word).
  List<String> _shown = const [];
  bool _buttonsOn = false;
  bool _leaving = false;

  late final AnimationController _fade = AnimationController(vsync: this);
  late final AnimationController _write = AnimationController(vsync: this);
  late final AnimationController _collapse = AnimationController(vsync: this);
  late final AnimationController _point = AnimationController(vsync: this);
  late final AnimationController _toBe = AnimationController(vsync: this);
  late final AnimationController _buttons = AnimationController(vsync: this);

  // Claude's synthesised sounds (27 Nov), on the effect layer.
  static const String _quillSound = 'assets/audio/quill_scratch.mp3';
  static const String _collapseSound = 'assets/audio/collapse_whoosh.mp3';
  static const String _pointSound = 'assets/audio/point_ting.mp3';
  static const String _chordSound = 'assets/audio/end_chord.mp3';

  void _sound(String path, {double volume = 1}) {
    final audio = AudioStateScope.maybeOf(context);
    if (audio == null) return;
    AudioService.instance.playLayer(path, audio, volume: volume).ignore();
  }

  /// The quill scratches while it writes: the clip and the manuscript lines.
  void _quill(bool on) {
    if (!on) {
      AudioService.instance.stopLayerLoop().ignore();
      return;
    }
    final audio = AudioStateScope.maybeOf(context);
    if (audio == null) return;
    AudioService.instance.loopLayer(_quillSound, audio, volume: 0.7).ignore();
  }

  Timer? _skipTimer;
  Timer? _holdTimer;
  Timer? _dotTimer;
  Timer? _buttonsTimer;

  @override
  void initState() {
    super.initState();
    // The demo is one run: from here on the title has no Play.
    DemoDone.mark();
    SessionFlag.close();
    // The cards of the first run are kept apart (written once, never again).
    TreasureVault.fillOnce(AcademyCardsStore.instance.taken).ignore();
    _fade.addStatusListener((s) {
      if (s != AnimationStatus.completed || !mounted) return;
      setState(() => _videoGone = true);
      _write.forward();
    });
    _write.addStatusListener((s) {
      if (s != AnimationStatus.completed || !mounted) return;
      _quill(false);
      _holdTimer?.cancel();
      _holdTimer = PausableTimer(_cfg!.hold, _toCollapse);
    });
    _collapse.addStatusListener((s) {
      if (s == AnimationStatus.completed) _toPoint();
    });
    _point.addStatusListener((s) {
      if (s == AnimationStatus.completed) _toEnding();
    });
    _toBe.addStatusListener((s) {
      if (s == AnimationStatus.completed) _startDots();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  @override
  void dispose() {
    AudioService.instance.stopLayer().ignore();
    _skipTimer?.cancel();
    _holdTimer?.cancel();
    _dotTimer?.cancel();
    _buttonsTimer?.cancel();
    _fade.dispose();
    _write.dispose();
    _collapse.dispose();
    _point.dispose();
    _toBe.dispose();
    _buttons.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final lang = LanguageScope.of(context).language.code;
    final cfg = widget.config ?? await TheEndConfig.load();
    _cfg = cfg;
    // The typewriter types the translated words, so the lines are translated
    // first (cached after the first time); English if it takes too long.
    try {
      _shown = await Future.wait([
        for (final l in cfg.lines) TranslationService.instance.translate(l, lang)
      ]).timeout(const Duration(seconds: 4));
    } catch (_) {
      _shown = cfg.lines;
    }
    if (!mounted) return;
    _frames = numberedFrames(cfg.clipDir, cfg.clipPrefix, cfg.clipFrames);
    _fade.duration = cfg.parchmentFade;
    _write.duration = cfg.writingFor(_shown);
    _collapse.duration = cfg.collapse;
    _point.duration = cfg.blink;
    _toBe.duration = cfg.toBeFade;
    _buttons.duration = cfg.buttonsFade;
    if (!mounted) return;
    if (widget.preload) {
      // Never wait long: the clip may start with frames still decoding.
      await Future.any<void>([
        Future.wait([
          preloadFrames(context, _frames),
          preloadFrames(context, [cfg.parchmentImage]),
        ]),
        Future<void>.delayed(cfg.preloadMax),
      ]);
    }
    if (!mounted) return;
    setState(() => _phase = _EndPhase.video);
    _quill(true);
    _skipTimer = PausableTimer(cfg.skipAfter, () => _canSkip = true);
  }

  // ── The story ────────────────────────────────────────────────────────────

  void _clipDone() {
    if (_phase == _EndPhase.video) _toScroll();
  }

  void _toScroll() {
    if (!mounted || _phase != _EndPhase.video) return;
    _skipTimer?.cancel();
    setState(() => _phase = _EndPhase.scroll);
    _fade.forward();
  }

  void _toCollapse() {
    if (!mounted || _phase != _EndPhase.scroll) return;
    _holdTimer?.cancel();
    _write.stop();
    _quill(false);
    setState(() => _phase = _EndPhase.collapse);
    _sound(_collapseSound);
    _collapse.forward();
  }

  void _toPoint() {
    if (!mounted || _phase != _EndPhase.collapse) return;
    setState(() => _phase = _EndPhase.point);
    _sound(_pointSound, volume: 0.8);
    _point.forward();
  }

  void _toEnding() {
    if (!mounted || _phase != _EndPhase.point) return;
    setState(() => _phase = _EndPhase.ending);
    _sound(_chordSound, volume: 0.8);
    _toBe.forward();
  }

  void _startDots() {
    final cfg = _cfg!;
    _dotTimer?.cancel();
    _dotTimer = PausableTimer.periodic(cfg.dot, (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _dots++);
      if (_dots >= cfg.dots) {
        t.cancel();
        _buttonsTimer = PausableTimer(cfg.buttonsDelay, () {
          if (!mounted) return;
          setState(() => _buttonsOn = true);
          _buttons.forward();
        });
      }
    });
  }

  /// A tap skips the clip (after the first seconds) or the reading.
  void _tap() {
    switch (_phase) {
      case _EndPhase.video:
        if (_canSkip) _toScroll();
      case _EndPhase.scroll:
        if (_fade.isCompleted) _toCollapse();
      default:
        break;
    }
  }

  Future<void> _go({required bool reset}) async {
    if (_leaving) return;
    _leaving = true;
    if (reset) await (widget.resetter ?? resetAll)();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, Routes.title, (_) => false);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cfg = _cfg;
    if (_phase == _EndPhase.loading || cfg == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          child: Stack(fit: StackFit.expand, children: [
            if (_phase == _EndPhase.video ||
                (_phase == _EndPhase.scroll && !_videoGone))
              CoverFrames(
                key: TheEndScreen.clipKey,
                frames: _frames,
                fps: cfg.clipFps,
                onComplete: _clipDone,
              ),
            if (_phase == _EndPhase.scroll) _scene(size, cfg),
            if (_phase == _EndPhase.collapse) _collapsing(size, cfg),
            if (_phase == _EndPhase.point) _pointLayer(size),
            if (_phase == _EndPhase.ending) _ending(size, cfg),
            if (_buttonsOn) _buttonRow(size, cfg),
          ]),
        );
      }),
    );
  }

  /// The parchment with the manuscript on it: the whole picture, so it can
  /// collapse as one.
  Widget _scene(Size size, TheEndConfig cfg) {
    return Stack(fit: StackFit.expand, children: [
      FadeTransition(
        opacity: _fade,
        child: CoverImage(
            key: TheEndScreen.parchmentKey, path: cfg.parchmentImage),
      ),
      _manuscript(size, cfg),
    ]);
  }

  /// The text box: the open part of the scroll, glued to the picture, cut to
  /// what is visible on this screen. The text shrinks to fit, never cut.
  Rect _textRect(Size size, TheEndConfig cfg) {
    final m = CoverMapper(size);
    final a = cfg.textArea;
    final r = Rect.fromPoints(m.toScreen(a.left, a.top), m.toScreen(a.right, a.bottom))
        .intersect(Offset.zero & size);
    return r.deflate(size.shortestSide * cfg.paddingFraction);
  }

  Widget _manuscript(Size size, TheEndConfig cfg) {
    final r = _textRect(size, cfg);
    final style = HexColors.inkText(
      fontSize: r.width * cfg.fontFraction,
      fontWeight: FontWeight.w700,
      color: const Color(0xFF3A2410),
      height: 1.25,
    ).copyWith(fontStyle: FontStyle.italic);
    final shown = _shown.length == cfg.lines.length ? _shown : cfg.lines;
    final totalMs = cfg.writingFor(shown).inMilliseconds;
    final wordMs = cfg.word.inMilliseconds;
    return Positioned.fromRect(
      key: TheEndScreen.textBoxKey,
      rect: r,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: r.width,
          child: AnimatedBuilder(
            animation: _write,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < shown.length; i++)
                  Padding(
                    padding:
                        EdgeInsets.only(bottom: i == shown.length - 1 ? 0 : style.fontSize! * 0.7),
                    child: KeyedSubtree(
                      key: TheEndScreen.lineKey(i),
                      child: _typed(cfg, shown, i,
                          _write.value * totalMs, wordMs, style),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Line [i] typed word by word: the words not yet typed are laid out but
  /// invisible, so the text never jumps while it grows.
  Widget _typed(TheEndConfig cfg, List<String> shown, int i, double nowMs,
      int wordMs, TextStyle style) {
    final line = shown[i];
    final ends = TheEndConfig.wordEnds(line);
    final start = i == 0
        ? 0
        : cfg.lineEndMs(shown, i - 1) + wordMs + cfg.linePause.inMilliseconds;
    final words = ((nowMs - start) / wordMs).floor() + 1;
    final v = nowMs < start ? 0 : words.clamp(0, ends.length);
    final done = v >= ends.length;
    final cut = v == 0 ? 0 : ends[v - 1];
    final text = w.Text.rich(
      TextSpan(children: [
        TextSpan(text: line.substring(0, cut)),
        TextSpan(
            text: line.substring(cut),
            style: const TextStyle(color: Colors.transparent)),
      ]),
      style: style,
    );
    return done ? KeyedSubtree(key: TheEndScreen.lineDoneKey(i), child: text) : text;
  }

  /// The whole picture shrinks to the centre, spinning and glowing brighter.
  Widget _collapsing(Size size, TheEndConfig cfg) {
    return AnimatedBuilder(
      key: TheEndScreen.collapseKey,
      animation: _collapse,
      builder: (context, child) {
        final t = Curves.easeIn.transform(_collapse.value);
        return Transform.scale(
          scale: math.max(1 - t, 0.0001),
          child: Transform.rotate(
            angle: t * cfg.collapseTurns * 2 * math.pi,
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(
                  Colors.white.withOpacity(t), BlendMode.srcATop),
              child: child,
            ),
          ),
        );
      },
      child: _scene(size, cfg),
    );
  }

  /// A small gold-white point that flashes and blinks on the black.
  Widget _pointLayer(Size size) {
    final blinks = _cfg!.blinks;
    return IgnorePointer(
      child: AnimatedBuilder(
        key: TheEndScreen.pointKey,
        animation: _point,
        builder: (context, _) {
          final v = math.sin(blinks * math.pi * _point.value);
          return CustomPaint(
            size: size,
            painter: _PointPainter(opacity: v * v),
          );
        },
      ),
    );
  }

  Widget _ending(Size size, TheEndConfig cfg) {
    final font = size.shortestSide * 0.075;
    final style = HexColors.inkText(
        fontSize: font,
        fontWeight: FontWeight.w700,
        color: HexColors.goldenGlow,
        height: 1.1);
    return IgnorePointer(
      child: Center(
        child: SizedBox(
          width: size.width * 0.9,
          child: FadeTransition(
            opacity: _toBe,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                key: TheEndScreen.toBeKey,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(cfg.text('to_be_continued'), style: style),
                  for (var i = 0; i < cfg.dots; i++)
                    Opacity(
                      key: TheEndScreen.dotKey(i),
                      opacity: i < _dots ? 1 : 0,
                      child: w.Text('.', style: style),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buttonRow(Size size, TheEndConfig cfg) {
    final inset = MediaQuery.of(context).padding;
    final compact = size.shortestSide < 600;
    Widget button(Key key, String label, VoidCallback onTap) => Expanded(
          child: Center(
            child: _EndButton(
                key: key, label: label, compact: compact, onTap: onTap),
          ),
        );
    return Positioned(
      left: inset.left + size.width * 0.03,
      right: inset.right + size.width * 0.03,
      bottom: inset.bottom + size.height * 0.04,
      child: FadeTransition(
        opacity: _buttons,
        child: Row(children: [
          if (cfg.playAgain)
            button(TheEndScreen.playAgainKey, cfg.text('play_again'),
                () => _go(reset: true)),
          button(TheEndScreen.backKey, cfg.text('back_to_title'),
              () => _go(reset: false)),
        ]),
      ),
    );
  }
}

/// A button of the last scene: at least 48 high, its label shrinks to fit.
class _EndButton extends StatelessWidget {
  const _EndButton(
      {super.key,
      required this.label,
      required this.compact,
      required this.onTap});

  final String label;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 44),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: BevelButton(label: label, compact: compact, onPressed: onTap),
          ),
        ),
      ),
    );
  }
}

class _PointPainter extends CustomPainter {
  const _PointPainter({required this.opacity});

  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final c = size.center(Offset.zero);
    final unit = size.shortestSide;
    // Soft glow: additive radial gradient fading to nothing at the edge.
    final glowR = unit * 0.06;
    canvas.drawCircle(
      c,
      glowR,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFF3C4).withOpacity(0.9 * opacity),
          HexColors.goldenGlow.withOpacity(0.35 * opacity),
          HexColors.goldenGlow.withOpacity(0),
        ], stops: const [
          0,
          0.35,
          1
        ]).createShader(Rect.fromCircle(center: c, radius: glowR)),
    );
    canvas.drawCircle(c, math.max(2.0, unit * 0.004),
        Paint()..color = const Color(0xFFFFFBEA).withOpacity(opacity));
  }

  @override
  bool shouldRepaint(_PointPainter old) => old.opacity != opacity;
}
