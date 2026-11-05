
import 'package:flutter/material.dart' hide Text;

import '../data/dialogue_service.dart';
import '../game/audio_service.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/bevel_button.dart';
import '../widgets/globe_button.dart';
import '../widgets/placeholder_asset.dart';

/// The first screen the player sees.
///
/// Loads [DialogueService] and precaches the first intro frame, then renders
/// the cover image with a Play button below it. Tapping Play unblocks audio
/// and navigates to the intro sequence.
class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  Future<void> _initialize() async {
    await DialogueService.instance.load();
    await _precacheIntroFirst();
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _precacheIntroFirst() async {
    await precacheImage(
      const AssetImage('assets/images/intro/ghost_glow_01.webp'),
      context,
    );
  }

  void _onPlay() {
    AudioService.instance.allowPlayback();
    Navigator.pushNamed(context, Routes.academy);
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

                // Play button — below the cover, centered.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  child: Center(
                    child: BevelButton(
                      label: DialogueService.instance.get('title.play_button'),
                      onPressed: _onPlay,
                    ),
                  ),
                ),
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
