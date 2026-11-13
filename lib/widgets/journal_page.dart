import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w;

import '../data/recipe_data.dart';
import '../game/journal_state.dart';
import '../game/recipe_store.dart';
import '../theme.dart';
import 'finale/gold_seal.dart';
import 'recipe_section.dart';
import 'tr_text.dart';

const String _kRecipeId = 'vodyanoy_elixir';

/// The Tonight page: the score at the top, the greeting text, then the journal
/// entries (check mark + text + points) that appear as the player progresses.
class JournalPage extends StatelessWidget {
  const JournalPage({super.key, required this.greeting});

  final String greeting;

  static const Key scoreRowKey = Key('journal_score_row');
  static const Key scoreValueKey = Key('journal_score_value');

  /// The marker keys of one entry: a gold seal, a red minus or an empty ring.
  static Key markerKey(String id) => Key('journal_marker_$id');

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
                    style: HexColors.inkText(
                        fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 10),
                  w.Text(
                    '${journal.score}',
                    style: HexColors.inkText(
                        fontSize: 22, fontWeight: FontWeight.w800),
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
                const SizedBox(height: 12),
                // The total again as the last row, for the printed page too.
                Row(key: scoreRowKey, children: [
                  Text(
                    '${journal.scoreLabel}:',
                    style: HexColors.inkText(
                        fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(width: 10),
                  w.Text(
                    '${journal.score}',
                    key: scoreValueKey,
                    style: HexColors.inkText(
                        fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                ]),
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

  Widget _marker() {
    if (entry.penalty) {
      return const SizedBox(
        width: 28,
        height: 28,
        child: Icon(Icons.remove_circle, size: 26, color: Color(0xFFB3261E)),
      );
    }
    if (entry.done) return const GoldSeal(size: 28);
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: HexColors.ink, width: 2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Exactly one marker: a gold seal for a done entry, a red minus
          // for points taken away, an empty ring for an open task.
          KeyedSubtree(
            key: JournalPage.markerKey(entry.def.id),
            child: _marker(),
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
