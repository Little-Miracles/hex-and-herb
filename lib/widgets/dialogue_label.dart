import 'package:flutter/widgets.dart';

import '../data/dialogue_fallbacks.dart';
import '../data/dialogue_service.dart';

/// Builds a widget from a dialogue text and rebuilds when the texts finish
/// loading. Never passes the key: a miss gives [fallback], then the English
/// word from [kDialogueFallbacks], then ''.
class DialogueLabel extends StatelessWidget {
  const DialogueLabel({
    super.key,
    required this.textKey,
    required this.builder,
    this.fallback,
  });

  final String textKey;
  final String? fallback;
  final Widget Function(BuildContext context, String text) builder;

  /// Same lookup as the widget, for places that build strings (tooltips).
  static String resolve(String key, {String? fallback}) =>
      DialogueService.instance
          .get(key, fallback: fallback ?? kDialogueFallbacks[key]);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DialogueService.instance.ready,
      builder: (context, _, __) =>
          builder(context, resolve(textKey, fallback: fallback)),
    );
  }
}
