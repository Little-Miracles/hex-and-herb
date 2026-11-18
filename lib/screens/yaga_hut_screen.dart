import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart' hide Text;

import '../data/play_clear_config.dart';
import '../data/story_data.dart';
import '../data/yaga_kitchen_config.dart';
import '../data/yaga_road_config.dart';
import '../data/yaga_road_texts.dart';
import '../game/voice_service.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/hunt_zones.dart';
import '../game/hut_entrance.dart';
import '../game/hut_exit.dart';
import '../game/hut_guide_layout.dart';
import '../game/hut_hit.dart' show PictureMap;
import '../game/hut_steps.dart';
import '../game/kitchen_store.dart';
import '../theme.dart' show HexColors;
import '../widgets/play/aloe_pot.dart';
import '../widgets/apprentice_hands.dart';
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
import '../widgets/play/pulse_glow.dart';
import '../widgets/play/task_note.dart';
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

/// The first visit, step by step (see `_startEntrance`).
enum _Entrance { none, waiting, walking, talking, ready }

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

  /// The hunt starts when the book on the table is tapped (or at once when
  /// the entrance was seen before). The task note shows from then on.
  bool _huntStarted = false;
  bool _flowBegun = false;

  // The entrance of the first visit.
  _Entrance _ent = _Entrance.none;
  late final AnimationController _walk;
  late final AnimationController _flash;
  late final AnimationController _handsSlide;
  Timer? _entranceTimer;
  bool _flashOn = false;
  bool _handsOn = false;
  bool _bookPulse = false;

  /// Baba Yaga's gifts are on offer (after the mortar, 18 Nov): they glow,
  /// the apprentice's open hands wait at the bottom.
  bool _giftsOn = false;

  /// Which picture the hands hold: the book (entrance) or open palms (gifts).
  bool _handsOpen = false;

  /// Baba Yaga's idle lines take turns instead of one line again and again.
  int _idleTurn = 0;
  bool _noteStartsFolded = true;

  /// Baba Yaga's size compared with the normal guide (the entrance may shrink
  /// her a little on a narrow screen to leave the book free).
  double _guideScale = 1;
  EntranceStop? _stop;
  Size? _stopFor;
  final GlobalKey<TaskNoteState> _noteKey = GlobalKey<TaskNoteState>();

  bool get _entranceOn => _ent != _Entrance.none;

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
    _walk = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1600));
    _flash = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _handsSlide = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _config = widget.config ?? YagaRoadConfig.lastGood;
    _kitchen = widget.kitchen ?? YagaKitchenConfig.lastGood;
    _steps = widget.steps;
    if (widget.play != null) _play = widget.play!;
    _steps?.addListener(_stepsChanged);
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
    // The hut can be the first screen (debug jump, a reload): its bubbles
    // need the voices too, not only the roads and the crossroads.
    await VoiceService.instance.load();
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

  /// Entry: the first time the hut is empty and Baba Yaga comes in (see
  /// `_startEntrance`); after that she stands in her place and the task note
  /// is there, folded.
  void _beginFlow() {
    final steps = _steps;
    final kc = _kitchen;
    if (!mounted || _flowBegun || steps == null || kc == null) return;
    _flowBegun = true;
    _prevStep = steps.step;
    if (steps.step != HutStep.herbHunt || steps.introSeen) {
      setState(() {
        _huntStarted = true;
        _noteStartsFolded = true;
      });
      _beginMortar();
      // A hut that was left done without its reward is paid now; gifts
      // not taken yet are offered again.
      if (steps.step == HutStep.done) {
        steps.payDoneRewards();
        _doneSaid = true;
        if (!steps.finished) _offerGifts();
      }
      return;
    }
    _startEntrance(kc);
  }

  EntranceStop _entranceStop(Size size, YagaKitchenConfig kc) {
    if (_stop == null || _stopFor != size) {
      _stopFor = size;
      _stop = chooseEntranceStop(size, kc);
    }
    return _stop!;
  }

  /// First visit: the hut is empty. After a moment the door creaks and
  /// flashes and Baba Yaga walks in (_openDoor); she asks who is there, the
  /// apprentice answers, she points at the book, the book pulses.
  void _startEntrance(YagaKitchenConfig kc) {
    final stop = _entranceStop(_lastSize, kc);
    _started = true;
    _glide.stop();
    _hintTimer?.cancel();
    setState(() {
      _ent = _Entrance.waiting;
      _hintOn = false;
      _guideScale = stop.scale;
      _guideSide = stop.side;
      _sideFor = _lastSize;
      _noteStartsFolded = false;
      // The apprentice is in the hut from the first second: the hands with
      // the book are there for the first line too (18 Nov).
      _handsOn = true;
      _handsOpen = false;
    });
    _handsSlide.duration = Duration(milliseconds: kc.entrance.handsSlideMs);
    _handsSlide.forward(from: 0);
    _pos.value = stop.view;
    _entranceTimer =
        Timer(Duration(milliseconds: kc.entrance.startMs), () => _openDoor(kc));
  }

  void _openDoor(YagaKitchenConfig kc) {
    if (!mounted) return;
    _playSound('creak');
    _walk.duration = Duration(milliseconds: kc.entrance.walkMs);
    _flash.duration = Duration(milliseconds: kc.entrance.flashMs);
    setState(() {
      _ent = _Entrance.walking;
      _flashOn = true;
    });
    _flash.forward(from: 0).then((_) {
      if (mounted) setState(() => _flashOn = false);
    });
    _walk.forward(from: 0).then((_) {
      if (mounted) _entranceWho(kc);
    });
  }

  void _entranceWho(YagaKitchenConfig kc) {
    setState(() => _ent = _Entrance.talking);
    _say('enter_yaga', 'yaga', 'yaga_hut', kc.text('enter_yaga_who'),
        onClosed: () => _entranceReply(kc));
  }

  /// The apprentice's hands slide in from the bottom and answer.
  void _entranceReply(YagaKitchenConfig kc) {
    if (!mounted) return;
    _handsSlide.duration = Duration(milliseconds: kc.entrance.handsSlideMs);
    setState(() {
      _bubbleOpen = false;
      _handsOn = true;
    });
    if (_handsSlide.value < 1) _handsSlide.forward();
    _say('enter_apprentice', 'player', 'player_hands',
        kc.text('enter_apprentice_reply'),
        onClosed: () => _entranceBook(kc));
  }

  void _entranceBook(YagaKitchenConfig kc) {
    if (!mounted) return;
    _handsSlide.reverse().then((_) {
      if (mounted) setState(() => _handsOn = false);
    });
    _say('enter_book', 'yaga', 'yaga_hut', kc.text('enter_yaga_book'),
        onClosed: () {
      if (!mounted) return;
      // Nothing is free in her hut: half of the herbs for her back.
      _say('enter_deal', 'yaga', 'yaga_hut', kc.text('enter_yaga_deal'),
          onClosed: _entranceReady);
    });
  }

  void _entranceReady() {
    if (!mounted) return;
    setState(() {
      _ent = _Entrance.ready;
      _bookPulse = true;
    });
  }

  /// The book on the table was tapped: the task note opens, the hunt starts.
  void _bookTapped() {
    setState(() {
      _bookPulse = false;
      _ent = _Entrance.none;
      _huntStarted = true;
    });
    _steps?.markIntroSeen();
    // Baba Yaga's herbal: the three herbs and how to know them.
    BookOverlay.open(context, initialTab: BookTab.herbarium, findThem: true)
        .ignore();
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
    steps.payDoneRewards();
    // Her thanks, then the gifts: the apprentice takes them himself.
    _say('done', 'yaga', 'yaga_hut', kc.text('done_bubble'), onClosed: () {
      if (mounted) _offerGifts();
    });
  }

  /// Ginger, turmeric and aloe glow on the table; the open hands wait.
  void _offerGifts() {
    final kc = _kitchen;
    final steps = _steps;
    if (kc == null || steps == null || steps.finished) return;
    if (steps.giftsDone) {
      _giveYarn();
      return;
    }
    _glideToGifts(kc);
    _handsSlide.duration = Duration(milliseconds: kc.entrance.handsSlideMs);
    setState(() {
      _giftsOn = true;
      _handsOn = true;
      _handsOpen = true;
    });
    _handsSlide.forward(from: 0);
    _say('gifts', 'yaga', 'yaga_hut', kc.text('gifts_take'));
  }

  /// The view moves so the gifts are on screen, on the side away from Baba
  /// Yaga (on a phone she covers half of the screen).
  void _glideToGifts(YagaKitchenConfig kc) {
    // The first look-around must not pull the view away again.
    _started = true;
    _glide.stop();
    final size = _lastSize;
    final range = _rangeFor(size);
    if (range <= _minRange) return;
    Rect? all;
    for (final id in kc.hunt.doneItems) {
      final r = _giftRect(kc, id);
      if (r != null) all = all == null ? r : all.expandToInclude(r);
    }
    if (all == null) return;
    final scale = size.height / kc.picture.height;
    const gap = 16.0;
    final yagaLeft = _guideOnScreenLeft(size, kc);
    // Screen x of picture x p at view v: p * scale - range * v.
    final v = yagaLeft
        ? (all.right * scale - (size.width - gap)) / range
        : (all.left * scale - gap) / range;
    final from = _pos.value, to = v.clamp(0.0, 1.0);
    _mortarGlide?.dispose();
    final c = AnimationController(
        vsync: this, duration: Duration(milliseconds: kc.hunt.mortarGlideMs));
    final curve = CurvedAnimation(parent: c, curve: Curves.easeInOut);
    c.addListener(() => _pos.value = from + (to - from) * curve.value);
    _mortarGlide = c;
    c.forward();
  }

  /// Where gift [id] stands in the picture.
  Rect? _giftRect(YagaKitchenConfig kc, String id) =>
      id == 'aloe' ? kc.aloe : kc.gifts[id];

  void _takeGift(String id, PictureMap map) {
    final kc = _kitchen;
    final steps = _steps;
    if (kc == null || steps == null || !_giftsOn) return;
    final at = _giftRect(kc, id);
    if (at == null || !steps.takeGift(id)) return;
    _playSound('chime');
    final from = map.rectToScreen(at).center;
    final to = _handsCenter(_lastSize, kc);
    final pic = id == 'aloe' ? 'aloe_leaf_whole' : id;
    setState(() => _flights.add(_Flight(++_serial, '', from, to,
        const Size(64, 64), IngredientImage(pic, size: 64),
        const Duration(milliseconds: 700))));
    if (id == 'aloe') {
      _say('gift_aloe', 'yaga', 'yaga_hut', kc.text('gift_aloe_tip'));
    }
    if (steps.giftsDone) {
      Timer(const Duration(milliseconds: 900), () {
        if (mounted) _giveYarn();
      });
    }
  }

  /// Where the open hands hold what they are given.
  Offset _handsCenter(Size size, YagaKitchenConfig kc) {
    final side = size.height * kc.entrance.handsHeight;
    return Offset(size.width / 2, size.height - side * 0.55);
  }

  /// Her thanks: the locked yarn ball goes into the hands, then the satchel.
  void _giveYarn() {
    final kc = _kitchen;
    final steps = _steps;
    if (!mounted || kc == null || steps == null || steps.yarnGiven) return;
    setState(() => _giftsOn = false);
    final hands = _handsCenter(_lastSize, kc);
    final face = _yagaAnchor(_lastSize, kc);
    final from = Offset(_lastSize.width * face.x, _lastSize.height * face.y);
    setState(() => _flights.add(_Flight(++_serial, '', from, hands,
        const Size(96, 96), const _YarnBall(size: 96),
        const Duration(milliseconds: 900))));
    _say('yarn', 'yaga', 'yaga_hut', kc.text('yarn_bubble'), onClosed: () {
      if (!mounted) return;
      steps.giveYarn();
      setState(() => _flights.add(_Flight(++_serial, '', hands,
          _bookCenter(_lastSize), const Size(96, 96),
          const _YarnBall(size: 96), const Duration(milliseconds: 800))));
      _handsSlide.reverse().then((_) {
        if (mounted) setState(() => _handsOn = false);
      });
      _say('exit', 'yaga', 'yaga_hut', kc.text('exit_go'));
    });
  }

  /// One grind step from the panel (a circle or a tap).
  void _grindStep() {
    final steps = _steps;
    if (steps == null || steps.step != HutStep.mortar) return;
    _playSound('grind');
    // Grinding has begun: Baba Yaga's bubble steps aside, so it never covers
    // the circle counter over the bowl (18 Nov playthrough).
    if (_talks.any((t) => t.speaker == 'yaga' && t.tag != 'done')) {
      setState(() => _talks.removeWhere(
          (t) => t.speaker == 'yaga' && t.tag != 'done'));
    }
    steps.grind();
  }

  /// How long the apprentice's first line stays before it closes itself.
  static const int _apprenticeLineMs = 6000;

  /// A circle faster than this throws a leaf out of the mortar (no step).
  static const int _tooFastMs = 260;

  /// Too fast: a leaf flew out and the cat caught it — it purrs. (Baba
  /// Yaga's grumble shows in the mortar itself, so no bubble covers it.)
  void _tooFast() {
    if (_steps?.step != HutStep.mortar) return;
    _playSound('purr');
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _entranceTimer?.cancel();
    _walk.dispose();
    _flash.dispose();
    _handsSlide.dispose();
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
    if (range <= _minRange || _entranceOn) return;
    // Dragging right moves the picture right, so the view moves left.
    _pos.value = (_pos.value - d.delta.dx / range).clamp(0.0, 1.0);
  }

  // -- Talking and sounds -----------------------------------------------------

  void _say(String tag, String speaker, String anchorKey, String text,
      {int? autoCloseMs, bool showClose = true, VoidCallback? onClosed}) {
    setState(() {
      // Baba Yaga has one bubble at a time: a new line replaces the old one,
      // so bubbles never pile up over each other.
      _talks.removeWhere(
          (t) => t.tag == tag || (speaker == 'yaga' && t.speaker == 'yaga'));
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
    if (_bookPulse && _bookHit(map, kc).contains(local)) {
      _bookTapped();
      return;
    }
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
      // Everything done: the door simply leads out (no question, 18 Nov).
      if (steps.finished) {
        _leave();
      } else {
        setState(() => _askExit = true);
      }
    }
  }

  /// The book on the table, at least 44 px each way so a finger finds it.
  Rect _bookHit(PictureMap map, YagaKitchenConfig kc) {
    final r = map.rectToScreen(kc.tableBook);
    return Rect.fromCenter(
        center: r.center,
        width: math.max(r.width, 44),
        height: math.max(r.height, 44));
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
      _say('decoy', 'yaga', 'yaga_hut', kc.decoyText(zone.id),
          autoCloseMs: kc.hunt.decoyBubbleMs, showClose: false);
    }
  }

  /// A right bundle was found: chime, and the picture flies to its slot.
  void _onFound(HuntZone zone, PictureMap map, YagaKitchenConfig kc) {
    _playSound('chime');
    final rect = map.rectToScreen(zone.rect);
    final to = _slotCenter(zone.id) ??
        _centerOf(_noteKey.currentState?.boxKey) ??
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
  Offset? _slotCenter(String herb) => _centerOf(_slotKeys[herb]);

  Offset? _centerOf(GlobalKey? key) {
    final root = _rootKey.currentContext?.findRenderObject();
    final slot = key?.currentContext?.findRenderObject();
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
    switch (steps.step) {
      case HutStep.herbHunt:
        // No pointing hand in the hunt: it gave the answer away (18 Nov).
        // The cat and the herbal are the hints; Baba Yaga only talks.
        return null;
      case HutStep.mortar:
        return MortarPanel.mortarRect(size);
      case HutStep.done:
        return null;
    }
  }

  void _idleSpeak() {
    final kc = _kitchen;
    final steps = _steps;
    if (kc == null || steps == null || _askExit) return;
    if (steps.step == HutStep.herbHunt && !_huntStarted) return;
    final String key;
    if (steps.step == HutStep.herbHunt) {
      // Three lines in turn, never the same one twice in a row.
      const keys = ['idle_herbHunt', 'idle_herbHunt_2', 'idle_herbHunt_3'];
      key = keys[_idleTurn++ % keys.length];
    } else if (steps.step == HutStep.done) {
      if (steps.finished) {
        key = 'exit_go';
      } else if (_giftsOn) {
        key = 'gifts_take';
      } else {
        return;
      }
    } else {
      key = 'idle_${steps.step.name}';
    }
    _say('idle', 'yaga', 'yaga_hut', kc.text(key));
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
      _guideSide = chooseGuideSide(map, _guideCfg(kc),
          [for (final z in kc.hunt.zones) map.rectToScreen(z.rect)],
          door: map.rectToScreen(kc.door));
    }
    return _guideSide;
  }

  /// True when Baba Yaga stands in the left half of the screen. Her side is
  /// a place in the picture, so on a panned view 'right' can still be on the
  /// left of the screen; the task note goes to the other half.
  bool _guideOnScreenLeft(Size size, YagaKitchenConfig kc) {
    final map = PictureMap(size, _alignmentFor(size), kc.picture);
    final r = GuideLayout.compute(
            map, _guideCfg(kc), _poseCfg(kc), _guideSideFor(size, kc))
        .sprite;
    return r.center.dx < size.width / 2;
  }

  GuideCfg _guideCfg(YagaKitchenConfig kc) =>
      _guideScale == 1 ? kc.guide : kc.guide.scaled(_guideScale);

  GuidePoseCfg _poseCfg(YagaKitchenConfig kc) =>
      _steps?.step == HutStep.mortar ? kc.guide.herbs : kc.guide.point;

  /// The bubble of Baba Yaga: beside her, its tail stops at her face.
  SpeakerAnchor _yagaAnchor(Size size, YagaKitchenConfig kc) {
    final layout = GuideLayout.compute(
        PictureMap(size, _alignmentFor(size), kc.picture),
        _guideCfg(kc),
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
      if (_bookPulse) map.rectToScreen(kc.tableBook).inflate(6),
      // The mortar is what the player works on: bubbles keep off it.
      if (_steps?.mortarOpen ?? false) MortarPanel.mortarRect(size).inflate(8),
    ];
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
                      if (map != null && kc!.aloe != null)
                        Positioned.fromRect(
                            rect: map.rectToScreen(kc.aloe!),
                            child: const AloePot()),
                      if (map != null)
                        HutLife(map: map, cfg: kc!, random: _random),
                      if (map != null && steps!.finished) ...[
                        _doorPulse(map.rectToScreen(kc!.door)),
                        _doorArrow(map.rectToScreen(kc.door)),
                      ],
                      if (map != null && steps!.step == HutStep.done)
                        for (final id in kc!.hunt.doneItems)
                          if (!steps.gifts.contains(id) &&
                              _giftRect(kc, id) != null)
                            _gift(id, map),
                      if (map != null && _flashOn)
                        _doorFlash(map.rectToScreen(kc!.door)),
                      if (map != null && _bookPulse) ...[
                        _bookGlow(map.rectToScreen(kc!.tableBook)),
                        _bookHint(map.rectToScreen(kc.tableBook), size,
                            kc.text('book_tap_hint')),
                      ],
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
          if (cfg != null &&
              kitchenOn &&
              _flowBegun &&
              _ent != _Entrance.waiting)
            _guideFigure(size, kc, steps),
          if (kitchenOn && _handsOn)
            ApprenticeHands(
                slide: _handsSlide,
                open: _handsOpen,
                height: size.height * kc.entrance.handsHeight),
          if (kitchenOn && (steps.mortarOpen || _pouchStage != 0))
            Positioned.fill(
              child: MortarPanel(
                progress: steps.grindSteps,
                cfg: kc.hunt,
                pulseClock: _pulseClock,
                play: _play,
                onGrindStep: _grindStep,
                counterText: kc.text('mortar_counter'),
                tooFastMs: _tooFastMs,
                onTooFast: _tooFast,
                halfText: kc.text('mortar_half'),
                tooFastText: kc.text('mortar_too_fast'),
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
                            anchor: _handsOn && kc != null
                                ? _handsAnchor(size, kc)
                                : StoryData.instance.speaker('player'),
                            // The apprentice's first words close by
                            // themselves; they used to stay all game long.
                            autoCloseMs: _apprenticeLineMs,
                            onDone: () {
                              if (!mounted) return;
                              setState(() => _bubbleOpen = false);
                            },
                          ),
                        for (final t in _talks)
                          BubbleEntry(
                            id: t.id,
                            // In her hut Baba Yaga talks (a grumble); the
                            // cackle stays for flying and the roads.
                            speaker:
                                t.speaker == 'yaga' ? 'yaga_hut' : t.speaker,
                            text: t.text,
                            autoCloseMs: t.autoCloseMs,
                            showClose: t.showClose,
                            anchor: t.speaker == 'yaga' && kitchenOn
                                ? _yagaAnchor(size, kc)
                                : t.anchorKey == 'player_hands' && kitchenOn
                                    ? _handsAnchor(size, kc)
                                    : StoryData.instance.speaker(t.anchorKey),
                            onDone: () => _talkDone(t.id),
                          ),
                      ],
                    )),
          // The task note replaces the old goal line and herb strip. It lets
          // taps outside the card through.
          if (cfg != null && kitchenOn && _huntStarted && !steps.finished)
            Positioned.fill(
              child: TaskNote(
                key: _noteKey,
                cfg: kc.task,
                title: kc.text('task_title'),
                body: kc.text(steps.step == HutStep.done
                    ? 'task_gifts'
                    : 'task_${steps.step.name}'),
                windowHint: kc.text('task_window_hint'),
                startFolded: _noteStartsFolded,
                alignRight: _guideOnScreenLeft(size, kc),
                strip: steps.step == HutStep.herbHunt || _flying.isNotEmpty
                    ? _strip(kc, steps, cfg)
                    : null,
              ),
            ),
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
                      active: (steps?.finished ?? false) && !_askExit,
                      size: const Size(44, 44),
                      config: _play),
                  ExitDoorButton(
                      onTap: () => steps?.finished ?? false
                          ? _leave()
                          : setState(() => _askExit = true)),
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
            config: _idleConfig(kc),
            child: child!,
          ),
        );
      }),
    );
  }

  /// A gift on Baba Yaga's table: ginger and turmeric are drawn here (the
  /// aloe pot is drawn already); while they are on offer they glow and
  /// take a tap.
  Widget _gift(String id, PictureMap map) {
    final kc = _kitchen!;
    final r = map.rectToScreen(_giftRect(kc, id)!);
    final pic = id == 'aloe'
        ? const SizedBox.shrink()
        : IngredientImage(id, size: r.shortestSide);
    return Positioned.fromRect(
      rect: r.inflate(_giftsOn ? 8 : 0),
      child: GestureDetector(
        key: Key('hut_gift_$id'),
        behavior: HitTestBehavior.opaque,
        onTap: _giftsOn ? () => _takeGift(id, map) : null,
        child: Stack(alignment: Alignment.center, children: [
          if (_giftsOn)
            PulseGlow(
                clock: _pulseClock,
                active: true,
                size: r.inflate(8).size,
                config: _play),
          pic,
        ]),
      ),
    );
  }

  /// The idle repeat of the hut comes rarer than elsewhere (data).
  PlayClearConfig _idleConfig(YagaKitchenConfig? kc) => kc == null
      ? _play
      : PlayClearConfig(
          idleMs: kc.idleMs,
          pulsePeriodMs: _play.pulsePeriodMs,
          pulseFadeMs: _play.pulseFadeMs,
          doneGapMaxMs: _play.doneGapMaxMs,
          handHideMs: _play.handHideMs,
          goalGapPx: _play.goalGapPx,
          goalTopGapPx: _play.goalTopGapPx,
          goalSwitchMs: _play.goalSwitchMs,
          goalMaxLinesPhone: _play.goalMaxLinesPhone,
          signPulseMaxMs: _play.signPulseMaxMs,
          texts: _play.texts);

  /// A golden arrow bobs over the door once everything is done.
  Widget _doorArrow(Rect door) => Positioned(
        key: const Key('hut_door_arrow'),
        left: door.center.dx - 24,
        top: door.top - 64,
        width: 48,
        height: 56,
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _pulseClock,
            builder: (_, child) => Transform.translate(
                offset: Offset(0, 8 * math.sin(_pulseClock.value * math.pi * 2)),
                child: child),
            child: const Icon(Icons.arrow_downward_rounded,
                size: 48,
                color: HexColors.goldenGlow,
                shadows: [Shadow(color: Colors.black, blurRadius: 8)]),
          ),
        ),
      );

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

  /// A soft flash of light at the door while it opens.
  Widget _doorFlash(Rect door) => Positioned.fromRect(
        rect: door.inflate(40),
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _flash,
            builder: (_, __) => Opacity(
              opacity: math.sin(math.pi * _flash.value).clamp(0.0, 1.0),
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [Color(0xCCFFE9A8), Color(0x00FFE9A8)],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  /// The book on the table pulses until it is tapped.
  Widget _bookGlow(Rect book) => Positioned.fromRect(
        rect: book,
        child: PulseGlow(
            key: const Key('hut_book_pulse'),
            clock: _pulseClock,
            active: _bookPulse,
            size: book.size,
            config: _play),
      );

  /// The small hint above the book.
  Widget _bookHint(Rect book, Size size, String text) {
    const w = 170.0;
    return Positioned(
      left: (book.center.dx - w / 2)
          .clamp(4.0, math.max(4.0, size.width - w - 4)),
      top: math.max(4.0, book.top - 44),
      width: w,
      child: IgnorePointer(
        child: Container(
          key: const Key('hut_book_hint'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xCC0E0B14),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFFC94D), width: 1),
          ),
          child:
              Text(text, textAlign: TextAlign.center, style: bubbleTextStyle()),
        ),
      ),
    );
  }

  /// The apprentice's bubble: its tail points at the book in the hands.
  SpeakerAnchor _handsAnchor(Size size, YagaKitchenConfig kc) {
    final base = StoryData.instance.speaker('player_hands');
    final y = 1 - (1 - ApprenticeHands.bookTop) * kc.entrance.handsHeight;
    return SpeakerAnchor(
        onImage: false, x: base.x, y: y, side: base.side, color: base.color);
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
    return AnimatedBuilder(
      animation: _walk,
      builder: (_, __) => ValueListenableBuilder<double>(
        valueListenable: _pos,
        builder: (_, __, ___) => _guideAt(size, kc, side, pose, steps),
      ),
    );
  }

  Widget _guideAt(Size size, YagaKitchenConfig kc, String side,
      GuidePoseCfg pose, HutSteps steps) {
    final map = PictureMap(size, _alignmentFor(size), kc.picture);
    var layout = GuideLayout.compute(map, _guideCfg(kc), pose, side);
    var opacity = 1.0;
    if (_ent == _Entrance.walking) {
      // She comes in at the door and glides to her place.
      final t = Curves.easeInOut.transform(_walk.value);
      final doorX = map.rectToScreen(kc.door).center.dx.clamp(0.0, size.width);
      final off = Offset((doorX - layout.sprite.center.dx) * (1 - t), 0);
      layout = GuideLayout(layout.sprite.shift(off), layout.face.shift(off));
      opacity = (t * 4).clamp(0.0, 1.0);
    }
    return YagaGuideFigure(
      opacity: opacity,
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

/// Baba Yaga's locked yarn ball (Gemini picture, 18 Nov).
class _YarnBall extends StatelessWidget {
  const _YarnBall({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/images/yaga_road/yarn_ball_locked.webp',
        key: const Key('hut_yarn_ball'),
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => SizedBox(width: size, height: size),
      );
}
