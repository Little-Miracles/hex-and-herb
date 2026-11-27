import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/rendering.dart';

import '../data/academy_return_config.dart';
import '../data/progress_reset.dart';
import '../data/recipe_data.dart';
import '../data/story_data.dart' show SpeakerAnchor;
import '../game/academy_cards.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/frame_cache.dart';
import '../game/journal_state.dart';
import '../game/pause_controller.dart';
import '../main.dart' show Routes;
import '../theme.dart';
import '../widgets/academy/card_table.dart';
import '../widgets/academy/recipe_card_view.dart';
import '../widgets/academy/shelf_game.dart';
import '../widgets/bevel_button.dart';
import '../widgets/book_button.dart';
import '../widgets/cover_frames.dart';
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
const String _kThumpSound = 'assets/audio/tock.mp3';
const String _kShuffleSound = 'assets/audio/cards_shuffle.mp3';
const String _kRecipeId = 'vodyanoy_elixir';

enum _Phase { loading, clip, book, cards }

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

  static const Key playAgainKey = ValueKey('academy_play_again');
  static const Key printKey = CardTable.printKey;
  static const Key printMessageKey = ValueKey('academy_print_message');
  static const Key arrowLeftKey = ValueKey('academy_arrow_left');
  static const Key arrowRightKey = ValueKey('academy_arrow_right');
  static const Key recipeMiniKey = ValueKey('academy_recipe_mini');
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
  bool _printMessage = false;
  bool _leaving = false;
  Timer? _messageTimer;

  @override
  void initState() {
    super.initState();
    _pulseClock = makePulseClock(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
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
    await _store.load();
    try {
      await RecipeData.instance.load();
    } catch (_) {/* the sheet is simply left out */}
    try {
      _cardData = await RecipeCardData.load();
    } catch (_) {/* the recipe card is simply left out */}
    _cfg = cfg;
    _pos.value = cfg.shelfView; // the shelf game starts on the left shelves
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
  }

  // ── The story ────────────────────────────────────────────────────────────

  void _clipDone() {
    if (!mounted || _phase != _Phase.clip) return;
    setState(() => _phase = _Phase.book);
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
    AudioService.instance.playEffect(path, audio, volume: volume).ignore();
  }

  Future<void> _onDrop(int place, ShelfDrop result) async {
    final cfg = _cfg!;
    switch (result) {
      case ShelfDrop.right:
        setState(() => _bookPlaced = true);
        _journal.award(cfg.leafPoints);
        _effect(_kThumpSound, volume: 0.7);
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
        await _say('librarian', cfg.text('count', n: _journal.score));
        if (!mounted) return;
        _effect(_kShuffleSound);
        setState(() => _deal = true);
        _checkEnd();
      case ShelfDrop.wrong:
        _journal.deduct(cfg.wrongPenalty);
        _say('reader', cfg.text('wrong_place')).ignore();
      case ShelfDrop.none:
        break;
    }
  }

  // ── The cards ────────────────────────────────────────────────────────────

  /// True when no card in the fan can be taken with the stars left.
  bool get _nothingAffordable =>
      _cfg!.cards.every((c) => !canTakeCard(c, _store.taken, _journal.score));

  void _take(AcademyCardDef card) {
    if (!canTakeCard(card, _store.taken, _journal.score)) return;
    _journal.spend(card.price);
    _store.add(card.id);
    _checkEnd();
  }

  /// When nothing more can be afforded (or every card is taken) the ghost
  /// says goodbye once.
  void _checkEnd() {
    if (_nothingAffordable && !_farewellSaid) {
      _farewellSaid = true;
      _say('librarian', _cfg!.text('farewell')).ignore();
    }
  }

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
        if (ing.icon == null) IngredientImage.assetOf(ing.id),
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

  Future<void> _printCards() async {
    final pages = <CardPrintPage>[
      for (final c in _cfg!.cards)
        if (_store.has(c.id))
          CardPrintPage(
              imageUrl: Uri.base.resolve('assets/${c.image}').toString()),
    ];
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

  void _showPrintMessage() {
    if (!mounted) return;
    setState(() => _printMessage = true);
    _messageTimer?.cancel();
    _messageTimer = PausableTimer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _printMessage = false);
    });
  }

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

  Future<void> _playAgain() async {
    if (_leaving) return;
    _leaving = true;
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
        body: Center(child: CircularProgressIndicator()),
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
          targetRect: inBook ? ShelfGame.startBookRect(size, cfg, _pos.value) : null,
          onSpeak: () {},
          helperBubbleOpen: _bubbles.isNotEmpty,
          active: inBook,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragUpdate: _dragUpdate,
            child: Stack(
              fit: StackFit.expand,
              children: [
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
                if (_phase != _Phase.clip)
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
                        deal: _deal,
                        header: _deal ? _playAgainRow(cfg) : null,
                        sheet: _sheetOn && _hasCard
                            ? RecipeMiniCard(
                                key: AcademyReturnScreen.recipeMiniKey,
                                image: _cardData!
                                    .text(_kRecipeId, 'image'),
                                label: cfg.text('my_recipe'),
                                onOpen: () =>
                                    setState(() => _recipeOpen = true),
                              )
                            : null,
                      ),
                    ),
                  ),
                if (_phase != _Phase.clip) _panArrows(size),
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
                if (_printMessage) _printNote(size, topInset, cfg),
                const TopBar(bookButton: BookButton()),
              ],
            ),
          ),
        );
      }),
    );
  }

  /// "Play again", under the top bar (nothing of the game UI sits at the
  /// bottom). It shows once a card is taken or nothing more can be afforded.
  Widget _playAgainRow(AcademyReturnConfig cfg) {
    if (_store.taken.isEmpty && !_nothingAffordable) {
      return const SizedBox.shrink();
    }
    return Center(
      child: BevelButton(
        key: AcademyReturnScreen.playAgainKey,
        compact: true,
        label: cfg.text('play_again'),
        onPressed: _playAgain,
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
            onPrint: _printRecipe,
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
          child: Text(cfg.text('print_unavailable'),
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: HexColors.silverBright,
                  fontSize: math.max(12.0, math.min(size.width * 0.04, 16)))),
        ),
      ),
    );
  }
}
