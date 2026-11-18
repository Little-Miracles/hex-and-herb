import 'package:flutter/widgets.dart';
import '../../game/language_state.dart';
import '../../services/translation_service.dart';

/// Translates [source] on the fly like the shared Text widget, but hands the
/// final string to [builder], so the caller can split or fill it afterwards.
class TranslatedBuilder extends StatelessWidget {
  const TranslatedBuilder(
      {super.key, required this.source, required this.builder});
  final String source;
  final Widget Function(String shown) builder;

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context).language;
    if (lang.code == 'en') return builder(source);
    return ValueListenableBuilder<int>(
      valueListenable: TranslationService.instance.revision,
      builder: (_, __, ___) =>
          builder(TranslationService.instance.t(source, lang.code)),
    );
  }
}

/// Like [TranslatedBuilder], but safe without a [LanguageScope] above it
/// (overlays in tests, bare widget tests): then it shows [source] as is.
class MaybeTranslated extends StatelessWidget {
  const MaybeTranslated(
      {super.key, required this.source, required this.builder});
  final String source;
  final Widget Function(String shown) builder;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LanguageScope>();
    final lang = scope?.notifier?.language;
    if (lang == null || lang.code == 'en') return builder(source);
    return ValueListenableBuilder<int>(
      valueListenable: TranslationService.instance.revision,
      builder: (_, __, ___) =>
          builder(TranslationService.instance.t(source, lang.code)),
    );
  }
}
