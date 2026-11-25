import 'package:flutter/material.dart' hide Text;

import '../../data/recipe_data.dart';
import '../../game/finale/finale_progress.dart';
import '../../game/recipe_store.dart';
import '../../theme.dart';
import '../ingredient_image.dart';
import '../panel_scale.dart';
import '../tr_text.dart';

/// Splits the recipe card into whole paragraphs for display. It only cuts on
/// blank lines and before a leading `N.` marker; no word is changed. Each
/// paragraph is a whole piece of text for the translator.
List<String> splitCardParagraphs(String card) {
  final marker = RegExp(r'^\d+\.');
  final out = <String>[];
  for (final block in card.split(RegExp(r'\n[ \t]*\n'))) {
    final lines = block.split('\n');
    final current = <String>[];
    void flush() {
      if (current.isEmpty) return;
      out.add(current.join(' '));
      current.clear();
    }

    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      if (marker.hasMatch(line)) flush();
      current.add(line);
    }
    flush();
  }
  return out;
}

/// The Recipes tab of the book: one picture per ingredient (grey and faint
/// until found, full colour with a tick once found), then the recipe card.
/// It only reads the shared [RecipeStore]; it keeps no list of its own.
class RecipesTab extends StatelessWidget {
  const RecipesTab({
    super.key,
    required this.recipe,
    required this.store,
    this.progress,
    this.showCard,
  });

  final RecipeDef recipe;
  final RecipeStore store;

  /// Decides whether the card text is shown (the finale phase is reached).
  /// Defaults to the shared [FinaleProgress].
  final FinaleProgress? progress;

  /// Tests and the debug jump can force the card on or off.
  final bool? showCard;

  static Key iconKey(String id) => Key('recipe_icon_$id');
  static Key tickKey(String id) => Key('recipe_tick_$id');
  static Key greyKey(String id) => Key('recipe_grey_$id');
  static const Key cardKey = Key('recipe_card_text');

  /// A colour matrix with no saturation.
  static const ColorFilter greyscale = ColorFilter.matrix(<double>[
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0,
    0.2126, 0.7152, 0.0722, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  static bool _found(RecipeStore store, String recipeId, String id) {
    try {
      return store.isTicked(recipeId, id);
    } catch (_) {
      return false; // unreadable: show it as not found
    }
  }

  bool _cardVisible() {
    final forced = showCard;
    if (forced != null) return forced;
    try {
      return (progress ?? FinaleProgress.instance).phase.index >=
          FinalePhase.finale.index;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PanelScaleBuilder(
      reference: kBookPageReference,
      builder: (context, s) => _page(s),
    );
  }

  Widget _page(PanelScale s) {
    return AnimatedBuilder(
      animation: Listenable.merge([store, progress ?? FinaleProgress.instance]),
      builder: (context, _) {
        final paragraphs =
            _cardVisible() ? splitCardParagraphs(recipe.card) : <String>[];
        return ClipRect(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: s.px(8),
                  runSpacing: s.px(8),
                  children: [
                    for (final group in recipe.groups)
                      for (final ing in group.ingredients)
                        _IngredientCell(
                          id: ing.id,
                          name: ing.name,
                          glow: group.source == 'magician',
                          found: _found(store, recipe.id, ing.id),
                        ),
                  ],
                ),
                if (paragraphs.isNotEmpty) ...[
                  SizedBox(height: s.px(14)),
                  Column(
                    key: cardKey,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < paragraphs.length; i++)
                        Padding(
                          padding: EdgeInsets.only(bottom: s.px(10)),
                          child: Text(
                            paragraphs[i],
                            style: HexColors.inkText(
                              fontSize: s.px(i == 0 ? 22 : 17),
                              fontWeight:
                                  i == 0 ? FontWeight.w800 : FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _IngredientCell extends StatelessWidget {
  const _IngredientCell({
    required this.id,
    required this.name,
    required this.glow,
    required this.found,
  });

  final String id;
  final String name;
  final bool glow;
  final bool found;

  @override
  Widget build(BuildContext context) {
    final s = PanelScale.of(context);
    final picture = IngredientImage(id, size: s.px(56), glow: glow);
    return SizedBox(
      key: RecipesTab.iconKey(id),
      width: s.px(72),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: s.px(56),
            height: s.px(56),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (found)
                  picture
                else
                  Opacity(
                    key: RecipesTab.greyKey(id),
                    opacity: 0.4,
                    child: ColorFiltered(
                      colorFilter: RecipesTab.greyscale,
                      child: picture,
                    ),
                  ),
                if (found)
                  Positioned(
                    right: -s.px(4),
                    bottom: -s.px(4),
                    child: Icon(
                      Icons.check_circle,
                      key: RecipesTab.tickKey(id),
                      size: s.px(22),
                      color: const Color(0xFFC9951B),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(height: s.px(2)),
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: HexColors.inkText(
                fontSize: s.px(13), fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
