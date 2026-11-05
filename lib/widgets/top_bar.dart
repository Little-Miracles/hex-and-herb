import 'package:flutter/material.dart';

import '../theme.dart';
import 'globe_button.dart';

/// The single thin control bar shown across the top of every screen.
///
/// - Height is [barHeight] logical pixels for the bar body, laid out inside a
///   top [SafeArea] so it never collides with a notch or the status bar.
/// - No background and no line: the buttons float over the scene
///   (author's decision, 5 Nov).
/// - **Left:** the shared [CornerControls] (globe + sound toggle).
/// - **Centre:** an optional [continueSlot] (used only on the Academy screen),
///   centred on the screen — above the middle of the scroll / the book.
/// - **Right:** the [bookButton], sized to fit the bar height.
///
/// No game UI sits at the bottom of the screen any more — the scroll and the
/// open book are never covered by buttons.
class TopBar extends StatelessWidget {
  const TopBar({super.key, this.continueSlot, this.bookButton});

  /// The height of the bar body (excluding the top safe-area inset).
  static const double barHeight = 54.0;

  /// The Academy screen's Continue button, placed left of the book button.
  final Widget? continueSlot;

  /// The persistent book button, placed at the right end of the bar.
  final Widget? bookButton;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: barHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Row(
                      children: [
                        const CornerControls(iconColor: HexColors.silver),
                        const Spacer(),
                        if (bookButton != null) bookButton!,
                      ],
                    ),
                    if (continueSlot != null) continueSlot!,
                  ],
                ),
              ),
            ),
          ),
      ),
    );
  }
}
