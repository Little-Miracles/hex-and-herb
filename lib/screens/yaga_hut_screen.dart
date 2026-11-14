import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart' hide Text;

import '../data/play_clear_config.dart';
import '../data/story_data.dart';
import '../data/yaga_kitchen_config.dart';
import '../data/yaga_road_config.dart';
import '../data/yaga_road_texts.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/hunt_zones.dart';
import '../game/hut_exit.dart';
import '../game/hut_guide_layout.dart';
import '../game/hut_hit.dart' show PictureMap;
import '../game/hut_steps.dart';
import '../game/kitchen_store.dart';
import '../widgets/book_button.dart';
import '../widgets/book_overlay.dart';
import '../widgets/exit_question.dart';
import '../widgets/fly_to_book.dart';
import '../widgets/herb_motion.dart' show HerbGaps;
import '../widgets/hut_inside_effects.dart';
import '../widgets/hut_life.dart';
import '../widgets/hut_spots.dart' show SwayingBundle;
import '../widgets/ingredient_image.dart';
import '../widgets/play/cat_eyes.dart';
import '../widgets/play/herb_cutout.dart';
import '../widgets/play/herbarium_page.dart' show kHerbariumHerbs;
import '../widgets/play/idle_hint_layer.dart';
import '../widgets/play/item_strip.dart';
import '../widgets/play/mortar_panel.dart';
import '../widgets/play/play_hud.dart';
import '../widgets/play/pulse_glow.dart';
import '../widgets/story_bubble.dart';
import '../widgets/top_bar.dart';
import '../widgets/tr_text.dart';
import '../widgets/yaga_guide_figure.dart';

/// The inside of Baba Yaga's hut: a wide picture covering the screen with fire,
/// steam and lantern glow drawn in code. The apprentice finds the three herbs
/// (thyme, marjoram, rosemary) among seven swaying bundles under the ceiling;
/// the black cat's eyes tell which one is right. Baba Yaga stands in the hut
/// and answers the wrong bundles. The door (left) asks "Back to the
/// crossroads?"; nothing else navigates by itself.
class YagaHutScreen extends StatefulWidget {
  const YagaHutScreen({
    super.key,
    @visibleForTesting this.config,
    @visibleForTesting this.kitchen,
    @visibleForTesting this.steps,
    @visibleForTesting this.random,
    @visibleForTesting this.play,
    @visibleForTesting this.onSound,
  });

  /// Tests pass the config so nothing is read from the asset bundle.
  final YagaRoadConfig? config;

  /// Tests pass the kitchen data and the rules (with their own ledger).
  final YagaKitchenConfig? kitchen;
  final HutSteps? steps;
  final math.Random? random;

  /// Tests pass the shared play rules.
  final PlayClearConfig? play;

  /// Tests hear which sound key was asked for (only while the sound is on).
  final void Function(String key)? onSound;

  @override
  State<YagaHutScreen> createState() => _YagaHutScreenState();
}

/// A thing flying to its place.
class _Flight {
  _Flight(this.id, this.herb, this.from, this.to, this.size, this.child,
      this.duration);
  final int id;

  /// The herb that lands in its strip slot.
  final String herb;
  final Offset from;
  final Offset to;
  final Size size;
  final Widget child;
  final Duration duration;
}

/// A bubble that is not the first apprentice line.
class _Talk {
  _Talk(this.id, this.tag, this.speaker, this.anchorKey, this.text,
      {this.autoCloseMs, this.showClose = true, this.onClosed});
  final int id;

  /// Runs when the bubble is over (last page dismissed, timed out or closed).
  final VoidCallback? onClosed;

  /// Bubbles with the same tag replace each other.
  final String tag;
  final String speaker;
  final String anchorKey;
  final String text;
  final int? autoCloseMs;
  final bool showClose;
}

class _YagaHutScreenState extends State<YagaHutScreen>
    with TickerProviderStateMixin {
  // yaga_hut_inside.webp is 1536 x 719.
  static const double _imageAspect = 1536 / 719;

  /// Below this many pixels of hidden picture there is nothing to look at.
  static const double _minRange = 8;

  late final AnimationController _glide;
  late final AnimationController _breathe; // Baba Yaga breathes, slowly
  late final AnimationController _swayClock; // seconds for the swaying bundles
  late final AnimationController _pulseClock; // one clock for every glow
  AnimationController? _mortarGlide; // the camera glides to the table
  bool _mortarBegun = false;

  /// The done flow of this visit: 0 none, 1 herbs pour, 2 the pouch flies.
  int _pouchStage = 0;
  bool _doneSaid = false;
  HutStep? _prevStep;
  final ValueNotifier<double> _swaySeconds = ValueNotifier<double>(0);
  late final math.Random _random = widget.random ?? math.Random();
  final GlobalKey _rootKey = GlobalKey();
  final Map<String, GlobalKey> _slotKeys = {
    for (final id in kHerbariumHerbs) id: GlobalKey(),
  };
  YagaRoadConfig? _config;
  YagaKitchenConfig? _kitchen;
  PlayClearConfig _play = PlayClearConfig.lastGood ?? const PlayClearConfig();
  HutSteps? _steps;
  AudioState? _audio;
  String _guideSide = 'left';
  Size? _sideFor;
  bool _bubbleOpen = true;
  bool _askExit = false;

  /// Where the view is: 0 = left edge of the picture, 1 = right edge.
  final ValueNotifier<double> _pos = ValueNotifier<double>(0.5);
  bool _started = false;
  bool _hintOn = false;
  Timer? _hintTimer;
  Size _lastSize = const Size(1280, 800);

  int _serial = 0;
  final List<_Flight> _flights = [];
  final List<_Talk> _talks = [];

  /// Herbs that were found and are still flying to their slot.
  final Set<String> _flying = <String>{};

  /// The zone the mouse is over, and the zone a touch reaction shows.
  String? _hoverZone;
  String? _lookZone;

  /// Touch: the right bundle that was tapped once and waits for a second tap.
  String? _armedZone;

  /// The hunt starts after the intro (or at once when it was seen before).
  bool _huntStarted = false;

  /// The intro bubble is over and the hunt starts when the book closes.
  bool _startWhenBookCloses = false;
  bool _flowBegun = false;

  @override
  void initState() {
    super.initState();
    _glide = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 4000));
    _breathe = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 4000))
      ..repeat(reverse: true);
    _swayClock =
        AnimationController(vsync: this, duration: const Duration(hours: 1))
          ..addListener(() => _swaySeconds.value =
              _swayClock.value * _swayClock.duration!.inMilliseconds / 1000)
          ..forward();
    _pulseClock = makePulseClock(this);
    _config = widget.config ?? YagaRoadConfig.lastGood;
    _kitchen = widget.kitchen ?? YagaKitchenConfig.lastGood;
    _steps = widget.steps;
    if (widget.play != null) _play = widget.play!;
    _steps?.addListener(_stepsChanged);
    BookOverlay.isOpenNotifier.addListener(_bookChanged);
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
      final play = widget.play ?? await PlayClearConfig.load();
      if (mounted && play != null) setState(() => _play = play);
    } catch (_) {
      // The defaults stay; a missing text shows the author marker.
    }
    try {
      final kc = _kitchen ?? await YagaKitchenConfig.load();
      final steps = _steps ?? await KitchenStore.instance.open(kc);
      if (!mounted) return;
      if (_steps == null) steps.addListener(_stepsChanged);
      setState(() {
        _kitchen = kc;
        _steps = steps;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _beginFlow());
    } catch (_) {
      // Without the kitchen data the hut is only a room to look at.
    }
  }

  /// Entry: the first time Baba Yaga tells what to look for, then the book
  /// opens on the Herbarium page; after that the hunt starts at once.
  void _beginFlow() {
    final steps = _steps;
    final kc = _kitchen;
    if (!mounted || _flowBegun || steps == null || kc == null) return;
    _flowBegun = true;
    _prevStep = steps.step;
    if (steps.step != HutStep.herbHunt || steps.introSeen) {
      _huntStarted = true;
      _beginMortar();
      // A hut that was left done without its reward is paid now.
      if (steps.step == HutStep.done) steps.payDoneRewards();
      return;
    }
    _say('intro', 'yaga', 'yaga_hut', kc.text('hut_intro'),
        onClosed: _introClosed);
  }

  void _introClosed() {
    if (!mounted || _huntStarted) return;
    // A flag, not the result of open(): an open book still lets the hunt
    // start on its next close.
    _startWhenBookCloses = true;
    BookOverlay.open(context, initialTab: BookTab.herbarium, findThem: true)
        .ignore();
  }

  void _bookChanged() {
    if (BookOverlay.isOpen || !_startWhenBookCloses) return;
    _startWhenBookCloses = false;
    _startHunt();
  }

  void _startHunt() {
    if (!mounted || _huntStarted) return;
    setState(() => _huntStarted = true);
    _steps?.markIntroSeen();
  }

  /// The strip opens the Herbarium page; the hunt stays as it is.
  void _openHerbarium() {
    BookOverlay.open(context, initialTab: BookTab.herbarium).ignore();
  }

  void _stepsChanged() {
    if (!mounted) return;
    setState(() {
      // The reactions of the hunt end with the hunt.
      if (_steps?.step != HutStep.herbHunt) {
        _armedZone = null;
        _lookZone = null;
        _hoverZone = null;
      }
    });
    _beginMortar();
    _watchDone();
  }

  /// The third herb is found: the camera glides to the table, the mortar
  /// opens and Baba Yaga says how to grind. Once per visit.
  void _beginMortar() {
    final steps = _steps;
    final kc = _kitchen;
    if (!mounted || _mortarBegun || steps == null || kc == null) return;
    if (steps.step != HutStep.mortar) return;
    _mortarBegun = true;
    _glideToTable(kc);
    _say('mortar', 'yaga', 'yaga_hut', kc.text('mortar_start'));
  }

  void _glideToTable(YagaKitchenConfig kc) {
    // The player does not need the first look-around any more.
    _started = true;
    _glide.stop();
    _hintTimer?.cancel();
    final from = _pos.value, to = kc.hunt.tableViewX;
    _mortarGlide?.dispose();
    final c = AnimationController(
        vsync: this, duration: Duration(milliseconds: kc.hunt.mortarGlideMs));
    final curve = CurvedAnimation(parent: c, curve: Curves.easeInOut);
    c.addListener(() => _pos.value = from + (to - from) * curve.value);
    _mortarGlide = c;
    c.forward();
    if (_hintOn) setState(() => _hintOn = false);
  }

  /// The last grind step: the herbs pour into the pouch, which flies off.
  void _watchDone() {
    final steps = _steps;
    if (!mounted || steps == null || !_flowBegun) return;
    final was = _prevStep;
    _prevStep = steps.step;
    if (was == HutStep.mortar && steps.step == HutStep.done && !_doneSaid) {
      setState(() => _pouchStage = 1);
    }
  }

  Offset _spin(Size size) {
    final box = MortarPanel.mortarRect(size);
    return Offset(box.center.dx, box.top + box.height * MortarPanel.cavityY);
  }

  Offset _bookCenter(Size size) => Offset(size.width - 8 - 22,
      MediaQuery.of(context).padding.top + TopBar.barHeight / 2);

  Offset _pouchSpot(Rect box) =>
      Offset(box.right + box.width * 0.12, box.bottom - box.height * 0.18);

  void _pouchLanded() {
    if (!mounted) return;
    setState(() => _pouchStage = 0);
    _sayDone();
  }

  /// Baba Yaga gives the herbs: her bubble starts, ginger, turmeric and aloe
  /// fly to the book and are paid (once; the rules keep the count).
  void _sayDone() {
    final kc = _kitchen;
    final steps = _steps;
    if (!mounted || _doneSaid || kc == null || steps == null) return;
    _doneSaid = true;
    _say('done', 'yaga', 'yaga_hut', kc.text('done_bubble'));
    final alreadyPaid = steps.rewardsGiven;
    steps.payDoneRewards();
    if (alreadyPaid) return;
    final box = MortarPanel.mortarRect(_lastSize);
    final book = _bookCenter(_lastSize);
    var i = 0;
    for (final item in kc.hunt.doneItems) {
      final pic = item == 'aloe' ? 'aloe_gel' : item;
      final from =
          box.center + Offset((i - 1) * box.width * 0.2, -box.height * 0.2);
      setState(() => _flights.add(_Flight(
          ++_serial,
          '',
          from,
          book,
          const Size(56, 56),
          IngredientImage(pic, size: 56),
          Duration(milliseconds: 900 + 150 * i))));
      i++;
    }
  }

  /// One grind step from the panel (a circle or a tap).
  void _grindStep() {
    final steps = _steps;
    if (steps == null || steps.step != HutStep.mortar) return;
    _playSound('grind');
    steps.grind();
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    BookOverlay.isOpenNotifier.removeListener(_bookChanged);
    _steps?.removeListener(_stepsChanged);
    _glide.dispose();
    _breathe.dispose();
    _swayClock.dispose();
    _pulseClock.dispose();
    _mortarGlide?.dispose();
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

  PictureMap _mapFor(Size size, YagaKitchenConfig kc) =>
      PictureMap(size, _alignmentFor(size), kc.picture);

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

  // -- Talking and sounds -----------------------------------------------------

  void _say(String tag, String speaker, String anchorKey, String text,
      {int? autoCloseMs, bool showClose = true, VoidCallback? onClosed}) {
    setState(() {
      _talks.removeWhere((t) => t.tag == tag);
      _talks.add(_Talk(++_serial, tag, speaker, anchorKey, text,
          autoCloseMs: autoCloseMs, showClose: showClose, onClosed: onClosed));
    });
  }

  void _talkDone(int id) {
    if (!mounted) return;
    final closed = _talks.where((t) => t.id == id).toList();
    setState(() => _talks.removeWhere((t) => t.id == id));
    for (final t in closed) {
      t.onClosed?.call();
    }
  }

  void _playSound(String key) {
    final kc = _kitchen;
    final audio = _audio;
    final file = kc?.sounds[key];
    if (audio == null || file == null || !audio.isSoundOn) return;
    widget.onSound?.call(key);
    AudioService.instance.playOnce('assets/audio/$file.mp3', audio).ignore();
  }

  // -- The hunt ---------------------------------------------------------------

  HuntZones _zones(YagaKitchenConfig kc) =>
      HuntZones(kc.hunt.zones, minHitPx: kc.hunt.minHitPx);

  bool _hunting() => _steps?.step == HutStep.herbHunt && _huntStarted;

  /// Mouse: the cat reacts while the pointer is over a bundle.
  void _hoverAt(Offset local) {
    final kc = _kitchen;
    final steps = _steps;
    if (kc == null || steps == null) return;
    final zone =
        _hunting() ? _zones(kc).pick(local, _mapFor(_lastSize, kc)) : null;
    if (zone?.id == _hoverZone) return;
    setState(() => _hoverZone = zone?.id);
    if (zone != null && zone.right && !steps.found.contains(zone.id)) {
      _playSound('purr');
    }
  }

  void _hoverEnd() {
    if (_hoverZone != null) setState(() => _hoverZone = null);
  }

  void _tapAt(Offset local, PointerDeviceKind kind) {
    final kc = _kitchen;
    final steps = _steps;
    if (kc == null || steps == null || _askExit) return;
    final map = _mapFor(_lastSize, kc);
    final zone = _hunting() ? _zones(kc).pick(local, map) : null;
    if (zone != null) {
      _tapZone(zone, map, kc, steps, kind != PointerDeviceKind.mouse);
      return;
    }
    if (_armedZone != null || _lookZone != null) {
      setState(() {
        _armedZone = null;
        _lookZone = null;
      });
    }
    if (kc.door.contains(map.toPicture(local))) {
      setState(() => _askExit = true);
    }
  }

  void _tapZone(HuntZone zone, PictureMap map, YagaKitchenConfig kc,
      HutSteps steps, bool touch) {
    if (zone.right) {
      if (steps.found.contains(zone.id)) return; // found, maybe still flying
      if (touch && _armedZone != zone.id) {
        // First touch: only the cat answers, a second tap counts.
        setState(() {
          _armedZone = zone.id;
          _lookZone = zone.id;
        });
        _playSound('purr');
        return;
      }
      _armedZone = null;
      _lookZone = null;
      if (steps.tapBundle(zone.id) == BundleTap.found) _onFound(zone, map, kc);
      return;
    }
    // A decoy counts at once: the answer of Baba Yaga and the point.
    setState(() {
      _armedZone = null;
      _lookZone = touch ? zone.id : null;
    });
    final r = steps.tapBundle(zone.id);
    if (r == BundleTap.decoyFirst || r == BundleTap.decoyAgain) {
      _say('decoy', 'yaga', 'yaga_hut', kc.text('decoy_${zone.id}'),
          autoCloseMs: kc.hunt.decoyBubbleMs, showClose: false);
    }
  }

  /// A right bundle was found: chime, and the picture flies to its slot.
  void _onFound(HuntZone zone, PictureMap map, YagaKitchenConfig kc) {
    _playSound('chime');
    final rect = map.rectToScreen(zone.rect);
    final to = _slotCenter(zone.id) ??
        Offset(_lastSize.width / 2,
            MediaQuery.of(context).padding.top + TopBar.barHeight + 60);
    final name = kc.text('herbarium_name_${zone.id}');
    final backdrop = _config?.hut.backdrop;
    setState(() {
      _flying.add(zone.id);
      _flights.add(_Flight(
        ++_serial,
        zone.id,
        rect.center,
        to,
        rect.size,
        backdrop == null
            ? const SizedBox.shrink()
            : HerbCutout(
                imagePath: backdrop,
                source: zone.rect,
                name: name,
                width: rect.width,
                height: rect.height),
        Duration(milliseconds: kc.hunt.flyToSlotMs),
      ));
    });
  }

  /// Centre of a strip slot in the coordinates of the screen stack.
  Offset? _slotCenter(String herb) {
    final root = _rootKey.currentContext?.findRenderObject();
    final slot = _slotKeys[herb]?.currentContext?.findRenderObject();
    if (root is! RenderBox || slot is! RenderBox) return null;
    if (!slot.hasSize || !slot.attached) return null;
    return root
        .globalToLocal(slot.localToGlobal(slot.size.center(Offset.zero)));
  }

  void _flightDone(_Flight f) {
    if (!mounted) return;
    setState(() {
      _flights.removeWhere((e) => e.id == f.id);
      _flying.remove(f.herb);
    });
  }

  CatEyesState _catState(HutSteps steps) {
    final id = _hoverZone ?? _lookZone;
    final zone = id == null ? null : _kitchen?.hunt.zone(id);
    if (zone == null || !_hunting()) return CatEyesState.normal;
    if (!zone.right) return CatEyesState.wary;
    return steps.found.contains(zone.id)
        ? CatEyesState.normal
        : CatEyesState.pleased;
  }

  /// The cat looks away from the bundle the pointer is on.
  double _awayDir(YagaKitchenConfig kc) {
    final id = _hoverZone ?? _lookZone;
    final zone = id == null ? null : kc.hunt.zone(id);
    if (zone == null) return 1;
    return kc.hunt.catEyes.x >= zone.rect.center.dx ? 1 : -1;
  }

  // -- The idle hint ------------------------------------------------------------

  /// What the hand points at: the next right bundle, then the door.
  Rect? _idleTarget(Size size, YagaKitchenConfig? kc, HutSteps? steps) {
    if (kc == null || steps == null) return null;
    final map = _mapFor(size, kc);
    switch (steps.step) {
      case HutStep.herbHunt:
        if (!_huntStarted) return null;
        final zones = _zones(kc);
        for (final z in kc.hunt.zones) {
          if (z.right && !steps.found.contains(z.id)) {
            return zones.enlarged(z, map);
          }
        }
        return null;
      case HutStep.mortar:
        return MortarPanel.mortarRect(size);
      case HutStep.done:
        return map.rectToScreen(kc.door);
    }
  }

  void _idleSpeak() {
    final kc = _kitchen;
    final steps = _steps;
    if (kc == null || steps == null || _askExit) return;
    if (steps.step == HutStep.herbHunt && !_huntStarted) return;
    _say('idle', 'yaga', 'yaga_hut', kc.text('idle_${steps.step.name}'));
  }

  // -- The door ---------------------------------------------------------------

  /// Yes: back to the crossroads; nothing is lost.
  void _leave() {
    final steps = _steps;
    steps?.payDoneRewards();
    final done = steps?.step == HutStep.done;
    Navigator.of(context).pop(done ? HutExit.leftWithBase : HutExit.left);
  }

  // -- Baba Yaga ---------------------------------------------------------------

  /// The edge she stands at, chosen once per screen size so she covers as
  /// little as possible of the bundles.
  String _guideSideFor(Size size, YagaKitchenConfig kc) {
    if (_sideFor != size) {
      _sideFor = size;
      final map = PictureMap(size, const Alignment(0, 0), kc.picture);
      _guideSide = chooseGuideSide(map, kc.guide,
          [for (final z in kc.hunt.zones) map.rectToScreen(z.rect)],
          door: map.rectToScreen(kc.door));
    }
    return _guideSide;
  }

  GuidePoseCfg _poseCfg(YagaKitchenConfig kc) =>
      _steps?.step == HutStep.mortar ? kc.guide.herbs : kc.guide.point;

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

  /// The parts of the picture that are tapped, in screen pixels, so that
  /// bubbles stay off them when they can.
  List<Rect> _avoid(Size size) {
    final kc = _kitchen;
    if (kc == null) return const [];
    final map = _mapFor(size, kc);
    return [
      if (_hunting())
        for (final z in kc.hunt.zones) map.rectToScreen(z.rect).inflate(4),
      // The mortar is what the player works on: bubbles keep off it.
      if (_steps?.mortarOpen ?? false) MortarPanel.mortarRect(size).inflate(8),
    ];
  }

  String _goalText(YagaKitchenConfig kc, HutSteps steps) {
    switch (steps.step) {
      case HutStep.herbHunt:
        return kc.text('goal_herbHunt');
      case HutStep.mortar:
        return kc.text('goal_mortar');
      case HutStep.done:
        return _play.text('goal_done');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = _config;
    final kc = _kitchen;
    final steps = _steps;
    final kitchenOn = kc != null && steps != null;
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
        final content = Stack(key: _rootKey, fit: StackFit.expand, children: [
          const ColoredBox(color: Color(0xFF0B0907)),
          if (cfg != null)
            MouseRegion(
              onHover: (e) => _hoverAt(e.localPosition),
              onExit: (_) => _hoverEnd(),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) => _tapAt(d.localPosition, d.kind),
                onHorizontalDragStart: _dragStart,
                onHorizontalDragUpdate: (d) => _dragUpdate(d, range),
                child: ValueListenableBuilder<double>(
                  valueListenable: _pos,
                  builder: (_, pos, __) {
                    // Cover fills the height; the alignment is the view.
                    final a =
                        Alignment(range <= _minRange ? 0 : 2 * pos - 1, 0);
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
                      if (map != null) ..._pictureLayers(map, cfg, kc!, steps!),
                      // Same alignment: the effects stay glued to the picture.
                      HutInsideEffects(
                        config: cfg.hut,
                        alignment: a,
                        imageAspect: _imageAspect,
                      ),
                      if (map != null)
                        HutLife(map: map, cfg: kc!, random: _random),
                      if (map != null && steps!.step == HutStep.done)
                        _doorPulse(map.rectToScreen(kc!.door)),
                      if (map != null)
                        CatEyes(
                          key: const Key('hut_cat_eyes'),
                          map: map,
                          cfg: kc!.hunt.catEyes,
                          state: _catState(steps!),
                          awayDir: _awayDir(kc),
                        ),
                    ]);
                  },
                ),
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
          if (cfg != null && kitchenOn) _guideFigure(size, kc, steps),
          if (kitchenOn && (steps.mortarOpen || _pouchStage != 0))
            Positioned.fill(
              child: MortarPanel(
                progress: steps.grindSteps,
                cfg: kc.hunt,
                pulseClock: _pulseClock,
                play: _play,
                onGrindStep: _grindStep,
              ),
            ),
          if (kitchenOn && _pouchStage == 1)
            Positioned.fill(
              child: PouringHerbs(
                key: const Key('hut_pour'),
                from: _spin(size),
                to: _pouchSpot(MortarPanel.mortarRect(size)),
                pouchSize: MortarPanel.mortarRect(size).width * 0.3,
                duration: Duration(milliseconds: kc.hunt.pourMs),
                onDone: () {
                  if (mounted) setState(() => _pouchStage = 2);
                },
              ),
            ),
          if (kitchenOn && _pouchStage == 2)
            FlyToBook(
              key: const Key('hut_pouch_flight'),
              from: _pouchSpot(MortarPanel.mortarRect(size)),
              to: _bookCenter(size),
              size: Size.square(MortarPanel.mortarRect(size).width * 0.3),
              duration: Duration(milliseconds: kc.hunt.pouchFlyMs),
              onDone: _pouchLanded,
              child: MortarPouch(
                  size: MortarPanel.mortarRect(size).width * 0.3,
                  grounded: false),
            ),
          for (final f in _flights)
            FlyToBook(
              key: ValueKey('flight_${f.id}'),
              from: f.from,
              to: f.to,
              size: f.size,
              duration: f.duration,
              onDone: () => _flightDone(f),
              child: f.child,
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
                            },
                          ),
                        for (final t in _talks)
                          BubbleEntry(
                            id: t.id,
                            speaker: t.speaker,
                            text: t.text,
                            autoCloseMs: t.autoCloseMs,
                            showClose: t.showClose,
                            anchor: t.speaker == 'yaga' && kitchenOn
                                ? _yagaAnchor(size, kc)
                                : StoryData.instance.speaker(t.anchorKey),
                            onDone: () => _talkDone(t.id),
                          ),
                      ],
                    )),
          // The goal line sits above the bubbles, under the top bar.
          if (cfg != null && kitchenOn) _hud(kc, steps, cfg),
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
            exitButton: SizedBox(
              width: 44,
              height: 44,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  PulseGlow(
                      key: const Key('hut_bar_door_pulse'),
                      clock: _pulseClock,
                      active: steps?.step == HutStep.done && !_askExit,
                      size: const Size(44, 44),
                      config: _play),
                  ExitDoorButton(onTap: () => setState(() => _askExit = true)),
                ],
              ),
            ),
          ),
        ]);
        // After 6 s without input the hand shows the next thing to tap. The
        // target follows the view while the picture glides.
        return ValueListenableBuilder<double>(
          valueListenable: _pos,
          child: content,
          builder: (_, __, child) => IdleHintLayer(
            targetRect: _idleTarget(size, kc, steps),
            onSpeak: _idleSpeak,
            helperBubbleOpen: _talks.any((t) => t.speaker == 'yaga'),
            active: kitchenOn && !_askExit,
            config: _play,
            child: child!,
          ),
        );
      }),
    );
  }

  /// The door glows while the hut is done; it stays tappable.
  Widget _doorPulse(Rect door) => Positioned.fromRect(
        rect: door,
        child: PulseGlow(
            key: const Key('hut_door_pulse'),
            clock: _pulseClock,
            active: !_askExit,
            size: door.size,
            config: _play),
      );

  /// The goal line, and under it the three herbs while they are searched.
  Widget _hud(YagaKitchenConfig kc, HutSteps steps, YagaRoadConfig cfg) {
    final showStrip = steps.step == HutStep.herbHunt || _flying.isNotEmpty;
    final mq = MediaQuery.of(context);
    // A narrow (phone) screen: the bundles fill the top of the room, so the
    // herb strip goes down to the bottom, where it covers none of them
    // (15 Nov). The goal line stays on top; it lets taps through.
    if (mq.size.aspectRatio < 0.65) {
      return Positioned.fill(
        child: Stack(children: [
          PlayHud(stepText: _goalText(kc, steps), config: _play),
          if (showStrip)
            Positioned(
              left: 8,
              bottom: mq.padding.bottom + 12,
              child: KeyedSubtree(
                key: const ValueKey('hut_strip_bottom'),
                child: _strip(kc, steps, cfg),
              ),
            ),
        ]),
      );
    }
    return PlayHud(
      stepText: _goalText(kc, steps),
      config: _play,
      // The bundles hang in the middle of the room: the strip stays at the
      // left edge so it covers as few of them as possible.
      strip: showStrip
          ? Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: _strip(kc, steps, cfg),
              ),
            )
          : null,
    );
  }

  Widget _strip(YagaKitchenConfig kc, HutSteps steps, YagaRoadConfig cfg) {
    return ItemStrip(
      onTap: _openHerbarium,
      counterTemplate: kc.text('herbs_counter'),
      slots: [
        for (final id in kHerbariumHerbs)
          ItemStripSlot(
            id: id,
            // A herb lights up when its picture has landed in the slot.
            found: steps.found.contains(id) && !_flying.contains(id),
            landingKey: _slotKeys[id],
            label: kc.text('slot_label_$id'),
          ),
      ],
      slotBuilder: (context, id, size) {
        final zone = kc.hunt.zone(id);
        if (zone == null) return const SizedBox.shrink();
        return HerbCutout(
          imagePath: cfg.hut.backdrop,
          source: zone.rect,
          name: kc.text('herbarium_name_$id'),
          width: size - 6,
          height: size - 6,
        );
      },
    );
  }

  /// Baba Yaga near an edge, with her bubble tail at her face.
  Widget _guideFigure(Size size, YagaKitchenConfig kc, HutSteps steps) {
    final side = _guideSideFor(size, kc);
    final pose = _poseCfg(kc);
    return ValueListenableBuilder<double>(
      valueListenable: _pos,
      builder: (_, __, ___) => _guideAt(size, kc, side, pose, steps),
    );
  }

  Widget _guideAt(Size size, YagaKitchenConfig kc, String side,
      GuidePoseCfg pose, HutSteps steps) {
    final layout = GuideLayout.compute(
        PictureMap(size, _alignmentFor(size), kc.picture),
        kc.guide,
        pose,
        side);
    return YagaGuideFigure(
      key: YagaGuideFigure.figureKey,
      layout: layout,
      pose: pose,
      poseKey: steps.step == HutStep.mortar ? 'herbs' : 'point',
      side: side,
      speaking: _talks.any((t) => t.speaker == 'yaga'),
      breath: _breathe,
    );
  }

  /// The seven bundles that sway, and the gaps where found ones hung.
  List<Widget> _pictureLayers(PictureMap map, YagaRoadConfig cfg,
      YagaKitchenConfig kc, HutSteps steps) {
    final asset = cfg.hut.backdrop;
    final hunting = steps.step == HutStep.herbHunt;
    final stillSway = SwayCfg(kc.sway.minSec, kc.sway.maxSec, 0);
    final gaps = <Rect>[];
    final bundles = <Widget>[];
    for (final z in kc.hunt.zones) {
      final spot = kc.herb(kc.hunt.swayHerbIds[z.id] ?? '');
      if (spot == null) continue;
      if (z.right && steps.found.contains(z.id)) {
        // The bundle left its string; a code-drawn one simply is gone.
        if (spot.drawn == null) gaps.add(spot.rect);
        continue;
      }
      // The picture's own bundles only need to move while they are searched;
      // the code-drawn ones are always there.
      if (!hunting && spot.drawn == null) continue;
      bundles.add(SwayingBundle(
        key: ValueKey('sway_${spot.id}'),
        map: map,
        spot: spot,
        asset: asset,
        clock: _swaySeconds,
        sway: hunting ? kc.sway : stillSway,
      ));
    }
    return [
      HerbGaps(map: map, rects: gaps),
      ...bundles,
    ];
  }
}
