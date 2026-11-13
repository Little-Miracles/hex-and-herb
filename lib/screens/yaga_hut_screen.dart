import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../data/story_data.dart';
import '../data/yaga_kitchen_config.dart';
import '../data/yaga_road_config.dart';
import '../data/yaga_road_texts.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/hut_exit.dart';
import '../game/hut_hit.dart';
import '../game/jar_placement.dart';
import '../game/hut_guide_layout.dart';
import '../game/kitchen_guide.dart';
import '../game/kitchen_store.dart';
import '../game/voice_service.dart';
import '../game/yaga_kitchen.dart';
import '../widgets/book_button.dart';
import '../widgets/finale/progress_chip.dart';
import '../widgets/fly_to_book.dart';
import '../widgets/exit_question.dart';
import '../widgets/herb_motion.dart';
import '../widgets/hut_inside_effects.dart';
import '../widgets/hut_life.dart';
import '../widgets/hut_spots.dart';
import '../widgets/jar_zoom.dart';
import '../widgets/yaga_guide_figure.dart';
import '../widgets/ingredient_image.dart';
import '../widgets/kitchen_table.dart';
import '../widgets/kitchen_vessels.dart';
import '../widgets/skeleton_pop.dart';
import '../widgets/story_bubble.dart';
import '../widgets/top_bar.dart';
import '../widgets/tr_text.dart';
import '../widgets/yaga_cupboard.dart';

/// The inside of Baba Yaga's hut and her kitchen: a wide picture covering the
/// screen with fire, steam and lantern glow drawn in code. The apprentice
/// gathers the herbs (hanging bundles, the jars in the cupboard, the aloe on
/// the table), chops them and puts them into the right vessel. Baba Yaga
/// stands in the hut and leads step by step. The door (left) asks "Back to the
/// crossroads?"; nothing else navigates by itself.
class YagaHutScreen extends StatefulWidget {
  const YagaHutScreen({
    super.key,
    @visibleForTesting this.config,
    @visibleForTesting this.kitchen,
    @visibleForTesting this.game,
    @visibleForTesting this.random,
    @visibleForTesting this.placement,
  });

  /// Tests pass the config so nothing is read from the asset bundle.
  final YagaRoadConfig? config;

  /// Tests pass the kitchen data and the rules (with their own ledger).
  final YagaKitchenConfig? kitchen;
  final KitchenGame? game;
  final math.Random? random;

  /// Tests pass where the jars stand; normally drawn on each visit.
  final JarPlacement? placement;

  @override
  State<YagaHutScreen> createState() => _YagaHutScreenState();
}

/// A thing flying to the book.
class _Flight {
  _Flight(this.id, this.from, this.size, this.child, this.duration,
      {this.swing = false});
  final int id;
  final Offset from;
  final Size size;
  final Widget child;
  final Duration duration;
  final bool swing;
}

/// A bubble that is not the first apprentice line.
class _Talk {
  _Talk(this.id, this.tag, this.speaker, this.anchorKey, this.text);
  final int id;

  /// Bubbles with the same tag replace each other.
  final String tag;
  final String speaker;
  final String anchorKey;
  final String text;
}

/// A jar on its way closer.
class _ZoomReq {
  _ZoomReq(this.id, this.rect, this.item, this.name, this.thing, this.def,
      this.hitId);
  final int id;
  final Rect rect;
  final String? item;
  final String name;
  final Widget Function(double height) thing;
  final JarDef def;
  final String hitId;
}

class _YagaHutScreenState extends State<YagaHutScreen>
    with TickerProviderStateMixin {
  // yaga_hut_inside.webp is 1536 x 719.
  static const double _imageAspect = 1536 / 719;

  /// Below this many pixels of hidden picture there is nothing to look at.
  static const double _minRange = 8;

  late final AnimationController _glide;
  late final AnimationController _pulse;
  late final math.Random _random = widget.random ?? math.Random();
  final GlobalKey _rootKey = GlobalKey();
  YagaRoadConfig? _config;
  YagaKitchenConfig? _kitchen;
  KitchenGame? _game;
  AudioState? _audio;
  KitchenGuide? _guide;
  JarPlacement? _placement;
  late final AnimationController _breathe; // Baba Yaga breathes, slowly
  late final AnimationController _swayClock; // seconds for the swaying bundles
  final ValueNotifier<double> _swaySeconds = ValueNotifier<double>(0);
  String _guideSide = 'left';
  Size? _sideFor;
  Timer? _idle;
  bool _bubbleOpen = true;
  bool _stepShown = false;
  bool _askExit = false;
  _ZoomReq? _zoom;
  final Set<String> _tried = <String>{}; // jar spots tried and wrong

  /// Where the view is: 0 = left edge of the picture, 1 = right edge.
  final ValueNotifier<double> _pos = ValueNotifier<double>(0.5);
  bool _started = false;
  bool _hintOn = false;
  Timer? _hintTimer;
  Size _lastSize = const Size(1280, 800);

  int _serial = 0;
  final List<HerbMotion> _motions = [];
  final List<_Flight> _flights = [];
  final List<_Talk> _talks = [];
  final List<int> _pops = [];
  final List<Timer> _timers = [];
  bool _cupboardOpen = false;
  List<JarDef> _jarOrder = const [];

  @override
  void initState() {
    super.initState();
    _glide = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 4000));
    _pulse = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2400))
      ..repeat(reverse: true);
    _breathe = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 4000))
      ..repeat(reverse: true);
    _swayClock =
        AnimationController(vsync: this, duration: const Duration(hours: 1))
          ..addListener(() => _swaySeconds.value =
              _swayClock.value * _swayClock.duration!.inMilliseconds / 1000)
          ..forward();
    _config = widget.config ?? YagaRoadConfig.lastGood;
    _kitchen = widget.kitchen ?? YagaKitchenConfig.lastGood;
    _game = widget.game;
    _game?.addListener(_gameChanged);
    _prepare();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _audio = AudioStateScope.maybeOf(context);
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
    try {
      final kc = _kitchen ?? await YagaKitchenConfig.load();
      final game = _game ?? await KitchenStore.instance.open(kc);
      if (!mounted) return;
      if (_game == null) game.addListener(_gameChanged);
      setState(() {
        _kitchen = kc;
        _game = game;
        _guide = KitchenGuide(game, kc);
        _placement = widget.placement ?? JarPlacement.draw(kc, game, _random);
      });
      _maybeOrder();
    } catch (_) {
      // Without the kitchen data the hut is only a room to look at.
    }
  }

  void _gameChanged() {
    if (!mounted) return;
    final advanced = _guide?.update() ?? false;
    setState(() {});
    if (advanced) _sayStep();
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _idle?.cancel();
    for (final t in _timers) {
      t.cancel();
    }
    _game?.removeListener(_gameChanged);
    _glide.dispose();
    _pulse.dispose();
    _breathe.dispose();
    _swayClock.dispose();
    _swaySeconds.dispose();
    _pos.dispose();
    super.dispose();
  }

  /// Width of the picture that does not fit the screen, in pixels.
  static double _rangeFor(Size size) =>
      math.max(0.0, size.height * _imageAspect - size.width);

  Alignment _alignmentFor(Size size) {
    final range = _rangeFor(size);
    return Alignment(range <= _minRange ? 0 : 2 * _pos.value - 1, 0);
  }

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

  // -- Yaga talks -------------------------------------------------------------

  /// After the apprentice's first line Baba Yaga gives the order of the step
  /// the kitchen is at (once on arrival).
  void _maybeOrder() {
    if (_stepShown || _bubbleOpen || _kitchen == null || _guide == null) {
      return;
    }
    _stepShown = true;
    _sayStep();
  }

  /// Says the current step, one short line. Nothing after the last order.
  void _sayStep() {
    final kc = _kitchen;
    final key = _guide?.textKey;
    if (kc == null || key == null) {
      _idle?.cancel();
      return;
    }
    _say('yaga', 'yaga', 'yaga_hut', kc.text(key));
    _resetIdle();
  }

  /// Waiting (no tap) for the configured seconds: she says the step again in
  /// other words.
  void _resetIdle() {
    _idle?.cancel();
    final kc = _kitchen;
    if (kc == null || _guide?.againKey == null) return;
    _idle = Timer(Duration(seconds: kc.guide.idleSec), () {
      if (!mounted) return;
      final key = _guide?.againKey;
      if (key == null) return;
      if (_zoom == null && !_askExit && !_cupboardOpen) {
        _say('yaga', 'yaga', 'yaga_hut', kc.text(key));
      }
      _resetIdle();
    });
  }

  void _say(String tag, String speaker, String anchorKey, String text) {
    setState(() {
      _talks.removeWhere((t) => t.tag == tag);
      _talks.add(_Talk(++_serial, tag, speaker, anchorKey, text));
    });
  }

  void _talkDone(int id) {
    if (!mounted) return;
    setState(() => _talks.removeWhere((t) => t.id == id));
  }

  // -- Sounds and the skeleton -------------------------------------------------

  void _later(Duration d, VoidCallback f) {
    late final Timer t;
    t = Timer(d, () {
      _timers.remove(t);
      if (mounted) f();
    });
    _timers.add(t);
  }

  /// A wrong choice: the skeleton pops up at a screen edge and giggles.
  void _skeletonPops({bool afterLaugh = false}) {
    final kc = _kitchen;
    if (kc == null) return;
    final t = kc.timings;
    _later(t.d(afterLaugh ? 'popAfterLaughMs' : 'popDelayMs'), () {
      final id = ++_serial;
      setState(() => _pops.add(id));
      final audio = _audio;
      final giggle = kc.sounds['giggle'];
      if (audio != null && giggle != null) {
        VoiceService.instance.speakFile(giggle, audio).ignore();
      }
    });
  }

  void _wrongLine(String? line) {
    _say('wrong', 'player', 'player', line ?? kMissingText);
    _skeletonPops();
  }

  void _playSound(String key) {
    final kc = _kitchen;
    final audio = _audio;
    final file = kc?.sounds[key];
    if (audio == null || file == null) return;
    AudioService.instance.playOnce('assets/audio/$file.mp3', audio).ignore();
  }

  // -- Gathering ----------------------------------------------------------------

  Offset _bookTarget(Size size) =>
      Offset(size.width - 8 - 22, MediaQuery.of(context).padding.top + 27);

  void _tapAt(Offset local) {
    final kc = _kitchen;
    final game = _game;
    if (kc == null || game == null || _cupboardOpen || _askExit) return;
    if (_zoom != null) return;
    final size = _lastSize;
    final map = PictureMap(size, _alignmentFor(size), kc.picture);
    final hit = pickHit(
        activeAreas(game, kc, placement: _placement), map.toPicture(local));
    if (hit == null) return;
    _resetIdle();
    switch (hit.kind) {
      case HitKind.herb:
        _tapHerb(hit.id);
      case HitKind.shelf:
        setState(() {
          _jarOrder = List.of(_placement?.cupboard ?? const <JarDef>[]);
          _cupboardOpen = true;
        });
      case HitKind.aloe:
        _tapAloe(map);
      case HitKind.jar:
        _tapSpot(hit.id, map);
      case HitKind.door:
        setState(() => _askExit = true);
    }
  }

  /// A jar spot or the bucket was tapped: the thing comes closer, then the
  /// rules answer.
  void _tapSpot(String hitId, PictureMap map) {
    final kc = _kitchen!;
    final placement = _placement;
    if (placement == null) return;
    if (hitId == kc.bucket.hitId) {
      final rect = map.rectToScreen(kc.bucket.rect);
      setState(() => _zoom = _ZoomReq(++_serial, rect, null, kc.rubbish.name,
          (h) => BucketThing(cfg: kc.bucket, height: h), kc.rubbish, hitId));
      return;
    }
    for (final spot in kc.jarSpots) {
      if (spot.hitId != hitId) continue;
      final item = placement.spotItems[spot.id];
      final def = item == null ? null : kc.jar('jar_$item');
      if (def == null) return;
      final rect = map.rectToScreen(spot.rect);
      setState(() => _zoom = _ZoomReq(++_serial, rect, item, def.name,
          (h) => JarSpotThing(spot: spot, item: item, height: h), def, hitId));
      return;
    }
  }

  /// The zoomed jar is close: the rules answer.
  Future<GatherResult> _resolveZoom(_ZoomReq z) async {
    final r = _game!.tapJar(z.def.id);
    if (r == GatherResult.wrong || r == GatherResult.wrongAgain) {
      setState(() => _tried.add(z.hitId));
      _wrongLine(z.def.line);
    }
    return r;
  }

  void _tapHerb(String id) {
    final kc = _kitchen!;
    final spot = kc.herb(id);
    if (spot == null) return;
    final r = _game!.tapBundle(id);
    if (r == GatherResult.ignored) return;
    setState(() => _motions.add(HerbMotion(++_serial, spot, spot.correct)));
    if (r == GatherResult.wrong || r == GatherResult.wrongAgain) {
      _wrongLine(spot.line);
    }
  }

  void _tapAloe(PictureMap map) {
    final kc = _kitchen!;
    if (_game!.tapAloe() != GatherResult.right) return;
    final rect = map.rectToScreen(kc.aloe.leafRect);
    _fly(rect.center, rect.size, kc.timings.d('flyMs'),
        Image.asset(IngredientImage.assetOf('aloe_leaf'), fit: BoxFit.contain));
  }

  void _fly(Offset from, Size size, Duration d, Widget child,
      {bool swing = false}) {
    setState(() =>
        _flights.add(_Flight(++_serial, from, size, child, d, swing: swing)));
  }

  GatherResult _tapJar(JarDef jar, Offset center, Size size) {
    _resetIdle();
    final r = _game!.tapJar(jar.id);
    if (r == GatherResult.right) {
      final box = _rootKey.currentContext?.findRenderObject() as RenderBox?;
      final local = box == null ? center : box.globalToLocal(center);
      _fly(local, size, _kitchen!.timings.d('jarFlyMs'),
          IngredientImage(jar.item, size: size.shortestSide * .7));
    } else if (r == GatherResult.wrong || r == GatherResult.wrongAgain) {
      _wrongLine(jar.line);
    }
    return r;
  }

  // -- The table ------------------------------------------------------------------

  void _wrongVessel(VesselDef v, VesselResult r) {
    final kc = _kitchen!;
    _resetIdle();
    _say('yaga', 'yaga', 'yaga_hut', kc.text('borscht'));
    _skeletonPops(afterLaugh: true);
  }

  void _base() {
    _idle?.cancel();
    _say('yaga', 'yaga', 'yaga_hut', _kitchen!.text('base'));
  }

  void _vial(Offset center, Size size) {
    final box = _rootKey.currentContext?.findRenderObject() as RenderBox?;
    final local = box == null ? center : box.globalToLocal(center);
    _fly(local, size, _kitchen!.timings.d('baseMs') ~/ 2,
        HerbVial(size: size.width));
  }

  // -- The door ---------------------------------------------------------------

  /// Yes: back to the crossroads; nothing is lost.
  void _leave() {
    final done = _game?.baseMade ?? false;
    _idle?.cancel();
    Navigator.of(context).pop(done ? HutExit.leftWithBase : HutExit.left);
  }

  // -- Baba Yaga ---------------------------------------------------------------

  /// The edge she stands at, chosen once per screen size so she covers as
  /// little as possible of what can be tapped.
  String _guideSideFor(Size size, YagaKitchenConfig kc, KitchenGame game) {
    // Wait for the jars: she must not be placed before they are known.
    if (_placement != null && _sideFor != size) {
      _sideFor = size;
      final map = PictureMap(size, const Alignment(0, 0), kc.picture);
      final hits = [
        // The door has its own button in the bar; she may stand before it.
        for (final a in activeAreas(game, kc, placement: _placement))
          if (a.kind != HitKind.door) map.rectToScreen(a.rect),
      ];
      _guideSide = chooseGuideSide(map, kc.guide, hits);
    }
    return _guideSide;
  }

  GuidePoseCfg _poseCfg(YagaKitchenConfig kc) =>
      _guide?.pose == GuidePose.herbs ? kc.guide.herbs : kc.guide.point;

  /// The bubble of Baba Yaga: beside her, its tail stops at her face.
  SpeakerAnchor _yagaAnchor(Size size, YagaKitchenConfig kc) {
    final layout = GuideLayout.compute(
        PictureMap(size, _alignmentFor(size), kc.picture),
        kc.guide,
        _poseCfg(kc),
        _guideSide);
    final c = layout.face.center;
    return SpeakerAnchor(
      onImage: false,
      x: c.dx / size.width,
      y: c.dy / size.height,
      side: _guideSide == 'left' ? 'right' : 'left',
      color: const Color(0xFFE5534B),
      faceW: layout.face.width / size.height,
      faceH: layout.face.height / size.height,
    );
  }

  // -- Build ------------------------------------------------------------------------

  Widget _tableLayer(Size size, double top) {
    final kc = _kitchen!;
    final game = _game!;
    return ValueListenableBuilder<double>(
      valueListenable: _pos,
      builder: (_, __, ___) {
        final map = PictureMap(size, _alignmentFor(size), kc.picture);
        final table = map.rectToScreen(kc.aloe.table);
        final groupW = math.min(420.0, size.width - 24);
        final limit = top + 8;
        final bottom =
            math.max(table.bottom + 12, math.min(size.height - 8, limit + 330));
        final centerX = table.center.dx
            .clamp(groupW / 2 + 12, size.width - groupW / 2 - 12);
        return Positioned(
          left: centerX - groupW / 2,
          width: groupW,
          top: limit,
          height: math.max(60.0, bottom - limit),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: groupW,
                child: KitchenTable(
                  game: game,
                  cfg: kc,
                  width: groupW,
                  onStroke: () => _playSound('chop'),
                  onWrongVessel: _wrongVessel,
                  onBase: _base,
                  onVial: _vial,
                  onTock: () => _playSound('tock'),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The parts of the picture that are tapped, in screen pixels, so that
  /// bubbles stay off them when they can.
  List<Rect> _avoid(Size size) {
    final kc = _kitchen;
    final game = _game;
    if (kc == null || game == null) return const [];
    final map = PictureMap(size, _alignmentFor(size), kc.picture);
    return [
      for (final a in activeAreas(game, kc, placement: _placement))
        map.rectToScreen(a.rect).inflate(4),
      // The board and the vessels on the table.
      if (game.stage == KitchenStage.chopping ||
          game.stage == KitchenStage.vessels)
        _tableRect(size, map),
    ];
  }

  /// Where the board and the vessels are (the bottom of the table area).
  Rect _tableRect(Size size, PictureMap map) {
    final top = MediaQuery.of(context).padding.top + TopBar.barHeight;
    final table = map.rectToScreen(_kitchen!.aloe.table);
    final groupW = math.min(420.0, size.width - 24);
    final limit = top + 8;
    final bottom =
        math.max(table.bottom + 12, math.min(size.height - 8, limit + 330));
    final centerX =
        table.center.dx.clamp(groupW / 2 + 12, size.width - groupW / 2 - 12);
    return Rect.fromLTRB(centerX - groupW / 2, math.max(limit, bottom - 330),
        centerX + groupW / 2, bottom);
  }

  @override
  Widget build(BuildContext context) {
    final cfg = _config;
    final kc = _kitchen;
    final game = _game;
    final kitchenOn = kc != null && game != null;
    final topInset = MediaQuery.of(context).padding.top + TopBar.barHeight;
    return Scaffold(
      backgroundColor: const Color(0xFF0B0907),
      body: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        _lastSize = size;
        final range = _rangeFor(size);
        if (cfg != null && !_started) {
          WidgetsBinding.instance
              .addPostFrameCallback((_) => _begin(cfg, range));
        }
        final book = _bookTarget(size);
        return Stack(key: _rootKey, fit: StackFit.expand, children: [
          const ColoredBox(color: Color(0xFF0B0907)),
          if (cfg != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _tapAt(d.localPosition),
              onHorizontalDragStart: _dragStart,
              onHorizontalDragUpdate: (d) => _dragUpdate(d, range),
              child: ValueListenableBuilder<double>(
                valueListenable: _pos,
                builder: (_, pos, __) {
                  // Cover fills the height; the alignment is the view.
                  final a = Alignment(range <= _minRange ? 0 : 2 * pos - 1, 0);
                  final map =
                      kitchenOn ? PictureMap(size, a, kc.picture) : null;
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
                    if (map != null) ..._pictureLayers(map, cfg, kc!, game!),
                    // Same alignment: the effects stay glued to the picture.
                    HutInsideEffects(
                      config: cfg.hut,
                      alignment: a,
                      imageAspect: _imageAspect,
                    ),
                    if (map != null)
                      HutLife(map: map, cfg: kc!, random: _random),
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
          if (cfg != null && kitchenOn) _guideFigure(size, kc, game),
          if (cfg != null && kitchenOn) _tableLayer(size, topInset),
          if (cfg != null && kitchenOn && _cupboardOpen)
            YagaCupboard(
              key: const Key('cupboard'),
              jars: _jarOrder,
              game: game,
              timings: kc.timings,
              onTapJar: _tapJar,
              onClose: () {
                if (mounted) setState(() => _cupboardOpen = false);
              },
            ),
          for (final f in _flights)
            FlyToBook(
              key: ValueKey('flight_${f.id}'),
              from: f.from,
              to: book,
              size: f.size,
              duration: f.duration,
              swing: f.swing,
              onDone: () {
                if (mounted) {
                  setState(() => _flights.removeWhere((e) => e.id == f.id));
                }
              },
              child: f.child,
            ),
          if (kitchenOn)
            for (final id in _pops)
              SkeletonPop(
                key: ValueKey('pop_$id'),
                image: kc.popImage,
                heightFraction: kc.popHeight,
                duration: kc.timings.d('popMs'),
                fromLeft: id.isEven,
                onDone: () {
                  if (mounted) setState(() => _pops.remove(id));
                },
              ),
          if (cfg != null && (_bubbleOpen || _talks.isNotEmpty))
            ValueListenableBuilder<double>(
                valueListenable: _pos,
                builder: (_, __, ___) => BubbleStage(
                      avoid: _avoid,
                      entries: [
                        if (_bubbleOpen)
                          BubbleEntry(
                            id: 1,
                            speaker: 'player',
                            lineKey: 'road_apprentice_inside',
                            text: YagaRoadTexts.resolve('apprentice_inside',
                                config: cfg),
                            anchor: StoryData.instance.speaker('player'),
                            onDone: () {
                              if (!mounted) return;
                              setState(() => _bubbleOpen = false);
                              _maybeOrder();
                            },
                          ),
                        for (final t in _talks)
                          BubbleEntry(
                            id: t.id,
                            speaker: t.speaker,
                            text: t.text,
                            anchor: t.speaker == 'yaga' && kitchenOn
                                ? _yagaAnchor(size, kc)
                                : StoryData.instance.speaker(t.anchorKey),
                            onDone: () => _talkDone(t.id),
                          ),
                      ],
                    )),
          if (kitchenOn && _zoom != null)
            JarZoom(
              key: ValueKey('zoom_${_zoom!.id}'),
              from: _zoom!.rect,
              name: _zoom!.name,
              item: _zoom!.item,
              thing: _zoom!.thing,
              growMs: kc.timings.ms('zoomMs'),
              holdMs: kc.timings.ms('zoomHoldMs'),
              resolve: () => _resolveZoom(_zoom!),
              onRight: (center, zoomSize) => _fly(
                  center,
                  zoomSize,
                  kc.timings.d('jarFlyMs'),
                  IngredientImage(_zoom!.item ?? '',
                      size: zoomSize.shortestSide * .7)),
              onDone: () {
                if (mounted) setState(() => _zoom = null);
              },
            ),
          if (kitchenOn) _ingredientList(size, kc, game),
          if (kitchenOn) _progressChip(kc, game),
          if (kitchenOn && _askExit)
            ExitQuestion(
              question: kc.text('exit_question'),
              confirm: kc.text('exit_yes'),
              cancel: kc.text('exit_stay'),
              onConfirm: _leave,
              onCancel: () => setState(() => _askExit = false),
            ),
          // The door in the picture is easy to miss: the same exit button
          // as in the Wizard's lab is always in the bar.
          TopBar(
            bookButton: const BookButton(),
            exitButton:
                ExitDoorButton(onTap: () => setState(() => _askExit = true)),
          ),
        ]);
      }),
    );
  }

  /// Baba Yaga near an edge, with her bubble tail at her face.
  Widget _guideFigure(Size size, YagaKitchenConfig kc, KitchenGame game) {
    final side = _guideSideFor(size, kc, game);
    final pose = _poseCfg(kc);
    return ValueListenableBuilder<double>(
      valueListenable: _pos,
      builder: (_, __, ___) => _guideAt(size, kc, side, pose),
    );
  }

  Widget _guideAt(
      Size size, YagaKitchenConfig kc, String side, GuidePoseCfg pose) {
    final layout = GuideLayout.compute(
        PictureMap(size, _alignmentFor(size), kc.picture),
        kc.guide,
        pose,
        side);
    return YagaGuideFigure(
      key: YagaGuideFigure.figureKey,
      layout: layout,
      pose: pose,
      poseKey: _guide?.pose.name ?? 'point',
      side: side,
      speaking: _talks.any((t) => t.speaker == 'yaga'),
      breath: _breathe,
    );
  }

  /// `Herbal base n/6` under the top bar while the herbs are gathered.
  Widget _progressChip(YagaKitchenConfig kc, KitchenGame game) {
    return AnimatedBuilder(
      animation: game,
      builder: (_, __) => ProgressChip(
        label: kc.text('chip_label'),
        found: game.gathered.length,
        total: kc.required.length,
        visible: game.stage == KitchenStage.gathering,
      ),
    );
  }

  /// The six ingredients, grey until found. On a wide screen in the empty
  /// middle of the top bar; on a narrow one in a thin row under it.
  Widget _ingredientList(Size size, YagaKitchenConfig kc, KitchenGame game) {
    final narrow = size.width < 560;
    final safeTop = MediaQuery.of(context).padding.top;
    final iconSize = narrow ? 26.0 : 32.0;
    return Positioned(
      left: 0,
      right: 0,
      top: narrow
          ? safeTop +
              TopBar.barHeight +
              // Keep clear of the progress chip while herbs are gathered.
              (game.stage == KitchenStage.gathering
                  ? ProgressChip.height + 8
                  : 0)
          : safeTop + (TopBar.barHeight - iconSize) / 2,
      child: Center(
        child: IngredientList(
          items: kc.guide.list,
          found: game.has,
          size: iconSize,
          icon: (id, sz) => IngredientImage(id, size: sz),
        ),
      ),
    );
  }

  /// Everything the kitchen puts on the picture: glows, the aloe, gaps where
  /// bundles were taken, and the bundles that sway or fly.
  List<Widget> _pictureLayers(PictureMap map, YagaRoadConfig cfg,
      YagaKitchenConfig kc, KitchenGame game) {
    final asset = cfg.hut.backdrop;
    final gathering = game.stage == KitchenStage.gathering;
    final inMotion = {for (final m in _motions) m.spot.id};
    final swaying = {
      for (final m in _motions)
        if (!m.correct) m.spot.id,
    };
    // Dark patches only where the picture's own bundle left its string.
    final gaps = <Rect>[
      for (final h in kc.herbs)
        if (h.drawn == null &&
            ((h.correct && game.has(h.item)) || swaying.contains(h.id)))
          h.rect,
    ];
    // The place of the current step glows softly; the door when the base is
    // made.
    final glowRects = <Rect>[
      if (gathering)
        for (final r in _guide?.glowRects() ?? const <Rect>[])
          map.rectToScreen(r),
    ];
    final book = _bookTarget(map.screen);
    final placement = _placement;
    final stillSway = SwayCfg(kc.sway.minSec, kc.sway.maxSec, 0);
    return [
      if (gathering && !game.has(kc.aloe.item))
        Positioned.fromRect(
          rect: map.rectToScreen(kc.aloe.leafRect),
          child: IgnorePointer(
            child: Image.asset(IngredientImage.assetOf('aloe_leaf'),
                key: const Key('aloe_leaf'), fit: BoxFit.contain),
          ),
        ),
      HerbGaps(map: map, rects: gaps),
      // Bundles that can be picked sway on their strings; the code-drawn ones
      // are always there (still once nothing can be picked).
      for (final h in kc.herbs)
        if (!inMotion.contains(h.id) &&
            !(h.correct && game.has(h.item)) &&
            (gathering || h.drawn != null))
          SwayingBundle(
            key: ValueKey('sway_${h.id}'),
            map: map,
            spot: h,
            asset: asset,
            clock: _swaySeconds,
            sway: gathering ? kc.sway : stillSway,
          ),
      if (placement != null)
        JarSpotsLayer(
          map: map,
          cfg: kc,
          items: placement.spotItems,
          taken: game.has,
          tried: gathering
              ? _tried
              : {
                  for (final sp in kc.jarSpots) sp.hitId,
                  kc.bucket.hitId,
                },
          breath: _pulse,
        ),
      if (glowRects.isNotEmpty)
        IgnorePointer(
          child: CustomPaint(
            key: const Key('step_glow'),
            size: Size.infinite,
            painter: _ShelfGlowPainter(glowRects, _pulse),
          ),
        ),
      if (game.baseMade)
        Positioned.fromRect(
          key: const Key('door_glow'),
          rect: map.rectToScreen(kc.door),
          child: IgnorePointer(
            child: CustomPaint(
                painter: _ShelfGlowPainter(
                    [Offset.zero & map.rectToScreen(kc.door).size], _pulse)),
          ),
        ),
      for (final m in _motions)
        HerbMotionView(
          key: ValueKey('motion_${m.serial}'),
          motion: m,
          map: map,
          asset: asset,
          bookTarget: book,
          timings: kc.timings,
          onDone: () {
            if (mounted) setState(() => _motions.remove(m));
          },
        ),
    ];
  }
}

/// A faint warm pulse on what can be tapped in the picture.
class _ShelfGlowPainter extends CustomPainter {
  _ShelfGlowPainter(this.rects, this.pulse) : super(repaint: pulse);
  final List<Rect> rects;
  final Animation<double> pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final a = 0.10 + 0.14 * Curves.easeInOut.transform(pulse.value);
    final paint = Paint()
      ..color = Color.fromRGBO(255, 200, 110, a)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    for (final r in rects) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(r.inflate(4), const Radius.circular(10)),
          paint);
    }
  }

  @override
  bool shouldRepaint(_ShelfGlowPainter old) =>
      old.rects.length != rects.length ||
      old.rects.toString() != rects.toString();
}
