import 'package:flutter/material.dart' hide Text;
import 'package:flutter/widgets.dart' as w;

import '../data/recipe_data.dart';
import '../game/journal_state.dart';
import '../game/recipe_store.dart';
import '../theme.dart';
import 'finale/gold_seal.dart';
import 'panel_scale.dart';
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
    return PanelScaleBuilder(
      reference: kBookPageReference,
      builder: (context, s) => _page(journal, store, s),
    );
  }

  Widget _page(JournalState journal, RecipeStore store, PanelScale s) {
    return AnimatedBuilder(
      animation: Listenable.merge([journal, store]),
      builder: (context, _) {
        final recipe = RecipeData.instance.recipe(_kRecipeId);
        return ClipRect(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: HexColors.inkText(
                    fontSize: s.px(18),
                    fontWeight: FontWeight.w600,
                    height: 1.4,
                  ),
                ),
                SizedBox(height: s.px(12)),
                for (final e in journal.entries)
                  if (!e.done && !e.penalty)
                    _OpenTaskRow(
                        key: ValueKey('open_task_${e.def.id}'),
                        child: _EntryRow(entry: e))
                  else
                    _EntryRow(entry: e),
                if (recipe != null && store.isKnown(_kRecipeId)) ...[
                  SizedBox(height: s.px(8)),
                  RecipeSection(recipe: recipe, store: store),
                ],
                SizedBox(height: s.px(12)),
                // The total for the whole night: only here, at the bottom,
                // set apart by a line, so it never reads as the reward of
                // the task above it (14 Nov).
                Container(
                  height: 1.5,
                  margin: EdgeInsets.only(bottom: s.px(8)),
                  color: const Color(0x886B4A2B),
                ),
                Row(key: scoreRowKey, children: [
                  // The longer label wraps on a narrow page instead of
                  // pushing the number off it.
                  Flexible(
                    child: Text(
                      '${journal.scoreLabel}:',
                      style: HexColors.inkText(
                          fontSize: s.px(22), fontWeight: FontWeight.w800),
                    ),
                  ),
                  SizedBox(width: s.px(10)),
                  w.Text(
                    '${journal.score}',
                    key: scoreValueKey,
                    style: HexColors.inkText(
                        fontSize: s.px(22), fontWeight: FontWeight.w800),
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

  Widget _marker(PanelScale s) {
    if (entry.penalty) {
      return SizedBox(
        width: s.px(28),
        height: s.px(28),
        child: Icon(Icons.remove_circle,
            size: s.px(26), color: const Color(0xFFB3261E)),
      );
    }
    if (entry.done) return GoldSeal(size: s.px(28));
    return Container(
      width: s.px(28),
      height: s.px(28),
      alignment: Alignment.center,
      child: Container(
        width: s.px(24),
        height: s.px(24),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: HexColors.ink, width: 2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = PanelScale.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: s.px(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Exactly one marker: a gold seal for a done entry, a red minus
          // for points taken away, an empty ring for an open task.
          KeyedSubtree(
            key: JournalPage.markerKey(entry.def.id),
            child: _marker(s),
          ),
          SizedBox(width: s.px(10)),
          Expanded(
            child: Text(
              entry.text,
              style: HexColors.inkText(
                fontSize: s.px(18),
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
          if (entry.done && entry.points != 0) ...[
            SizedBox(width: s.px(8)),
            w.Text(
              entry.points > 0 ? '+${entry.points}' : '\u2212${-entry.points}',
              style: HexColors.inkText(
                fontSize: s.px(18),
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

/// An open task stands out from the plain journal text: it floats in a
/// second after the page opens (the eye reads the page first), in a soft
/// gold frame that glows three times and then stays lit (14 Nov).
class _OpenTaskRow extends StatefulWidget {
  const _OpenTaskRow({super.key, required this.child});

  final Widget child;

  /// The pause before the task floats in.
  static const Duration delay = Duration(seconds: 1);

  @override
  State<_OpenTaskRow> createState() => _OpenTaskRowState();
}

class _OpenTaskRowState extends State<_OpenTaskRow>
    with SingleTickerProviderStateMixin {
  // 0.0–1.0 of the whole show: the pause, the float-in, three glows.
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 4600));

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const total = 4600.0;
    final s = PanelScale.of(context);
    final delay = _OpenTaskRow.delay.inMilliseconds / total;
    const inLen = 600 / total;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value;
        final appear = Curves.easeOutCubic
            .transform(((t - delay) / inLen).clamp(0.0, 1.0));
        // Three glows after the float-in, then a steady soft light.
        final glowT =
            ((t - delay - inLen) / (1 - delay - inLen)).clamp(0.0, 1.0);
        final pulse =
            glowT >= 1 ? 0.0 : (1 - (2 * ((glowT * 3) % 1) - 1).abs());
        final glow = 0.25 + 0.75 * pulse;
        return Opacity(
          opacity: appear,
          child: Transform.translate(
            offset: Offset(0, s.px(14) * (1 - appear)),
            child: Container(
              margin: EdgeInsets.only(bottom: s.px(6)),
              padding: EdgeInsets.fromLTRB(s.px(8), s.px(8), s.px(8), 0),
              decoration: BoxDecoration(
                color: const Color(0x33E8B04A),
                borderRadius: BorderRadius.circular(s.px(10)),
                border: Border.all(
                    color:
                        const Color(0xFFB8862E).withOpacity(0.5 + 0.5 * glow),
                    width: 2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFF2C14E).withOpacity(0.55 * glow),
                    blurRadius: 6 + 12 * glow,
                  ),
                ],
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
