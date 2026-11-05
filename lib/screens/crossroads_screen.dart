import 'package:flutter/material.dart' hide Text;

import '../data/dialogue_service.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/book_button.dart';
import '../widgets/placeholder_asset.dart';
import '../widgets/top_bar.dart';
import '../widgets/tr_text.dart';

/// The interactive crossroads path-selection screen.
///
/// Three path affordances:
/// - Left   → Wizard's Workshop  ([Routes.wizard])
/// - Right  → Baba Yaga's Hut   ([Routes.yaga])
/// - Centre → Wrong path: tapping returns the player to [Routes.title]
///            (stack cleared so Back doesn't bring them back here).
///
/// All text is loaded from [DialogueService]. Missing art assets fall back to
/// [PlaceholderWidget] with the colours from the asset manifest.
class CrossroadsScreen extends StatelessWidget {
  const CrossroadsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dialogue = DialogueService.instance;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Fixed logical scene size; FittedBox scales it to any viewport.
          const sceneWidth  = 800.0;
          const sceneHeight = 600.0;

          return FittedBox(
            fit: BoxFit.contain,
            alignment: Alignment.center,
            child: SizedBox(
              width: sceneWidth,
              height: sceneHeight,
              child: Stack(
                children: [
                  // ── Background ──────────────────────────────────────────
                  Positioned.fill(
                    child: Image.asset(
                      'assets/images/intro/crossroads_bg.webp',
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const PlaceholderWidget(
                        color: HexColors.deepPurple,
                        label: 'Crossroads Scene',
                      ),
                    ),
                  ),

                  // ── Left path — Wizard ──────────────────────────────────
                  Positioned(
                    left: 60,
                    bottom: 80,
                    child: _PathSign(
                      label: dialogue.get('crossroads.wizard_sign'),
                      assetPath: 'assets/images/intro/wizard_sign.webp',
                      onTap: () =>
                          Navigator.pushNamed(context, Routes.wizard),
                      placeholderColor: HexColors.blue,
                      placeholderLabel: 'Wizard Sign',
                    ),
                  ),

                  // ── Right path — Baba Yaga ──────────────────────────────
                  Positioned(
                    right: 60,
                    bottom: 80,
                    child: _PathSign(
                      label: dialogue.get('crossroads.yaga_sign'),
                      assetPath: 'assets/images/intro/yaga_sign.webp',
                      onTap: () =>
                          Navigator.pushNamed(context, Routes.yaga),
                      placeholderColor: HexColors.green,
                      placeholderLabel: 'Yaga Sign',
                    ),
                  ),

                  // ── Centre path — wrong path, returns to title ──────────
                  Positioned(
                    bottom: 80,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: GestureDetector(
                        onTap: () => Navigator.pushNamedAndRemoveUntil(
                          context,
                          Routes.title,
                          (_) => false,
                        ),
                        child: Image.asset(
                          'assets/images/intro/pumpkin_glow.webp',
                          width: 120,
                          height: 120,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) =>
                              const PlaceholderWidget(
                            color: HexColors.ghostGlowDim,
                            label: 'Wrong Path',
                            width: 120,
                            height: 120,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // ── Shared top bar: globe + sound (left), book (right) ─
                  // Added last so it sits on top of the scene (9.1, 9.2).
                  const TopBar(bookButton: BookButton()),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Private widget ─────────────────────────────────────────────────────────

/// A tappable path sign: sign image (or placeholder) with an overlaid text
/// label. [onTap] is invoked when the player taps the sign.
class _PathSign extends StatelessWidget {
  const _PathSign({
    required this.label,
    required this.assetPath,
    required this.onTap,
    required this.placeholderColor,
    required this.placeholderLabel,
  });

  final String label;
  final String assetPath;
  final VoidCallback onTap;
  final Color placeholderColor;
  final String placeholderLabel;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 160,
        height: 100,
        child: Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                assetPath,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => PlaceholderWidget(
                  color: placeholderColor,
                  label: placeholderLabel,
                ),
              ),
            ),
            Positioned.fill(
              child: Center(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    shadows: [
                      Shadow(
                        offset: Offset(1, 1),
                        blurRadius: 3,
                        color: Colors.black,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
