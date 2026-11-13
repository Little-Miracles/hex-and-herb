import '../../data/finale_config.dart';
import '../artifacts_state.dart';
import 'finale_progress.dart';

/// What the crossroads should do next for a guest's quest.
enum CrossroadsAction {
  none,
  hintNeedMagician,
  hintNeedHerbs,
  hintNeedBoth,
  startBrew,
  resumeBrew,
  startGive,
  finale,
}

/// Decides the next crossroads step from the quest data (keyed by the guest
/// id), the saved phase and what the satchel carries. Pure.
class QuestPlan {
  QuestPlan(this.def, this.progress, this.satchel);

  final QuestDef def;
  final FinaleProgress progress;
  final ArtifactsState satchel;

  bool _has(String id) => satchel.carried.any((i) => i.id == id);

  CrossroadsAction next() {
    final phase = progress.phase;
    if (phase == FinalePhase.finale) return CrossroadsAction.none;
    if (phase == FinalePhase.given) return CrossroadsAction.finale;
    if (def.thenGive.isNotEmpty && _has(def.thenGive)) {
      return CrossroadsAction.startGive;
    }
    if (def.needs.isEmpty) return CrossroadsAction.none;
    final have = [for (final n in def.needs) _has(n.id)];
    if (have.every((h) => h)) {
      return phase.index >= FinalePhase.brewStarted.index
          ? CrossroadsAction.resumeBrew
          : CrossroadsAction.startBrew;
    }
    // Two needs: the first is the herbs, the second the Magician's part.
    if (have.first && !have.last) return CrossroadsAction.hintNeedMagician;
    if (!have.first && have.last) return CrossroadsAction.hintNeedHerbs;
    // Neither part held: before the brew the Keeper says what is missing.
    if (!have.first && !have.last && phase.index < FinalePhase.brewStarted.index) {
      return CrossroadsAction.hintNeedBoth;
    }
    return CrossroadsAction.none;
  }
}
