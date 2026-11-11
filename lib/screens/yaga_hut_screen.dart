import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../data/story_data.dart';
import '../data/yaga_road_config.dart';
import '../data/yaga_road_texts.dart';
import '../widgets/book_button.dart';
import '../widgets/hut_inside_effects.dart';
import '../widgets/story_bubble.dart';
import '../widgets/tr_text.dart';
import '../widgets/top_bar.dart';

/// The inside of Baba Yaga's hut: a wide picture covering the screen, fire,
/// steam and lantern glow drawn in code, and one apprentice line. Nothing
/// else happens here and nothing navigates by itself.
class YagaHutScreen extends StatefulWidget {
  const YagaHutScreen({super.key, @visibleForTesting this.config});

  /// Tests pass the config so nothing is read from the asset bundle.
  final YagaRoadConfig? config;

  @override
  State<YagaHutScreen> createState() => _YagaHutScreenState();
}

class _YagaHutScreenState extends State<YagaHutScreen>
    with SingleTickerProviderStateMixin {
  // yaga_hut_inside.webp is 1536 x 719.
  static const double _imageAspect = 1536 / 719;

  /// Below this many pixels of hidden picture there is nothing to look at.
  static const double _minRange = 8;

  late final AnimationController _glide;
  YagaRoadConfig? _config;
  bool _bubbleOpen = true;

  /// Where the view is: 0 = left edge of the picture, 1 = right edge.
  final ValueNotifier<double> _pos = ValueNotifier<double>(0.5);
  bool _started = false;
  bool _hintOn = false;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    _glide = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 4000));
    _config = widget.config ?? YagaRoadConfig.lastGood;
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      await StoryData.instance.load();
      final cfg = _config ?? await YagaRoadConfig.load();
      if (!mounted) return;
      setState(() => _config = cfg);
    } catch (_) {
      // Without the config the screen stays a dark room with the top bar.
    }
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _glide.dispose();
    _pos.dispose();
    super.dispose();
  }

  /// Width of the picture that does not fit the screen, in pixels.
  static double _rangeFor(Size size) =>
      math.max(0.0, size.height * _imageAspect - size.width);

  /// First layout: wide screens show everything; narrow ones start at the
  /// left edge and glide to the centre so the whole kitchen is seen once.
  void _begin(YagaRoadConfig cfg, double range) {
    if (_started || !mounted) return;
    _started = true;
    if (range <= _minRange) {
      _pos.value = 0.5;
      return;
    }
    _pos.value = 0;
    _glide.duration = Duration(milliseconds: cfg.hut.glideMs);
    final curve = CurvedAnimation(parent: _glide, curve: Curves.easeInOut);
    void tick() => _pos.value = 0.5 * curve.value;
    _glide.addListener(tick);
    _glide.addStatusListener((status) {
      if (status != AnimationStatus.completed || !mounted) return;
      setState(() => _hintOn = true);
      _hintTimer = Timer(Duration(milliseconds: cfg.hut.hintMs), () {
        if (mounted) setState(() => _hintOn = false);
      });
    });
    _glide.forward();
  }

  void _dragStart(DragStartDetails _) {
    // The player takes over: the glide stops and the hint is not needed.
    _glide.stop();
    _hintTimer?.cancel();
    if (_hintOn) setState(() => _hintOn = false);
  }

  void _dragUpdate(DragUpdateDetails d, double range) {
    if (range <= _minRange) return;
    // Dragging right moves the picture right, so the view moves left.
    _pos.value = (_pos.value - d.delta.dx / range).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final cfg = _config;
    return Scaffold(
      backgroundColor: const Color(0xFF0B0907),
      body: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        final range = _rangeFor(size);
        if (cfg != null && !_started) {
          WidgetsBinding.instance
              .addPostFrameCallback((_) => _begin(cfg, range));
        }
        return Stack(fit: StackFit.expand, children: [
          const ColoredBox(color: Color(0xFF0B0907)),
          if (cfg != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: _dragStart,
              onHorizontalDragUpdate: (d) => _dragUpdate(d, range),
              child: ValueListenableBuilder<double>(
                valueListenable: _pos,
                builder: (_, pos, __) {
                  // Cover fills the height; the alignment is the view.
                  final a = Alignment(
                      range <= _minRange ? 0 : 2 * pos - 1, 0);
                  return Stack(fit: StackFit.expand, children: [
                    Image.asset(
                      cfg.hut.backdrop,
                      key: const Key('hut_picture'),
                      fit: BoxFit.cover,
                      alignment: a,
                      width: double.infinity,
                      height: double.infinity,
                      errorBuilder: (_, __, ___) =>
                          const ColoredBox(color: Color(0xFF0B0907)),
                    ),
                    // Same alignment: the effects stay glued to the picture.
                    HutInsideEffects(
                      config: cfg.hut,
                      alignment: a,
                      imageAspect: _imageAspect,
                    ),
                  ]);
                },
              ),
            ),
          if (cfg != null)
            IgnorePointer(
              child: SafeArea(
                child: Align(
                  alignment: const Alignment(0, -0.7),
                  child: AnimatedOpacity(
                    key: const Key('hut_drag_hint'),
                    opacity: _hintOn ? 1 : 0,
                    duration: const Duration(milliseconds: 500),
                    child: Text(
                      YagaRoadTexts.resolve('hut_drag_hint', config: cfg),
                      textAlign: TextAlign.center,
                      style: bubbleTextStyle(),
                    ),
                  ),
                ),
              ),
            ),
          if (cfg != null && _bubbleOpen)
            BubbleStage(entries: [
              BubbleEntry(
                id: 1,
                speaker: 'player',
                lineKey: 'road_apprentice_inside',
                text: YagaRoadTexts.resolve('apprentice_inside', config: cfg),
                anchor: StoryData.instance.speaker('player'),
                onDone: () {
                  if (mounted) setState(() => _bubbleOpen = false);
                },
              ),
            ]),
          const TopBar(bookButton: BookButton()),
        ]);
      }),
    );
  }
}
