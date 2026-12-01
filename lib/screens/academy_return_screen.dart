import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../data/academy_return_config.dart';
import '../data/progress_reset.dart';
import '../data/recipe_data.dart';
import '../data/replay_mode.dart';
import '../data/story_data.dart' show SpeakerAnchor;
import '../game/academy_cards.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/frame_cache.dart';
import '../game/journal_state.dart';
import '../game/pause_controller.dart';
import '../game/star_bank.dart';
import '../game/treasure_vault.dart';
import '../game/voice_service.dart';
import '../main.dart' show Routes;
import '../theme.dart';
import '../widgets/academy/card_table.dart';
import '../widgets/academy/recipe_card_view.dart';
import '../widgets/academy/shelf_game.dart';
import '../widgets/academy/treasures_plate.dart';
import '../widgets/bevel_button.dart';
import '../widgets/book_button.dart';
import '../widgets/cover_frames.dart';
import '../widgets/finale/download_service.dart';
import '../widgets/finale/print_page.dart';
import '../widgets/finale/print_service.dart';
import '../widgets/ingredient_image.dart';
import '../widgets/finale/recipes_tab.dart' show splitCardParagraphs;
import '../widgets/play/idle_hint_layer.dart';
import '../widgets/play/pulse_glow.dart' show makePulseClock;
import '../widgets/story_bubble.dart';
import '../widgets/top_bar.dart';
import '../widgets/tr_text.dart';

const String _kAliveDir = 'assets/images/academy';
const String _kRightSound = 'assets/audio/book_right.mp3';
const String _kWrongSound = 'assets/audio/book_wrong.mp3';
const String _kShuffleSound = 'assets/audio/cards_rustle.mp3';
const String _kAliveSound = 'assets/audio/academy_alive.mp3';
const String _kRecipeId = 'vodyanoy_elixir';

enum _Phase { loading, clip, book, cards, treasures }

class _Bubble {
  _Bubble(this.id, this.who, this.text, this.anchor);

  final int id;
  final String who;
  final String text;
  final SpeakerAnchor anchor;
  final Completer<void> done = Completer<void>();
}

/// The Academy after the quest (26 Nov): the library comes alive, the
/// player's book goes onto its shelf (a small game), the ghost librarian
/// counts the stars, the cards are bought with them and can be printed.
///
/// The first and the returning visit of [AcademyScreen] are not touched.
class AcademyReturnScreen extends StatefulWidget {
  const AcademyReturnScreen({
    super.key,
    this.random,
    this.preload = true,
    this.config,
    this.cards,
    this.printer,
    this.saver,
    this.treasuresOnly = false,
    this.replay,
    this.vault,
  });

  /// Tests pass a seeded one: it decides which place has the leaf.
  final math.Random? random;

  /// False in tests: the frames are not decoded ahead.
  final bool preload;

  final AcademyReturnConfig? config;

  /// The taken cards; the app uses [AcademyCardsStore.instance].
  final AcademyCardsStore? cards;

  /// Prints a page; the app uses [PrintService.print].
  final Future<bool> Function(String page)? printer;

  /// Saves a picture ([fileName], PNG data URL); the app uses
  /// [DownloadService.save].
  final Future<bool> Function(String fileName, String dataUrl)? saver;

  /// The file name of the saved recipe card.
  static const String recipeFileName = 'vodyanoy_morning_elixir.png';

  /// The file name of a saved card.
  static String cardFileName(String id) => 'hex_and_herb_$id.png';

  /// "My treasures" (1 Dec): no clip, no shelf, no cards. Only the plate with
  /// the recipe and the cards of the first run, over the library picture.
  final bool treasuresOnly;

  /// A replay of the demo: the shop is closed. Null reads [ReplayMode].
  final bool? replay;

  /// The cards of the first run. Null reads [TreasureVault].
  final Set<String>? vault;

  static const Key playAgainKey = TreasuresPlate.playAgainKey;
  static const Key imDoneKey = ValueKey('academy_im_done');
  static const Key printKey = CardTable.printKey;
  static const Key printMessageKey = ValueKey('academy_print_message');
  static const Key arrowLeftKey = ValueKey('academy_arrow_left');
  static const Key arrowRightKey = ValueKey('academy_arrow_right');
  static const Key recipeMiniKey = ValueKey('academy_recipe_mini');
  static const Key findPlaceKey = ValueKey('academy_find_place');
  static const Key recipeDimKey = ValueKey('academy_recipe_dim');

  @override
  State<AcademyReturnScreen> createState() => _AcademyReturnScreenState();
}

class _AcademyReturnScreenState extends State<AcademyReturnScreen>
    with TickerProviderStateMixin {
  /// The picture is square; below this many pixels of hidden picture there
  /// is nothing to look at.
  static const double _minRange = 8;

  _Phase _phase = _Phase.loading;
  AcademyReturnConfig? _cfg;
  late final AcademyCardsStore _store =
      widget.cards ?? AcademyCardsStore.instance;
  JournalState get _journal => JournalState.instance;
  List<ShelfSign> _signs = const [];
  late final List<String> _frames;

  final List<_Bubble> _bubbles = [];
  int _bubbleId = 0;

  /// Where the view is: 0 = left edge of the picture, 1 = right edge. Only
  /// matters when the screen is narrower than the picture.
  final ValueNotifier<double> _pos = ValueNotifier<double>(0);
  final ValueNotifier<bool> _bookDragging = ValueNotifier<bool>(false);
  late final AnimationController _pulseClock;
  AnimationController? _panGlide;
  Timer? _arrowHold;
  Size _lastSize = const Size(1280, 800);

  bool _sheetOn = false;
  bool _recipeOpen = false;
  bool _capturing = false;
  final GlobalKey _captureKey = GlobalKey();
  RecipeCardData? _cardData;
  bool _deal = false;
  bool _bookPlaced = false;
  bool _farewellSaid = false;
  String? _messageKey;
  bool _leaving = false;
  bool _working = false;
  bool _plateOn = false;

  /// A replay of the demo: the card shop is closed.
  bool _replay = false;

  /// The cards earned in the first run (shown as owned in a replay).
  Set<String> _vault = const {};
  Timer? _messageTimer;
  Timer? _plateTimer;

  @override
  void initState() {
    super.initState();
    _pulseClock = makePulseClock(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    _plateTimer?.cancel();
    _arrowHold?.cancel();
    _panGlide?.dispose();
    _pulseClock.dispose();
    _pos.dispose();
    _bookDragging.dispose();
    for (final b in _bubbles) {
      if (!b.done.isCompleted) b.done.complete();
    }
    super.dispose();
  }

  Future<void> _init() async {
    final cfg = widget.config ?? await AcademyReturnConfig.load();
    // The ghosts' voices: when the Academy is the first screen of the page
    // (the debug button, a reload) nothing else has loaded them.
    await VoiceService.instance.load();
    await _store.load();
    _replay = widget.replay ?? await ReplayMode.isOn();
    _vault = widget.vault ?? await TreasureVault.load();
    try {
      await RecipeData.instance.load();
    } catch (_) {/* the sheet is simply left out */}
    try {
      _cardData = await RecipeCardData.load();
    } catch (_) {/* the recipe card is simply left out */}
    _cfg = cfg;
    if (widget.treasuresOnly) {
      if (!mounted) return;
      setState(() {
        _phase = _Phase.treasures;
        _plateOn = true;
      });
      return;
    }
    // The clip starts centred, exactly as the crossroads drop showed its
    // first frame; when it ends the view glides to the shelves.
    _pos.value = 0.5;
    _frames = numberedFrames(_kAliveDir, 'academy_alive', cfg.clipFrames);
    _signs =
        assignSigns(widget.random ?? math.Random(), count: cfg.places.length);
    if (!mounted) return;
    if (widget.preload) {
      // Never wait long: the clip may start with frames still decoding.
      await Future.any<void>([
        preloadFrames(context, _frames),
        Future<void>.delayed(const Duration(seconds: 5)),
      ]);
    }
    if (!mounted) return;
    setState(() => _phase = _Phase.clip);
    // The library comes alive: bells, ghostly air, the scroll, the shelves.
    _effect(_kAliveSound, volume: 0.9);
  }

  // ── The story ────────────────────────────────────────────────────────────

  void _clipDone() {
    if (!mounted || _phase != _Phase.clip) return;
    setState(() => _phase = _Phase.book);
    _glideTo(_cfg!.shelfView);
    _say('librarian', _cfg!.text('welcome'));
  }

  Future<void> _say(String who, String text) async {
    if (!mounted) return;
    for (final b in _bubbles.where((b) => b.who == who).toList()) {
      _closed(b);
    }
    final b = _Bubble(++_bubbleId, who, text, _cfg!.ghost(who));
    setState(() => _bubbles.add(b));
    await b.done.future;
  }

  void _closed(_Bubble b) {
    if (!_bubbles.any((x) => x.id == b.id)) return;
    if (mounted) {
      setState(() => _bubbles.removeWhere((x) => x.id == b.id));
    } else {
      _bubbles.removeWhere((x) => x.id == b.id);
    }
    if (!b.done.isCompleted) b.done.complete();
  }

  void _effect(String path, {double volume = 1}) {
    final audio = AudioStateScope.maybeOf(context);
    if (audio == null) return;
    AudioService.instance.playLayer(path, audio, volume: volume).ignore();
  }

  Future<void> _onDrop(int place, ShelfDrop result) async {
    final cfg = _cfg!;
    switch (result) {
      case ShelfDrop.right:
        setState(() => _bookPlaced = true);
        _journal.award(cfg.leafPoints);
        _effect(_kRightSound, volume: 0.9);
        await _say('librarian', cfg.text('right_place'));
        if (!mounted) return;
        // The recipe is the gift of the quest: it floats in whatever the
        // score is, and the view glides to the desk.
        setState(() {
          _phase = _Phase.cards;
          _sheetOn = true;
        });
        _glideTo(cfg.deskView);
        await _say('librarian', cfg.text('recipe_gift'));
        if (!mounted) return;
        // In a replay the shop is closed: no count, no cards to buy.
        await _say(
            'librarian',
            _replay
                ? cfg.text('shop_closed')
                : cfg.text('count', n: _journal.score));
        if (!mounted) return;
        _effect(_kShuffleSound);
        setState(() => _deal = true);
        _checkEnd();
      case ShelfDrop.wrong:
        _journal.deduct(cfg.wrongPenalty);
        _effect(_kWrongSound, volume: 0.9);
        _say('reader', cfg.text('wrong_place')).ignore();
      case ShelfDrop.none:
        break;
    }
  }

  // ── The cards ────────────────────────────────────────────────────────────

  /// True when no card in the fan can be taken with the stars left.
  bool get _nothingAffordable => _cfg!.cards.every((c) => !_canTake(c));

  /// The one place that asks the rule: a replay closes the shop.
  bool _canTake(AcademyCardDef c) =>
      canTakeCard(c, _store.taken, _journal.score, shopClosed: _replay);

  void _take(AcademyCardDef card) {
    if (!_canTake(card)) return;
    _journal.spend(card.price);
    _store.add(card.id);
    _checkEnd();
  }

  /// When nothing more can be afforded (or every card is taken) the ghost
  /// says goodbye once.
  void _checkEnd() {
    if (_nothingAffordable) _farewell();
  }

  /// The ghost's goodbye, once; 2 seconds after its bubble closes the
  /// treasures plate floats in.
  void _farewell() {
    if (_farewellSaid) return;
    _farewellSaid = true;
    _say('librarian', _cfg!.text('farewell')).then((_) {
      if (!mounted) return;
      _plateTimer?.cancel();
      _plateTimer = PausableTimer(const Duration(seconds: 2), () {
        if (mounted) _openPlate();
      });
    });
  }

  /// "I'm done": the same goodbye; once it was said the plate opens at once.
  void _imDone() {
    if (!_farewellSaid) {
      _farewell();
      return;
    }
    _plateTimer?.cancel();
    _openPlate();
  }

  /// The treasures plate; the stars left are kept for the next journey.
  void _openPlate() {
    setState(() => _plateOn = true);
    // The stars of a replay are not carried anywhere.
    if (!_replay) StarBank.instance.keep(_journal.score).ignore();
  }

  /// Stars spent on the cards of this journey.
  int get _spent => _takenCards.fold(0, (sum, c) => sum + c.price);

  /// Width of the card drawn for printing, in logical pixels; it is saved
  /// at twice that, sharp on an A4 page.
  static const double _printWidth = 760;

  /// The recipe card as a PNG data URL, or null when it cannot be drawn.
  Future<String?> _captureCard() async {
    final data = _cardData;
    if (data == null) return null;
    // Every picture of the card must be ready before it is drawn.
    final paths = <String>[
      data.text(_kRecipeId, 'image'),
      for (final ing in data.ingredients(_kRecipeId))
        if (ing.icon == null && IngredientImage.hasFile(ing.id))
          IngredientImage.assetOf(ing.id),
    ];
    for (final p in paths) {
      if (!mounted) return null;
      try {
        await precacheImage(AssetImage(p), context);
      } catch (_) {/* the card shows its fallback */}
    }
    if (!mounted) return null;
    setState(() => _capturing = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      await WidgetsBinding.instance.endOfFrame;
      final box = _captureKey.currentContext?.findRenderObject();
      if (box is! RenderRepaintBoundary) return null;
      final image = await box.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) return null;
      return 'data:image/png;base64,'
          '${base64Encode(bytes.buffer.asUint8List())}';
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  /// Prints the illustrated recipe card itself (a keepsake of the game);
  /// when the card cannot be drawn, the text page of the book is printed.
  Future<void> _printRecipe() async {
    String? card;
    try {
      card = await _captureCard()
          .timeout(const Duration(seconds: 8), onTimeout: () => null);
    } catch (_) {
      card = null;
    }
    if (card != null) {
      var ok = false;
      try {
        ok = await _printPage(
            buildCardsPrintHtml([CardPrintPage(imageUrl: card)]));
      } catch (_) {
        ok = false;
      }
      if (!ok) _showPrintMessage();
      return;
    }
    var ok = false;
    try {
      final recipe = RecipeData.instance.recipe(_kRecipeId);
      if (recipe != null) {
        ok = await _printPage(buildPrintHtml(
          cardParagraphs: splitCardParagraphs(recipe.card),
          entries: [
            for (final e in _journal.entries)
              PrintEntry(
                text: e.text,
                points: e.points,
                done: e.done,
                penalty: e.penalty,
              ),
          ],
          scoreLabel: _journal.scoreLabel,
          score: _journal.score,
        ));
      }
    } catch (_) {
      ok = false;
    }
    if (!ok) _showPrintMessage();
  }

  /// The cards the player took, in the order of the fan.
  List<AcademyCardDef> get _takenCards => [
        for (final c in _cfg!.cards)
          if (_treasuresShown ? _vault.contains(c.id) : _store.has(c.id)) c
      ];

  /// The plate shows the vault (not this run's cards) in a replay and in
  /// "My treasures".
  bool get _treasuresShown => _replay || widget.treasuresOnly;

  List<CardPrintPage> get _cardPages => [
        for (final c in _takenCards)
          CardPrintPage(
              imageUrl: Uri.base.resolve('assets/${c.image}').toString()),
      ];

  Future<void> _printCards() async {
    final pages = _cardPages;
    var ok = false;
    try {
      ok = await _printPage(buildCardsPrintHtml(pages));
    } catch (_) {
      ok = false;
    }
    if (!ok) _showPrintMessage();
  }

  Future<bool> _printPage(String html) =>
      (widget.printer ?? PrintService.print)(html);

  void _showPrintMessage() => _showMessage('print_unavailable');

  /// A short note under the top bar ([key] is a text of the data file).
  void _showMessage(String key) {
    if (!mounted) return;
    setState(() => _messageKey = key);
    _messageTimer?.cancel();
    _messageTimer = PausableTimer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _messageKey = null);
    });
  }

  /// One print or save at a time (the card is drawn on one shared canvas).
  Future<void> _guarded(Future<void> Function() run) async {
    if (_working) return;
    _working = true;
    try {
      await run();
    } finally {
      _working = false;
    }
  }

  // ── Saving ───────────────────────────────────────────────────────────────

  Future<bool> _trySave(String fileName, String? dataUrl) async {
    if (dataUrl == null) return false;
    try {
      return await (widget.saver ?? DownloadService.save)(fileName, dataUrl);
    } catch (_) {
      return false;
    }
  }

  Future<String?> _recipePng() async {
    try {
      return await _captureCard()
          .timeout(const Duration(seconds: 8), onTimeout: () => null);
    } catch (_) {
      return null;
    }
  }

  /// A card picture as a PNG data URL: the asset is decoded and encoded
  /// again, so the file opens (and works as a wallpaper) everywhere.
  Future<String?> _cardPng(AcademyCardDef card) async {
    ui.Codec? codec;
    try {
      final data = await rootBundle.load(card.image);
      codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      final bytes =
          await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      if (bytes == null) return null;
      return 'data:image/png;base64,'
          '${base64Encode(bytes.buffer.asUint8List())}';
    } catch (_) {
      return null;
    } finally {
      codec?.dispose();
    }
  }

  Future<bool> _saveCardFiles() async {
    var ok = true;
    for (final c in _takenCards) {
      if (!await _trySave(
          AcademyReturnScreen.cardFileName(c.id), await _cardPng(c))) {
        ok = false;
      }
    }
    return ok;
  }

  Future<void> _saveRecipe() => _guarded(() async {
        final ok = await _trySave(
            AcademyReturnScreen.recipeFileName, await _recipePng());
        if (!ok) _showMessage('save_unavailable');
      });

  Future<void> _saveCards() => _guarded(() async {
        if (!await _saveCardFiles()) _showMessage('save_unavailable');
      });

  Future<void> _saveAll() => _guarded(() async {
        var ok = true;
        if (_hasCard &&
            !await _trySave(
                AcademyReturnScreen.recipeFileName, await _recipePng())) {
          ok = false;
        }
        if (!await _saveCardFiles()) ok = false;
        if (!ok) _showMessage('save_unavailable');
      });

  /// One print: the recipe card picture first, then every taken card.
  Future<void> _printAll() => _guarded(() async {
        final pages = <CardPrintPage>[];
        if (_hasCard) {
          final card = await _recipePng();
          if (card != null) pages.add(CardPrintPage(imageUrl: card));
        }
        pages.addAll(_cardPages);
        var ok = false;
        if (pages.isNotEmpty) {
          try {
            ok = await _printPage(buildCardsPrintHtml(pages));
          } catch (_) {
            ok = false;
          }
        }
        if (!ok) _showPrintMessage();
      });

  // ── The view (same as Baba Yaga's hut and the Wizard's lab) ──────────────

  /// Width of the picture that does not fit the screen, in pixels.
  static double _rangeFor(Size size) =>
      math.max(0.0, math.max(size.width, size.height) - size.width);

  void _glideTo(double to, {int ms = 900}) {
    final from = _pos.value;
    _panGlide?.dispose();
    final c =
        AnimationController(vsync: this, duration: Duration(milliseconds: ms));
    final curve = CurvedAnimation(parent: c, curve: Curves.easeInOut);
    c.addListener(() => _pos.value = from + (to - from) * curve.value);
    _panGlide = c;
    c.forward();
  }

  /// One step of an arrow: the view glides 45% of the screen that way.
  void _arrowStep(int dir) {
    final size = _lastSize;
    final range = _rangeFor(size);
    if (range <= _minRange) return;
    final to = (_pos.value + dir * 0.45 * size.width / range).clamp(0.0, 1.0);
    _glideTo(to, ms: 450);
  }

  /// Holding an arrow keeps the view moving.
  void _arrowDown(int dir) {
    _arrowStep(dir);
    _arrowHold?.cancel();
    _arrowHold = Timer.periodic(
        const Duration(milliseconds: 420), (_) => _arrowStep(dir));
  }

  void _arrowUp() {
    _arrowHold?.cancel();
    _arrowHold = null;
  }

  void _dragUpdate(DragUpdateDetails d) {
    final range = _rangeFor(_lastSize);
    if (range <= _minRange || _bookDragging.value) return;
    _panGlide?.stop();
    // Dragging right moves the picture right, so the view moves left.
    _pos.value = (_pos.value - d.delta.dx / range).clamp(0.0, 1.0);
  }

  /// The golden arrows at the screen edges, only where there is more picture.
  Widget _panArrows(Size size) {
    return ValueListenableBuilder<double>(
      valueListenable: _pos,
      builder: (_, pos, __) {
        if (_rangeFor(size) <= _minRange) return const SizedBox.shrink();
        Widget arrow(int dir, IconData icon) => Positioned(
              key: dir < 0
                  ? AcademyReturnScreen.arrowLeftKey
                  : AcademyReturnScreen.arrowRightKey,
              left: dir < 0 ? 4 : null,
              right: dir > 0 ? 4 : null,
              top: size.height * 0.5 - 32,
              width: 52,
              height: 64,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => _arrowDown(dir),
                onPointerUp: (_) => _arrowUp(),
                onPointerCancel: (_) => _arrowUp(),
                child: AnimatedBuilder(
                  animation: _pulseClock,
                  builder: (_, child) => Transform.translate(
                      offset: Offset(
                          dir * 4 * math.sin(_pulseClock.value * math.pi * 2),
                          0),
                      child: child),
                  child: Icon(icon,
                      size: 52,
                      color: HexColors.goldenGlow,
                      shadows: const [
                        Shadow(color: Colors.black, blurRadius: 10)
                      ]),
                ),
              ),
            );
        return Stack(children: [
          if (pos > 0.01) arrow(-1, Icons.chevron_left_rounded),
          if (pos < 0.99) arrow(1, Icons.chevron_right_rounded),
        ]);
      },
    );
  }

  /// "My treasures": back to the title (the vault is not touched).
  void _toTitle() {
    if (_leaving) return;
    _leaving = true;
    Navigator.pushNamedAndRemoveUntil(context, Routes.title, (_) => false);
  }

  Future<void> _playAgain() async {
    if (_leaving) return;
    _leaving = true;
    await StarBank.instance.keep(_journal.score);
    await resetAll();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, Routes.title, (_) => false);
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cfg = _cfg;
    if (_phase == _Phase.loading || cfg == null) {
      return const Scaffold(
        backgroundColor: Colors.black,
        // The first frame of the clip while the frames load: the crossroads
        // drop opened onto it, so there is no black gap (27 Nov).
        body: CoverImage(path: '$_kAliveDir/academy_alive_01.webp'),
      );
    }
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        _lastSize = size;
        final inBook = _phase == _Phase.book && !_bookPlaced;
        final topInset =
            MediaQuery.of(context).padding.top + TopBar.barHeight + 4;
        return IdleHintLayer(
          targetRect:
              inBook ? ShelfGame.startBookRect(size, cfg, _pos.value) : null,
          onSpeak: () {},
          helperBubbleOpen: _bubbles.isNotEmpty,
          active: inBook,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragUpdate: _dragUpdate,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_phase == _Phase.treasures)
                  const CoverImage(path: '$_kAliveDir/academy_alive_01.webp')
                else
                  ValueListenableBuilder<double>(
                    valueListenable: _pos,
                    builder: (_, pos, __) => CoverFrames(
                      key: const ValueKey('academy_alive_clip'),
                      frames: _frames,
                      fps: cfg.clipFps,
                      onComplete: _clipDone,
                      alignment: Alignment(2 * pos - 1, 0),
                    ),
                  ),
                if (_phase != _Phase.clip && _phase != _Phase.treasures)
                  Positioned.fill(
                    child: ShelfGame(
                      config: cfg,
                      signs: _signs,
                      enabled: _phase == _Phase.book,
                      onDrop: _onDrop,
                      pan: _pos,
                      dragging: _bookDragging,
                    ),
                  ),
                if (_phase == _Phase.cards)
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_journal, _store]),
                      builder: (context, _) => CardTable(
                        config: cfg,
                        taken: _store.taken,
                        stars: _journal.score,
                        onTake: _take,
                        onPrint: _printCards,
                        onSave: cfg.deskButtons ? _saveCards : null,
                        onSheetPrint: () => _guarded(_printRecipe),
                        onSheetSave: cfg.deskButtons ? _saveRecipe : null,
                        deal: _deal,
                        header: _deal ? _doneRow(cfg) : null,
                        shopClosed: _replay,
                        owned: _vault,
                        sheet: _sheetOn && _hasCard
                            ? RecipeMiniCard(
                                key: AcademyReturnScreen.recipeMiniKey,
                                image: _cardData!.text(_kRecipeId, 'image'),
                                label: cfg.text('my_recipe'),
                                onOpen: () =>
                                    setState(() => _recipeOpen = true),
                              )
                            : null,
                      ),
                    ),
                  ),
                if (_phase != _Phase.clip && _phase != _Phase.treasures)
                  _panArrows(size),
                if (inBook) _findPlaceCaption(size, topInset, cfg),
                if (_bubbles.isNotEmpty)
                  ValueListenableBuilder<double>(
                    valueListenable: _pos,
                    builder: (_, pos, __) => BubbleStage(
                      pan: pos,
                      entries: [
                        for (final b in _bubbles)
                          BubbleEntry(
                            id: b.id,
                            speaker: 'ghost_${b.who}',
                            text: b.text,
                            anchor: b.anchor,
                            onDone: () => _closed(b),
                          ),
                      ],
                      avoid: (s) => [
                        ...ShelfGame.keepClear(s, cfg, pos),
                        if (_sheetOn)
                          DeskLayout.of(s, topInset, cfg.cardHeight).sheet,
                      ],
                    ),
                  ),
                if (_capturing && _hasCard)
                  // Drawn beside the screen, never seen: the card for print.
                  Positioned(
                    left: size.width + 200,
                    top: 0,
                    width: _printWidth,
                    child: RepaintBoundary(
                      key: _captureKey,
                      child: RecipeCardView.printable(
                          data: _cardData!, recipeId: _kRecipeId),
                    ),
                  ),
                if (_recipeOpen && _hasCard) _recipeCard(size, topInset, cfg),
                if (_plateOn) _plate(size, topInset, cfg),
                if (_messageKey != null) _printNote(size, topInset, cfg),
                TopBar(
                    bookButton:
                        _phase == _Phase.treasures ? null : const BookButton()),
              ],
            ),
          ),
        );
      }),
    );
  }

  /// "I'm done", under the top bar (nothing of the game UI sits at the
  /// bottom). It shows once the cards are dealt and ends the visit.
  Widget _doneRow(AcademyReturnConfig cfg) => Center(
        child: BevelButton(
          key: AcademyReturnScreen.imDoneKey,
          compact: true,
          label: cfg.text('im_done'),
          onPressed: _imDone,
        ),
      );

  /// The treasures plate over a dimmed desk. It takes the screen under the
  /// top bar; the plate scales as a whole, so nothing is cut.
  Widget _plate(Size size, double top, AcademyReturnConfig cfg) {
    final availH = size.height - top - size.height * 0.03;
    final availW0 = size.width * 0.94;
    final wide = TreasuresPlate.isWide(Size(availW0, availH));
    final availW = math.min(availW0, wide ? 900.0 : 560.0);
    return Positioned.fill(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              key: TreasuresPlate.dimKey,
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: ColoredBox(color: Colors.black.withOpacity(0.6 * t)),
            ),
          ),
          Positioned(
            top: top + (1 - t) * size.height * 0.05,
            left: (size.width - availW) / 2,
            width: availW,
            height: availH,
            child: Opacity(opacity: t, child: child),
          ),
        ]),
        child: TreasuresPlate(
          config: cfg,
          recipeImage: _hasCard ? _cardData!.text(_kRecipeId, 'image') : null,
          cards: _takenCards,
          spent: _spent,
          // The bank keeps at least 0; the plate says the same (the score
          // itself may have gone below 0 with many mistakes).
          left: _journal.score < 0 ? 0 : _journal.score,
          showStars: !_treasuresShown,
          onBackToTitle: widget.treasuresOnly ? _toTitle : null,
          onSaveAll: _saveAll,
          onPrintAll: _printAll,
          onPlayAgain: _playAgain,
          onFinish: _finish,
          onClose: widget.treasuresOnly
              ? _toTitle
              : () => setState(() => _plateOn = false),
        ),
      ),
    );
  }

  /// "Finish": the last scene.
  Future<void> _finish() async {
    if (_leaving) return;
    _leaving = true;
    await Navigator.pushNamed(context, Routes.theEnd);
    _leaving = false;
  }

  /// "Find the right place for your book", under the top bar while the book
  /// waits (the places have no signs: the player guesses).
  Widget _findPlaceCaption(Size size, double top, AcademyReturnConfig cfg) {
    final font = math.max(13.0, math.min(size.width * 0.045, 22.0));
    return Positioned(
      top: top + 6,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Center(
          child: Container(
            key: AcademyReturnScreen.findPlaceKey,
            constraints: BoxConstraints(maxWidth: size.width * 0.86),
            padding: EdgeInsets.symmetric(
                horizontal: font * 0.9, vertical: font * 0.4),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.55),
              borderRadius: BorderRadius.circular(font),
              border: Border.all(
                  color: HexColors.goldenGlow.withOpacity(0.6), width: 1.2),
            ),
            child: Text(cfg.text('find_place'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: HexColors.goldenGlow,
                    fontSize: font,
                    fontWeight: FontWeight.w700,
                    shadows: const [
                      Shadow(color: Colors.black, blurRadius: 6)
                    ])),
          ),
        ),
      ),
    );
  }

  bool get _hasCard =>
      _cardData != null &&
      _cardData!.has(_kRecipeId) &&
      RecipeData.instance.recipe(_kRecipeId) != null;

  /// The large recipe card over a dimmed desk; a tap beside it or the cross
  /// closes it. It takes the screen under the top bar, never more.
  Widget _recipeCard(Size size, double top, AcademyReturnConfig cfg) {
    final maxH = size.height - top - size.height * 0.03;
    final w = math.min(size.width * 0.94, 760.0);
    return Positioned.fill(
      child: Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            key: AcademyReturnScreen.recipeDimKey,
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _recipeOpen = false),
            child: ColoredBox(color: Colors.black.withOpacity(0.6)),
          ),
        ),
        Positioned(
          top: top,
          left: (size.width - w) / 2,
          width: w,
          height: maxH,
          child: RecipeCardView(
            key: RecipeCardView.cardKey,
            data: _cardData!,
            recipeId: _kRecipeId,
            printLabel: cfg.text('print_recipe'),
            onPrint: () => _guarded(_printRecipe),
            onClose: () => setState(() => _recipeOpen = false),
          ),
        ),
      ]),
    );
  }

  Widget _printNote(Size size, double top, AcademyReturnConfig cfg) {
    return Positioned(
      top: top + 52,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          key: AcademyReturnScreen.printMessageKey,
          constraints: BoxConstraints(maxWidth: size.width * 0.8),
          padding: EdgeInsets.all(size.width * 0.025 + 4),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.75),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(cfg.text(_messageKey ?? 'print_unavailable'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: HexColors.silverBright,
                  fontSize: math.max(12.0, math.min(size.width * 0.04, 16)))),
        ),
      ),
    );
  }
}
