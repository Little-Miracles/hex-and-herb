import 'package:flutter/widgets.dart';
import 'package:flutter/widgets.dart' as w;

import '../game/language_state.dart';
import '../services/translation_service.dart';

/// Drop-in replacement for Flutter's Text that translates on the fly.
/// Screens do `import 'package:flutter/material.dart' hide Text;` then
/// `import '../widgets/tr_text.dart';`, so every `Text(...)` call site
/// resolves to this widget with no call-site changes.
class Text extends StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  final String data; // English source (12.1)
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context).language; // rebuild on lang change
    if (lang.code == 'en') {
      return _text(data); // 12.5 no request for English
    }
    return ValueListenableBuilder<int>(
      valueListenable: TranslationService.instance.revision, // 12.3
      builder: (_, __, ___) {
        final shown = TranslationService.instance.t(data, lang.code); // 12.2/12.4
        return _text(shown);
      },
    );
  }

  // Delegates to the real Flutter text widget (prefixed `w`).
  w.Text _text(String s) => w.Text(
        s,
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      );
}
