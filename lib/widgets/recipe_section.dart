import 'package:flutter/material.dart' hide Text;

import '../data/recipe_data.dart';
import '../game/recipe_store.dart';
import '../theme.dart';
import 'panel_scale.dart';
import 'recipe_checkbox.dart';
import 'tr_text.dart';

/// The Tonight-page view of a known recipe: title, then each group heading
/// with its ingredients and checkboxes. All words come from [recipe].
class RecipeSection extends StatelessWidget {
  const RecipeSection({super.key, required this.recipe, required this.store});

  final RecipeDef recipe;
  final RecipeStore store;

  @override
  Widget build(BuildContext context) {
    final s = PanelScale.of(context);
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              recipe.title,
              style: HexColors.inkText(
                  fontSize: s.px(20), fontWeight: FontWeight.w800),
            ),
            for (final group in recipe.groups) ...[
              SizedBox(height: s.px(8)),
              Text(
                group.heading,
                style: HexColors.inkText(
                    fontSize: s.px(18), fontWeight: FontWeight.w800),
              ),
              SizedBox(height: s.px(4)),
              for (final ing in group.ingredients)
                Padding(
                  padding: EdgeInsets.only(bottom: s.px(6)),
                  child: Row(
                    children: [
                      RecipeCheckbox(
                        size: s.px(24),
                        ticked: store.isTicked(recipe.id, ing.id),
                        onTap: () => store.setTicked(recipe.id, ing.id,
                            !store.isTicked(recipe.id, ing.id)),
                      ),
                      SizedBox(width: s.px(10)),
                      Expanded(
                        child: Text(
                          ing.name,
                          style: HexColors.inkText(
                              fontSize: s.px(18), fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}
