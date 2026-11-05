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

  final String data; // English source, <= 2000 chars (12.1)
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context).language; // rebuild on lang change
    if (lang.code == 'en') {
      // English: render the source directly, no translation request (12.5).
      return _text(data);
    }
    return ValueListenableBuilder<int>(
      // Rebuild when a new translation is stored (12.3).
      valueListenable: TranslationService.instance.revision,
      builder: (_, __, ___) {
        // English source until the translation arrives; never throws (12.2/12.4/12.6).
        final shown = TranslationService.instance.t(data, lang.code);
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
