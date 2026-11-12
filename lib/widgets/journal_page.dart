import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w;

import '../data/recipe_data.dart';
import '../game/journal_state.dart';
import '../game/recipe_store.dart';
import '../theme.dart';
import 'recipe_section.dart';
import 'tr_text.dart';

const String _kRecipeId = 'vodyanoy_elixir';

/// The Tonight page: the score at the top, the greeting text, then the journal
/// entries (check mark + text + points) that appear as the player progresses.
class JournalPage extends StatelessWidget {
  const JournalPage({super.key, required this.greeting});

  final String greeting;

  @override
  Widget build(BuildContext context) {
    final journal = JournalState.instance;
    final store = RecipeStore.instance;
    return AnimatedBuilder(
      animation: Listenable.merge([journal, store]),
      builder: (context, _) {
        final recipe = RecipeData.instance.recipe(_kRecipeId);
        return ClipRect(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text(
                    journal.scoreLabel,
                    style: HexColors.inkText(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 10),
                  w.Text(
                    '${journal.score}',
                    style: HexColors.inkText(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                  greeting,
                  style: HexColors.inkText(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                for (final e in journal.entries) _EntryRow(entry: e),
                if (recipe != null && store.isKnown(_kRecipeId)) ...[
                  const SizedBox(height: 8),
                  RecipeSection(recipe: recipe, store: store),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry});

  final JournalEntry entry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // A check mark for a done entry, an empty ring for an open task.
          entry.done
              ? Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF2E7D32),
                  ),
                  child: const Icon(Icons.check, size: 18, color: Colors.white),
                )
              : Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: HexColors.ink, width: 2),
                  ),
                ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              entry.text,
              style: HexColors.inkText(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
          if (entry.done && entry.points != 0) ...[
            const SizedBox(width: 8),
            w.Text(
              entry.points > 0 ? '+${entry.points}' : '\u2212${-entry.points}',
              style: HexColors.inkText(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: entry.points > 0
                    ? const Color(0xFF2E7D32)
                    : const Color(0xFFB3261E),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
