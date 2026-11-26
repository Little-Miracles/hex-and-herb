import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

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
import '../widgets/academy/shelf_game.dart';
import '../widgets/bevel_button.dart';
import '../widgets/book_button.dart';
import '../widgets/cover_frames.dart';
import '../widgets/finale/print_page.dart';
import '../widgets/finale/print_service.dart';
import '../widgets/finale/recipes_tab.dart' show splitCardParagraphs;
import '../widgets/play/idle_hint_layer.dart';
import '../widgets/story_bubble.dart';
import '../widgets/top_bar.dart';
import '../widgets/tr_text.dart';

const String _kAliveDir = 'assets/images/academy';
const String _kThumpSound = 'assets/audio/tock.mp3';
const String _kShuffleSound = 'assets/audio/cards_shuffle.mp3';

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
  static const Key printKey = ValueKey('academy_print');
  static const Key printMessageKey = ValueKey('academy_print_message');

  @override
  State<AcademyReturnScreen> createState() => _AcademyReturnScreenState();
}

class _AcademyReturnScreenState extends State<AcademyReturnScreen> {
  _Phase _phase = _Phase.loading;
  AcademyReturnConfig? _cfg;
  late final AcademyCardsStore _store =
      widget.cards ?? AcademyCardsStore.instance;
  JournalState get _journal => JournalState.instance;
  List<ShelfSign> _signs = const [];
  late final List<String> _frames;

  final List<_Bubble> _bubbles = [];
  int _bubbleId = 0;

  bool _bookPlaced = false;
  bool _farewellSaid = false;
  bool _printMessage = false;
  bool _leaving = false;
  Timer? _messageTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    for (final b in _bubbles) {
      if (!b.done.isCompleted) b.done.complete();
    }
    super.dispose();
  }

  Future<void> _init() async {
    final cfg = widget.config ?? await AcademyReturnConfig.load();
    await _store.load();
    _cfg = cfg;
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
        await _say('librarian', cfg.text('count', n: _journal.score));
        if (!mounted) return;
        _effect(_kShuffleSound);
        setState(() => _phase = _Phase.cards);
      case ShelfDrop.wrong:
        _journal.deduct(cfg.wrongPenalty);
        _say('reader', cfg.text('wrong_place')).ignore();
      case ShelfDrop.none:
        break;
    }
  }

  // ── The cards ────────────────────────────────────────────────────────────

  void _take(AcademyCardDef card) {
    final cards = _cfg!.cards;
    if (!canTakeCard(card, cards, _store.taken, _journal.score)) return;
    _journal.spend(chargeFor(card, _journal.score));
    _store.add(card.id);
    final nothingLeft = cards
        .every((c) => !canTakeCard(c, cards, _store.taken, _journal.score));
    if (nothingLeft && !_farewellSaid) {
      _farewellSaid = true;
      _say('librarian', _cfg!.text('farewell')).ignore();
    }
  }

  Future<void> _print() async {
    final cfg = _cfg!;
    final pages = <CardPrintPage>[];
    try {
      await RecipeData.instance.load();
    } catch (_) {/* the recipe page may be missing */}
    for (final c in cfg.cards) {
      if (!_store.has(c.id)) continue;
      if (c.isRecipe) {
        final recipe = RecipeData.instance.recipe('vodyanoy_elixir');
        pages.add(CardPrintPage(
            paragraphs:
                recipe == null ? [c.title] : splitCardParagraphs(recipe.card)));
      } else {
        pages.add(CardPrintPage(
            imageUrl: Uri.base.resolve('assets/${c.image}').toString()));
      }
    }
    var ok = false;
    try {
      final printPage = widget.printer ?? PrintService.print;
      ok = await printPage(buildCardsPrintHtml(pages));
    } catch (_) {
      ok = false;
    }
    if (ok || !mounted) return;
    setState(() => _printMessage = true);
    _messageTimer?.cancel();
    _messageTimer = PausableTimer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _printMessage = false);
    });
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
        final inBook = _phase == _Phase.book && !_bookPlaced;
        return IdleHintLayer(
          targetRect: inBook ? ShelfGame.startBookRect(size, cfg) : null,
          onSpeak: () {},
          helperBubbleOpen: _bubbles.isNotEmpty,
          active: inBook,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CoverFrames(
                key: const ValueKey('academy_alive_clip'),
                frames: _frames,
                fps: cfg.clipFps,
                onComplete: _clipDone,
              ),
              if (_phase != _Phase.clip)
                Positioned.fill(
                  child: ShelfGame(
                    config: cfg,
                    signs: _signs,
                    enabled: _phase == _Phase.book,
                    onDrop: _onDrop,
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
                    ),
                  ),
                ),
              if (_phase == _Phase.cards) _actions(size, cfg),
              if (_bubbles.isNotEmpty)
                BubbleStage(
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
                  avoid: (s) => ShelfGame.keepClear(s, cfg),
                ),
              const TopBar(bookButton: BookButton()),
            ],
          ),
        );
      }),
    );
  }

  /// "Print my cards" and "Play again", just under the top bar (nothing of
  /// the game UI sits at the bottom).
  Widget _actions(Size size, AcademyReturnConfig cfg) {
    final top = MediaQuery.of(context).padding.top + TopBar.barHeight + 4;
    return Positioned(
      top: top,
      left: 0,
      right: 0,
      child: AnimatedBuilder(
        animation: _store,
        builder: (context, _) => Column(
          children: [
            if (cfg.cards
                    .where((c) => c.isRecipe)
                    .every((c) => _store.has(c.id)) &&
                _store.taken.isNotEmpty)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 6,
                children: [
                  BevelButton(
                    key: AcademyReturnScreen.printKey,
                    compact: true,
                    label: cfg.text('print'),
                    onPressed: _print,
                  ),
                  BevelButton(
                    key: AcademyReturnScreen.playAgainKey,
                    compact: true,
                    label: cfg.text('play_again'),
                    onPressed: _playAgain,
                  ),
                ],
              ),
            if (_printMessage)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Container(
                  key: AcademyReturnScreen.printMessageKey,
                  constraints: BoxConstraints(maxWidth: size.width * 0.8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(cfg.text('print_unavailable'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: HexColors.silverBright, fontSize: 14)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
