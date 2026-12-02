import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w;

import '../data/academy_return_config.dart';
import '../data/demo_done.dart';
import '../data/dialogue_service.dart';
import '../data/progress_reset.dart' show DebugKeepProgress, resetAll;
import '../data/replay_mode.dart';
import '../data/session_flag.dart';
import '../data/yaga_kitchen_config.dart';
import '../game/academy_cards.dart';
import '../game/artifacts_state.dart';
import '../game/audio_service.dart';
import '../game/audio_state.dart';
import '../game/frame_cache.dart';
import '../game/finale/finale_progress.dart';
import '../game/kitchen_store.dart';
import '../game/place_store.dart';
import '../game/recipe_store.dart';
import '../game/finale/finale_debug.dart';
import '../game/journal_state.dart';
import '../game/rope_hint.dart';
import '../game/star_bank.dart';
import '../game/storeroom_state.dart';
import '../game/yaga_trip.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/bevel_button.dart';
import '../widgets/dialogue_label.dart';
import '../widgets/exit_question.dart';
import '../widgets/globe_button.dart';
import '../widgets/placeholder_asset.dart';
import 'academy_return_screen.dart';
import 'crossroads_screen.dart';
import 'wizard_lab_screen.dart' show LabArgs;
import 'wizard_road_screen.dart' show WizardRoadArgs;
import 'yaga_road_screen.dart' show YagaRoadArgs;

/// The first screen the player sees.
///
/// Loads [DialogueService] and precaches the first intro frame, then renders
/// the cover image with a Play button below it. Tapping Play unblocks audio
/// and navigates to the intro sequence.
class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  /// The golden line shown instead of Play once the demo is complete.
  static const Key demoDoneKey = ValueKey('title_demo_done');

  /// After the demo: "My treasures" (main) and "Replay the demo" (quiet).
  static const Key myTreasuresKey = ValueKey('title_my_treasures');
  static const Key replayKey = ValueKey('title_replay_demo');

  /// Debug row: the crossroads, the hut, the laboratory and the brew show
  /// (23 Nov; the brew since 25 Nov). Tests of the other jumps turn the rest on.
  @visibleForTesting
  static bool allDebugJumps = false;

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

/// The cover comes alive after Play (27 Nov): 60 frames, 12 fps, 5 s.
const int _kCoverFrames = 60;
const double _kCoverFps = 12;
const String _kCoverSound = 'assets/audio/title_alive.mp3';
final List<String> _coverFrames =
    numberedFrames('assets/images/intro', 'cover_alive', _kCoverFrames);

class _TitleScreenState extends State<TitleScreen>
    with SingleTickerProviderStateMixin {
  /// The living cover: the cat jumps into the hat, the Mage casts over the
  /// cauldron, Baba Yaga stands up and opens her arms — then the Academy.
  late final AnimationController _alive;
  bool _playing = false;

  static const Key coverKey = ValueKey('title_cover');

  bool _ready = false;

  /// The last run was interrupted (the power, a crash, a closed tab): the
  /// title offers to continue from the last finished step (2 Dec).
  bool _askInterrupted = false;

  /// Play with a saved run asks first: a new game erases it (2 Dec).
  bool _askStartOver = false;
  bool _keepProgress = true; // debug only
  bool _continuing = false;

  /// The last scene has been seen: no Play, no Continue (the demo is one run).
  bool _demoDone = false;

  @override
  void initState() {
    super.initState();
    // Created here, not lazily: a first use in dispose() would look up the
    // TickerMode of a widget that is already leaving the tree.
    _alive = AnimationController(
        vsync: this,
        duration: Duration(
            milliseconds: (_kCoverFrames / _kCoverFps * 1000).round()));
    // Back at the title: a new trip, Baba Yaga's hut can happen again.
    YagaTrip.instance.reset();
    RopeHintTracker.instance.reset();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
    if (kDebugMode) {
      DebugKeepProgress.read().then((v) {
        if (mounted) setState(() => _keepProgress = v);
      });
    }
  }

  /// Quietly: a missing frame is simply not cached (the still cover shows).
  Future<void> _preloadCover() async {
    for (final p in _coverFrames) {
      if (!mounted) return;
      await precacheImage(AssetImage(p), context, onError: (_, __) {});
    }
  }

  @override
  void dispose() {
    _alive.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    await DialogueService.instance.load();
    _demoDone = await DemoDone.isDone();
    if (!SessionFlag.checkedThisLaunch) {
      SessionFlag.checkedThisLaunch = true;
      _askInterrupted = !_demoDone &&
          PlaceStore.instance.place != null &&
          await SessionFlag.isOpen();
    }
    await _precacheIntroFirst();
    if (mounted) setState(() => _ready = true);
    // The living cover's frames load in the background while the player
    // looks at the title, so Play starts it at once.
    if (mounted) _preloadCover();
  }

  Future<void> _precacheIntroFirst() async {
    await precacheImage(
      const AssetImage('assets/images/intro/ghost_fly_01.webp'),
      context,
    );
  }

  /// Play: the cover comes alive with its sound, then the Academy opens.
  /// A tap on the cover skips the rest.
  /// Play: with a saved run the player is asked first; a new game starts
  /// clean (2 Dec: Play used to keep the old satchel and phases, and a new
  /// run got stuck on them).
  void _onPlay() {
    if (_playing) return;
    if (PlaceStore.instance.place != null) {
      setState(() {
        _askInterrupted = false;
        _askStartOver = true;
      });
      return;
    }
    _startPlay();
  }

  Future<void> _onStartOver() async {
    setState(() => _askStartOver = false);
    await resetAll();
    if (!mounted) return;
    _startPlay();
  }

  void _startPlay() {
    if (_playing) return;
    SessionFlag.open();
    AudioService.instance.allowPlayback();
    setState(() => _playing = true);
    final audio = AudioStateScope.maybeOf(context);
    if (audio != null) {
      AudioService.instance.playLayer(_kCoverSound, audio).ignore();
    }
    _alive.forward(from: 0).whenComplete(_toAcademy);
  }

  bool _leaving = false;

  /// "My treasures": the recipe and the cards of the first run, over the
  /// library picture. Nothing new can be taken there.
  void _onMyTreasures() {
    if (_playing) return;
    AudioService.instance.allowPlayback();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const AcademyReturnScreen(treasuresOnly: true),
    ));
  }

  /// "Replay the demo": the progress is reset like the old Play again did,
  /// the replay flag is set (the Academy shop is closed) and the carried
  /// stars go to 0, so the replay does not start richer. The vault of the
  /// first run is not touched.
  Future<void> _onReplay() async {
    if (_playing || _replaying) return;
    _replaying = true;
    await resetAll();
    await StarBank.instance.keep(0);
    await ReplayMode.set(true);
    _replaying = false;
    if (mounted) _onPlay();
  }

  bool _replaying = false;

  Future<void> _toAcademy() async {
    if (!mounted || !_playing || _leaving) return;
    _leaving = true;
    _alive.stop();
    AudioService.instance.stopLayer().ignore();
    await Navigator.pushNamed(context, Routes.academy);
    // Back at the title (Play again, Back to title): the still cover again.
    if (!mounted) return;
    _alive.reset();
    setState(() {
      _playing = false;
      _leaving = false;
    });
  }

  /// The buttons fade out while the cover plays; their place stays, so the
  /// cover does not jump.
  Widget _fadeWhilePlaying(Widget child) => IgnorePointer(
        ignoring: _playing,
        child: AnimatedOpacity(
          opacity: _playing ? 0 : 1,
          duration: const Duration(milliseconds: 300),
          child: child,
        ),
      );

  Widget _cover() {
    Widget still() => Image.asset(
          'assets/images/intro/cover.webp',
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const PlaceholderWidget(
            color: HexColors.darkPurple,
            label: 'Cover Art',
          ),
        );
    if (!_playing) return KeyedSubtree(key: coverKey, child: still());
    return GestureDetector(
      key: coverKey,
      behavior: HitTestBehavior.opaque,
      onTap: _toAcademy,
      child: AnimatedBuilder(
        animation: _alive,
        builder: (context, _) {
          final i = (_alive.value * _kCoverFrames)
              .floor()
              .clamp(0, _kCoverFrames - 1);
          return Image.asset(
            _coverFrames[i],
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => still(),
          );
        },
      ),
    );
  }

  /// Continue: the saved state of every store is read first, then the
  /// crossroads opens the saved scene (the way back works as usual).
  Future<void> _onContinue() async {
    final place = PlaceStore.instance.place;
    if (place == null || _continuing) return;
    _continuing = true;
    if (_askInterrupted) setState(() => _askInterrupted = false);
    SessionFlag.open();
    AudioService.instance.allowPlayback();
    Future<void> step(Future<void> Function() run) async {
      try {
        await run();
      } catch (_) {/* best effort */}
    }

    await step(RecipeStore.instance.load);
    await step(ArtifactsState.instance.load);
    await step(StoreroomState.instance.load);
    await step(FinaleProgress.instance.load);
    await step(() async {
      final kc = YagaKitchenConfig.lastGood ?? await YagaKitchenConfig.load();
      await KitchenStore.instance.open(kc);
    });
    _continuing = false;
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: Routes.crossroads),
      builder: (_) => CrossroadsScreen(resume: place),
    ));
  }

  /// Debug builds only: jump straight to Scene 4 (the rules), skipping the
  /// whole intro.
  void _debugJumpToRules() {
    AudioService.instance.allowPlayback();
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: Routes.crossroads),
      builder: (_) => const CrossroadsScreen(playStory: true),
    ));
  }

  /// Debug builds only (24 Nov): at the crossroads ready to go — the
  /// satchel packed, the Water Spirit's task given, no story; the left and
  /// right paths open at once.
  Future<void> _debugJumpToCrossroadsReady() async {
    AudioService.instance.allowPlayback();
    await StoreroomState.instance.load();
    StoreroomState.instance.solve();
    await _debugPackSatchel();
    _debugGiveWaterSpiritTask();
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: Routes.crossroads),
      builder: (_) => const CrossroadsScreen(startUnlocked: true),
    ));
  }

  /// Debug builds only: jump straight to the Yaga road at the ropes stage.
  void _debugJumpToYagaRoad() {
    AudioService.instance.allowPlayback();
    _debugGiveWaterSpiritTask();
    Navigator.pushNamed(
      context,
      Routes.yaga,
      arguments: const YagaRoadArgs(startAtRopes: true),
    );
  }

  /// Debug builds only: straight into Baba Yaga's hut (15 Nov).
  /// The jump skips packing, so the satchel is marked packed here (debug
  /// only) and the top bar looks like in the real game.
  Future<void> _debugJumpToYagaHut() async {
    AudioService.instance.allowPlayback();
    await StoreroomState.instance.load();
    StoreroomState.instance.solve();
    await _debugPackSatchel();
    _debugGiveWaterSpiritTask();
    if (!mounted) return;
    Navigator.pushNamed(context, Routes.yagaHut);
  }

  /// Debug jumps skip the crossroads, where the Water Spirit gives his task;
  /// without it the book shows no herbs and no recipe (18 Nov). Debug only.
  void _debugGiveWaterSpiritTask() {
    JournalState.instance.open('guest_vodyanoy');
    JournalState.instance.open('yaga_base');
  }

  /// Debug builds only: jump straight to the Wizard's road at the star space.
  void _debugJumpToWizardRoad() {
    AudioService.instance.allowPlayback();
    Navigator.pushNamed(
      context,
      Routes.wizard,
      arguments: const WizardRoadArgs(startAtStarSpace: true, forceGates: true),
    );
  }

  /// Debug builds only: jump straight to Baba Yaga's hit (no gate needed).
  void _debugJumpToWizardYaga() {
    AudioService.instance.allowPlayback();
    Navigator.pushNamed(
      context,
      Routes.wizard,
      arguments: const WizardRoadArgs(startAtYaga: true),
    );
  }

  /// Debug builds only: the castle is open, the Wizard asks, spell cards.
  void _debugJumpToWizardCastle() {
    AudioService.instance.allowPlayback();
    Navigator.pushNamed(
      context,
      Routes.wizard,
      arguments: const WizardRoadArgs(startAtCastle: true),
    );
  }

  /// Debug builds only: jump straight into the Wizard's laboratory.
  Future<void> _debugJumpToWizardLab() async {
    AudioService.instance.allowPlayback();
    await _debugPackSatchel();
    _debugGiveWaterSpiritTask();
    if (!mounted) return;
    Navigator.pushNamed(context, Routes.wizardLab);
  }

  /// Debug jumps skip the Academy storeroom: the satchel is packed here, so
  /// the top bar shows it and things have somewhere to go (23 Nov). Debug only.
  Future<void> _debugPackSatchel() async {
    final satchel = ArtifactsState.instance;
    await satchel.load();
    for (final item in satchel.items) {
      if (item.gather) satchel.collect(item.id);
    }
  }

  /// Debug builds only: prepares the state of a finale step, then opens its
  /// screen. If anything fails the player stays on the title and the game
  /// state is as it was (the data is read before anything is written).
  Future<void> _debugFinaleJump(
    Future<void> Function(FinaleDebug debug) prepare,
    void Function() open,
  ) async {
    AudioService.instance.allowPlayback();
    try {
      await prepare(FinaleDebug());
      if (!mounted) return;
      open();
    } catch (e) {
      debugPrint('[TitleScreen] finale jump failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(const SnackBar(content: w.Text('Jump failed')));
    }
  }

  void _openCrossroads({bool openFinaleBook = false}) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: Routes.crossroads),
      builder: (_) => CrossroadsScreen(openFinaleBook: openFinaleBook),
    ));
  }

  /// Debug builds only: the laboratory, gathering the Magician's part.
  Future<void> _debugJumpToLabGathering() => _debugFinaleJump(
        (d) => d.prepareLab(),
        () => Navigator.pushNamed(context, Routes.wizardLab,
            arguments: const LabArgs(skipGreeting: true)),
      );

  /// Debug builds only: the crossroads with both parts in the satchel.
  Future<void> _debugJumpToBrew() =>
      _debugFinaleJump((d) => d.prepareBrew(), _openCrossroads);

  /// Debug builds only: the crossroads with the elixir and the oil spoon.
  Future<void> _debugJumpToGive() =>
      _debugFinaleJump((d) => d.prepareGive(), _openCrossroads);

  /// Debug builds only (26 Nov): the three glasses, then Vodyanoy's goodbye.
  Future<void> _debugJumpToPour() => _debugFinaleJump((d) async {
        await d.prepareGive();
        FinaleDebug.pourFirst = true;
      }, _openCrossroads);

  /// Debug builds only (26 Nov): the Academy after the quest, with the
  /// stars set to `debugStars` (300) and no card taken.
  Future<void> _debugJumpToAcademyReturn() => _debugFinaleJump((d) async {
        final cfg = await AcademyReturnConfig.load();
        final journal = JournalState.instance;
        await journal.load();
        await AcademyCardsStore.instance.reset();
        final diff = cfg.debugStars - journal.score;
        if (diff > 0) journal.award(diff);
        if (diff < 0) journal.deduct(-diff);
      }, () => Navigator.pushNamed(context, Routes.academyReturn));

  /// Debug builds only: the finished book over the dawn crossroads.
  Future<void> _debugJumpToFinalBook() => _debugFinaleJump(
        (d) => d.prepareFinal(),
        () => _openCrossroads(openFinaleBook: true),
      );

  Widget _afterDemo(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final gap = size.height * 0.012;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, gap, 16, size.height * 0.03),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DialogueLabel(
            textKey: 'title.demo_complete',
            builder: (_, t) => w.Text(
              t,
              key: TitleScreen.demoDoneKey,
              textAlign: TextAlign.center,
              style: HexColors.inkText(
                  fontSize: (size.width * 0.04).clamp(13.0, 18.0),
                  fontWeight: FontWeight.w700,
                  color: HexColors.goldenGlow,
                  height: 1.2),
            ),
          ),
          SizedBox(height: gap),
          DialogueLabel(
            textKey: 'title.my_treasures',
            builder: (_, t) => _fadeWhilePlaying(BevelButton(
              key: TitleScreen.myTreasuresKey,
              label: t,
              compact: size.height < 500,
              onPressed: _onMyTreasures,
            )),
          ),
          SizedBox(height: gap),
          DialogueLabel(
            textKey: 'title.replay_demo',
            builder: (_, t) => _fadeWhilePlaying(TextButton(
              key: TitleScreen.replayKey,
              onPressed: _onReplay,
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                foregroundColor: HexColors.silverMid,
              ),
              child: w.Text(t,
                  textAlign: TextAlign.center,
                  style: HexColors.inkText(
                      fontSize: (size.width * 0.04).clamp(14.0, 18.0),
                      fontWeight: FontWeight.w600,
                      color: HexColors.silverMid,
                      height: 1.2)),
            )),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ── Layout: cover image + play button ────────────────────────────
          SafeArea(
            child: Column(
              children: [
                // Cover image — expands to fill available vertical space.
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: _cover(),
                  ),
                ),

                // The demo is complete (1 Dec): the golden line, "My treasures"
                // and, quieter, "Replay the demo". Sizes follow the screen.
                if (_demoDone) _afterDemo(context),

                // Continue — above Play, only when a place is saved.
                if (!_demoDone && PlaceStore.instance.place != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Center(
                      child: DialogueLabel(
                        textKey: 'title.continue_button',
                        builder: (_, t) => _fadeWhilePlaying(BevelButton(
                          key: const ValueKey('title_continue'),
                          label: t,
                          onPressed: _onContinue,
                        )),
                      ),
                    ),
                  ),

                // Play button — below the cover, centered.
                if (!_demoDone)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    child: Center(
                      child: DialogueLabel(
                        textKey: 'title.play_button',
                        builder: (_, t) => _fadeWhilePlaying(BevelButton(
                          label: t,
                          onPressed: _onPlay,
                        )),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          if (_askInterrupted)
            ExitQuestion(
              question: DialogueService.instance.get('title.interrupted',
                  fallback:
                      'Your last game was interrupted. Continue from the last finished step?'),
              confirm: DialogueService.instance
                  .get('title.interrupted_continue', fallback: 'Continue'),
              cancel: DialogueService.instance
                  .get('title.interrupted_later', fallback: 'Not now'),
              onConfirm: _onContinue,
              onCancel: () => setState(() => _askInterrupted = false),
            ),
          if (_askStartOver)
            ExitQuestion(
              question: DialogueService.instance.get(
                  'title.start_over_question',
                  fallback:
                      'Start a new game? Your saved progress will be erased.'),
              confirm: DialogueService.instance
                  .get('title.start_over', fallback: 'Start over'),
              cancel: DialogueService.instance
                  .get('title.start_over_back', fallback: 'Back'),
              onConfirm: _onStartOver,
              onCancel: () => setState(() => _askStartOver = false),
            ),

          // Debug builds only: keep the saved progress across restarts.
          // Top right, so it never covers the debug jump icons at the bottom.
          if (kDebugMode)
            Positioned(
              top: 52,
              right: 8,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const w.Text('Keep progress',
                      style: TextStyle(color: HexColors.silverDark)),
                  Switch(
                    key: const ValueKey('debug_keep_progress'),
                    value: _keepProgress,
                    onChanged: (v) {
                      setState(() => _keepProgress = v);
                      DebugKeepProgress.write(v);
                    },
                  ),
                ],
              ),
            ),

          // Debug builds only: shortcut to Scene 4. Not part of the release.
          if (kDebugMode)
            Positioned(
              bottom: 8,
              left: 8,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: const ValueKey('debug_jump_rules'),
                    tooltip: 'Debug: the crossroads',
                    icon: const Icon(Icons.alt_route,
                        color: HexColors.silverDark),
                    onPressed: _debugJumpToRules,
                  ),
                  IconButton(
                    key: const ValueKey('debug_jump_crossroads_ready'),
                    tooltip: 'Debug: at the crossroads, paths open',
                    icon:
                        const Icon(Icons.signpost, color: HexColors.silverDark),
                    onPressed: _debugJumpToCrossroadsReady,
                  ),
                  IconButton(
                    key: const ValueKey('debug_jump_yaga_hut'),
                    tooltip: 'Debug: straight into Baba Yaga\'s hut',
                    icon:
                        const Icon(Icons.cottage, color: HexColors.silverDark),
                    onPressed: _debugJumpToYagaHut,
                  ),
                  IconButton(
                    key: const ValueKey('debug_jump_wizard_lab'),
                    tooltip: 'Debug: jump to the Wizard laboratory',
                    icon:
                        const Icon(Icons.science, color: HexColors.silverDark),
                    onPressed: _debugJumpToWizardLab,
                  ),
                  IconButton(
                    key: const ValueKey('debug_jump_brew'),
                    tooltip:
                        'Crossroads: both halves in, the arrival and the brew',
                    icon: const Icon(Icons.local_fire_department,
                        color: HexColors.silverDark),
                    onPressed: _debugJumpToBrew,
                  ),
                  IconButton(
                    key: const ValueKey('debug_jump_pour'),
                    tooltip: 'Pour the three glasses, then Vodyanoy',
                    icon:
                        const Icon(Icons.wine_bar, color: HexColors.silverDark),
                    onPressed: _debugJumpToPour,
                  ),
                  IconButton(
                    key: const ValueKey('debug_jump_academy_return'),
                    tooltip:
                        'Academy after the quest: the shelf and the cards, 300 stars',
                    icon: const Icon(Icons.menu_book,
                        color: HexColors.silverDark),
                    onPressed: _debugJumpToAcademyReturn,
                  ),
                  IconButton(
                    key: const ValueKey('debug_jump_give'),
                    tooltip: 'Vodyanoy: give the elixir, then the farewell',
                    icon: const Icon(Icons.water_drop,
                        color: HexColors.silverDark),
                    onPressed: _debugJumpToGive,
                  ),
                  if (TitleScreen.allDebugJumps) ...[
                    IconButton(
                      key: const ValueKey('debug_jump_yaga_road'),
                      tooltip: 'Debug: jump to the Yaga road ropes',
                      icon:
                          const Icon(Icons.forest, color: HexColors.silverDark),
                      onPressed: _debugJumpToYagaRoad,
                    ),
                    IconButton(
                      key: const ValueKey('debug_jump_wizard_road'),
                      tooltip: 'Debug: jump to the Wizard road gates',
                      icon: const Icon(Icons.auto_awesome,
                          color: HexColors.silverDark),
                      onPressed: _debugJumpToWizardRoad,
                    ),
                    IconButton(
                      key: const ValueKey('debug_jump_wizard_yaga'),
                      tooltip: 'Debug: jump to Baba Yaga\'s hit',
                      icon: const Icon(Icons.soup_kitchen,
                          color: HexColors.silverDark),
                      onPressed: _debugJumpToWizardYaga,
                    ),
                    IconButton(
                      key: const ValueKey('debug_jump_wizard_castle'),
                      tooltip:
                          'Debug: jump to the open castle and the spell cards',
                      icon:
                          const Icon(Icons.castle, color: HexColors.silverDark),
                      onPressed: _debugJumpToWizardCastle,
                    ),
                    IconButton(
                      key: const ValueKey('debug_jump_lab_gathering'),
                      tooltip: 'Lab: gathering',
                      icon: const Icon(Icons.biotech,
                          color: HexColors.silverDark),
                      onPressed: _debugJumpToLabGathering,
                    ),
                    IconButton(
                      key: const ValueKey('debug_jump_final_book'),
                      tooltip: 'Final book',
                      icon: const Icon(Icons.menu_book,
                          color: HexColors.silverDark),
                      onPressed: _debugJumpToFinalBook,
                    ),
                  ],
                ],
              ),
            ),

          // ── Corner controls — top-left (avoids the debug banner at top-right) ──
          const Positioned(
            top: 8,
            left: 8,
            child: CornerControls(
              iconSize: 32,
              iconColor: HexColors.silverMid,
            ),
          ),
        ],
      ),
    );
  }
}
