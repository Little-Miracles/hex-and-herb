import 'package:flutter/material.dart' hide Text;

import '../../theme.dart';
import '../top_bar.dart';
import '../tr_text.dart';

/// The warm dawn tint over the crossroads: a soft vertical gradient and a
/// faint glow near the horizon. Fades in with [opacity]. It never takes taps.
class DawnOverlay extends StatelessWidget {
  const DawnOverlay({super.key, required this.opacity});

  final Animation<double> opacity;

  static const Key tintKey = Key('dawn_tint');

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: FadeTransition(
        key: tintKey,
        opacity: opacity,
        child: const Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x55FFB066), Color(0x22FF8A50)],
                ),
              ),
            ),
            // Additive soft glow near the horizon; fades to nothing at its edge.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.0, 0.2),
                  radius: 0.9,
                  colors: [Color(0x66FFD9A0), Color(0x00FFD9A0)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The Play again button: at the top, just under the top bar, centred.
class PlayAgainButton extends StatelessWidget {
  const PlayAgainButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.opacity,
  });

  final String label;
  final VoidCallback onTap;
  final Animation<double> opacity;

  static const Key buttonKey = Key('play_again_button');

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + TopBar.barHeight + 10;
    return Positioned(
      top: top,
      left: 0,
      right: 0,
      child: Center(
        child: FadeTransition(
          opacity: opacity,
          child: Material(
            key: buttonKey,
            color: HexColors.nearBlack.withOpacity(0.9),
            shape: const StadiumBorder(
              side: BorderSide(color: HexColors.silver, width: 1.5),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 56, minHeight: 44),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: HexColors.inkText(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: HexColors.silver,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
