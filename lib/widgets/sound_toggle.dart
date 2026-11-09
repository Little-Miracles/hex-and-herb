import 'package:flutter/material.dart';

import '../game/audio_state.dart';
import 'dialogue_label.dart';

/// A sound on/off toggle button displayed on every game-start screen.
///
/// Reads [AudioState] from the nearest [AudioStateScope] ancestor and
/// calls [AudioState.toggle] when tapped. The icon and tooltip reflect
/// the current sound state.
///
/// [iconSize] and [iconColor] are optional — defaults preserve existing
/// behaviour on all other screens.
///
/// Minimum tap target is 44 × 44 px (WCAG 2.5.5).
class SoundToggleWidget extends StatelessWidget {
  const SoundToggleWidget({
    super.key,
    this.iconSize,
    this.iconColor,
  });

  /// Override icon size. Defaults to the theme icon size (~24 dp).
  final double? iconSize;

  /// Override icon color. Defaults to the theme icon color.
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final audioState = AudioStateScope.of(context);
    final size = iconSize ?? 24.0;
    final tapTarget = size < 44.0 ? 44.0 : size + 8.0;

    return SizedBox(
      width: tapTarget,
      height: tapTarget,
      child: DialogueLabel(
        textKey: audioState.isSoundOn ? 'sound.on' : 'sound.off',
        builder: (context, tooltip) => IconButton(
          tooltip: tooltip,
          icon: Icon(
            audioState.isSoundOn ? Icons.volume_up : Icons.volume_off,
            color: iconColor,
            size: size,
          ),
          onPressed: () => AudioStateScope.of(context).toggle(),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ),
    );
  }
}
