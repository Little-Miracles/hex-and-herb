import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w;

import '../data/academy_return_config.dart';
import '../data/dialogue_service.dart';
import '../data/progress_reset.dart' show DebugKeepProgress;
import '../data/yaga_kitchen_config.dart';
import '../game/academy_cards.dart';
import '../game/artifacts_state.dart';
import '../game/audio_service.dart';
import '../game/finale/finale_progress.dart';
import '../game/kitchen_store.dart';
import '../game/place_store.dart';
import '../game/recipe_store.dart';
import '../game/finale/finale_debug.dart';
import '../game/journal_state.dart';
import '../game/rope_hint.dart';
import '../game/storeroom_state.dart';
import '../game/yaga_trip.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/bevel_button.dart';
import '../widgets/dialogue_label.dart';
import '../widgets/globe_button.dart';
import '../widgets/placeholder_asset.dart';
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

  /// Debug row: the crossroads, the hut, the laboratory and the brew show
  /// (23 Nov; the brew since 25 Nov). Tests of the other jumps turn the rest on.
  @visibleForTesting
  static bool allDebugJumps = false;

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  bool _ready = false;
  bool _keepProgress = true; // debug only
  bool _continuing = false;

  @override
  void initState() {
    super.initState();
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

  Future<void> _initialize() async {
    await DialogueService.instance.load();
    await _precacheIntroFirst();
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _precacheIntroFirst() async {
    await precacheImage(
      const AssetImage('assets/images/intro/ghost_fly_01.webp'),
      context,
    );
  }

  void _onPlay() {
    AudioService.instance.allowPlayback();
    Navigator.pushNamed(context, Routes.academy);
  }

  /// Continue: the saved state of every store is read first, then the
  /// crossroads opens the saved scene (the way back works as usual).
  Future<void> _onContinue() async {
    final place = PlaceStore.instance.place;
    if (place == null || _continuing) return;
    _continuing = true;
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
                    child: Image.asset(
                      'assets/images/intro/cover.webp',
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const PlaceholderWidget(
                        color: HexColors.darkPurple,
                        label: 'Cover Art',
                      ),
                    ),
                  ),
                ),

                // Continue — above Play, only when a place is saved.
                if (PlaceStore.instance.place != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Center(
                      child: DialogueLabel(
                        textKey: 'title.continue_button',
                        builder: (_, t) => BevelButton(
                          key: const ValueKey('title_continue'),
                          label: t,
                          onPressed: _onContinue,
                        ),
                      ),
                    ),
                  ),

                // Play button — below the cover, centered.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  child: Center(
                    child: DialogueLabel(
                      textKey: 'title.play_button',
                      builder: (_, t) => BevelButton(
                        label: t,
                        onPressed: _onPlay,
                      ),
                    ),
                  ),
                ),
              ],
            ),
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
                    icon: const Icon(Icons.wine_bar,
                        color: HexColors.silverDark),
                    onPressed: _debugJumpToPour,
                  ),
                  IconButton(
                    key: const ValueKey('debug_jump_academy_return'),
                    tooltip: 'Academy after the quest: the shelf and the cards, 300 stars',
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
