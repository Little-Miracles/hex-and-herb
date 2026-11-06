import 'package:flutter/material.dart';

import '../game/language_state.dart';
import '../services/translation_service.dart';

/// A spell line that always stays in English (it is what the player taps and
/// reads in the book). When the display language is not English, the
/// translation appears under it in small grey text.
class SpellLineText extends StatelessWidget {
  const SpellLineText({
    super.key,
    required this.english,
    required this.style,
    this.textAlign = TextAlign.center,
    this.hintColor = const Color(0xFF8A8A8A),
  });

  final String english;
  final TextStyle style;
  final TextAlign textAlign;
  final Color hintColor;

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context).language;
    final main = Text(english, style: style, textAlign: textAlign);
    if (lang.code == 'en') return main;
    return ValueListenableBuilder<int>(
      valueListenable: TranslationService.instance.revision,
      builder: (_, __, ___) {
        final tr = TranslationService.instance.t(english, lang.code);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: textAlign == TextAlign.center
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            main,
            if (tr != english)
              Text(
                tr,
                textAlign: textAlign,
                style: TextStyle(
                  fontSize: (style.fontSize ?? 18) * 0.6,
                  color: hintColor,
                  height: 1.1,
                ),
              ),
          ],
        );
      },
    );
  }
}
