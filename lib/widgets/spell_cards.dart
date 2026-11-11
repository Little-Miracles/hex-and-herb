import 'package:flutter/material.dart';

import '../data/yaga_road_config.dart';
import '../game/spell_choice.dart';
import 'spell_prompt.dart';

/// The four spell cards, stacked, in the order of [SpellChoice.order].
///
/// A wrong card fades away but keeps its place (the others do not jump).
/// When the right card is chosen it glows gold and the other three fade.
/// Texts are English sources; [SpellPrompt] translates each as one sentence.
class SpellCards extends StatelessWidget {
  const SpellCards({
    super.key,
    required this.choice,
    required this.texts,
    required this.cfg,
    required this.onTap,
    this.chosen,
  });

  final SpellChoice choice;

  /// English text of each card.
  final Map<SpellCardId, String> texts;
  final SpellCardsCfg cfg;
  final ValueChanged<SpellCardId> onTap;

  /// The right card once it was tapped; null before.
  final SpellCardId? chosen;

  /// Key of a card, for tests.
  static Key keyOf(SpellCardId id) => Key('spell_card_${id.name}');

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final width = (box.maxWidth - 32).clamp(120.0, 380.0);
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final id in choice.order)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: _card(id, width),
              ),
          ],
        ),
      );
    });
  }

  Widget _card(SpellCardId id, double width) {
    final gone = choice.faded.contains(id) ||
        (chosen != null && id != chosen);
    return IgnorePointer(
      ignoring: gone || chosen != null,
      child: AnimatedOpacity(
        opacity: gone ? 0 : 1,
        duration: Duration(milliseconds: cfg.fadeMs),
        child: SizedBox(
          width: width,
          child: SpellPrompt(
            key: keyOf(id),
            text: texts[id] ?? '',
            onTap: () => onTap(id),
            maxWidth: width,
            pulse: false,
            glow: id == chosen,
          ),
        ),
      ),
    );
  }
}
