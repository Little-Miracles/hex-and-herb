import 'package:flutter/material.dart';

import '../theme.dart';
import 'globe_button.dart';
import 'exit_door.dart';
import 'pause_host.dart';
import 'satchel_button.dart';
import 'score_counter.dart';

/// The single thin control bar shown across the top of every screen.
///
/// - Height is [barHeight] logical pixels for the bar body, laid out inside a
///   top [SafeArea] so it never collides with a notch or the status bar.
/// - No background and no line: the buttons float over the scene
///   (author's decision, 5 Nov).
/// - **Left:** the shared [CornerControls] (globe + sound toggle).
/// - **Centre:** an optional [continueSlot] (used only on the Academy screen),
///   centred on the screen — above the middle of the scroll / the book.
/// - **Right:** the [bookButton], sized to fit the bar height, and just left
///   of it the [ScoreCounter] (the total from `JournalState`, always visible
///   on every screen that has the book) and, once packed, the
///   [SatchelButton].
///
/// No game UI sits at the bottom of the screen any more — the scroll and the
/// open book are never covered by buttons.
class TopBar extends StatelessWidget {
  const TopBar(
      {super.key, this.continueSlot, this.bookButton, this.exitButton});

  /// The height of the bar body (excluding the top safe-area inset).
  static const double barHeight = 54.0;

  /// The Academy screen's Continue button, placed left of the book button.
  final Widget? continueSlot;

  /// The persistent book button, placed at the right end of the bar.
  final Widget? bookButton;

  /// A small exit button for a screen without a door in its picture; sits
  /// just left of the score counter.
  final Widget? exitButton;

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
                    // Rubber (27 Nov): on a narrow phone with every button
                    // (the exit door on the left; exit, score, satchel and
                    // book on the right) each half shrinks a little instead
                    // of overflowing; on wider screens nothing changes.
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Flexible(
                          flex: 46,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CornerControls(iconColor: HexColors.silver),
                                SizedBox(width: 4),
                                PauseButton(),
                                GameExitButton(),
                              ],
                            ),
                          ),
                        ),
                        if (bookButton != null)
                          Flexible(
                            flex: 54,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (exitButton != null) exitButton!,
                                  const ScoreCounter(),
                                  // The packed satchel, between the score
                                  // and the book (it appears once packed).
                                  const SatchelButton(),
                                  const SizedBox(width: 6),
                                  bookButton!,
                                ],
                              ),
                            ),
                          ),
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
