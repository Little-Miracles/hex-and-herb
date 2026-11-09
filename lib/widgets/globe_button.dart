import 'package:flutter/material.dart';

import '../data/languages.dart';
import '../game/language_state.dart';
import 'dialogue_label.dart';
import 'sound_toggle.dart';

/// A language picker button displayed next to the sound toggle on every
/// screen (Requirement 10).
///
/// Reads [LanguageState] from the nearest [LanguageScope] ancestor. Tapping
/// opens a modal list of the ten [kLanguages] (flag + native name, in fixed
/// order). Selecting a language calls [LanguageState.setLanguage] and closes
/// the picker; if the save failed afterwards a brief "not saved" hint is
/// shown (10.7).
///
/// [iconSize] and [iconColor] are optional and mirror [SoundToggleWidget] so
/// the two corner buttons match.
///
/// Minimum tap target is 44 × 44 px (WCAG 2.5.5, Requirement 10.1).
class GlobeButton extends StatelessWidget {
  const GlobeButton({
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
    final size = iconSize ?? 24.0;
    final tapTarget = size < 44.0 ? 44.0 : size + 8.0;

    return SizedBox(
      width: tapTarget,
      height: tapTarget,
      child: DialogueLabel(
        textKey: 'language.tooltip',
        builder: (context, tooltip) => IconButton(
          tooltip: tooltip,
          icon: Icon(Icons.language, color: iconColor, size: size),
          onPressed: () => _openPicker(context),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ),
    );
  }

  /// Opens the Language_Picker and applies the player's choice (10.2–10.4).
  Future<void> _openPicker(BuildContext context) async {
    final selected = await showModalBottomSheet<Language>(
      context: context,
      builder: (sheetContext) => _LanguagePicker(
        current: LanguageScope.of(sheetContext).language,
      ),
    );
    if (selected == null) return; // dismissed without choosing

    if (!context.mounted) return;
    final languageState = LanguageScope.of(context);
    await languageState.setLanguage(selected);

    // Show a brief hint if the choice could not be persisted (10.7).
    if (!context.mounted) return;
    if (languageState.lastSaveFailed) {
      final hint = DialogueLabel.resolve('language.not_saved');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(hint)),
      );
    }
  }
}

/// The modal list of selectable display languages (Requirement 10.3).
///
/// Lists exactly the ten [kLanguages] in their fixed order, each shown as
/// `flag + nativeName`. Tapping a row pops the sheet with the chosen
/// [Language].
class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker({required this.current});

  /// The currently selected language, highlighted with a check mark.
  final Language current;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final language in kLanguages)
            ListTile(
              leading: Text(
                language.flag,
                style: const TextStyle(fontSize: 24),
              ),
              title: Text(language.nativeName),
              trailing: language.code == current.code
                  ? const Icon(Icons.check)
                  : null,
              onTap: () => Navigator.of(context).pop(language),
            ),
        ],
      ),
    );
  }
}

/// The shared corner controls: the [GlobeButton] placed within 16px of the
/// [SoundToggleWidget] (Requirement 10.1).
///
/// Dropped into each screen's corner so there is a single source for the
/// corner UI. [iconSize] and [iconColor] are forwarded to both children.
class CornerControls extends StatelessWidget {
  const CornerControls({
    super.key,
    this.iconSize,
    this.iconColor,
  });

  /// Override icon size for both buttons.
  final double? iconSize;

  /// Override icon color for both buttons.
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlobeButton(iconSize: iconSize, iconColor: iconColor),
        const SizedBox(width: 12), // ≤16px gap (10.1)
        SoundToggleWidget(iconSize: iconSize, iconColor: iconColor),
      ],
    );
  }
}
